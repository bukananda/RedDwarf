"""Generates 3D retro-sci-fi Signal Flare Launcher & Orbital Loot Drop Crate assets.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_flare_and_drop.py

Outputs:
    - assets/models/prop_flare_gun.glb (+ blender/flare_gun.blend)
    - assets/models/prop_loot_drop.glb (+ blender/loot_drop.blend)
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODELS_DIR = os.path.join(PROJECT_DIR, "assets", "models")
TEXTURES_DIR = os.path.join(PROJECT_DIR, "assets", "textures")


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def clamp01(v: float) -> float:
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def hash2d(ix: int, iy: int, seed: int) -> float:
    n = ix * 374761393 + iy * 668265263 + seed * 1442695041
    n = (n ^ (n >> 13)) * 1274126177
    n = n ^ (n >> 16)
    return (n & 0x7FFFFFFF) / 2147483647.0


def tile_value_noise(u: float, v: float, period: int, seed: int) -> float:
    x = (u % 1.0) * period
    y = (v % 1.0) * period
    x0 = int(math.floor(x)) % period
    y0 = int(math.floor(y)) % period
    x1 = (x0 + 1) % period
    y1 = (y0 + 1) % period
    fx = x - math.floor(x)
    fy = y - math.floor(y)
    sx = fx * fx * (3.0 - 2.0 * fx)
    sy = fy * fy * (3.0 - 2.0 * fy)
    return lerp(
        lerp(hash2d(x0, y0, seed), hash2d(x1, y0, seed), sx),
        lerp(hash2d(x0, y1, seed), hash2d(x1, y1, seed), sx),
        sy,
    )


def tile_fbm(u: float, v: float, base_period: int, octaves: int, seed: int) -> float:
    total, amp, norm, p = 0.0, 0.5, 0.0, base_period
    for o in range(octaves):
        total += tile_value_noise(u, v, p, seed + o * 89) * amp
        norm += amp
        amp *= 0.5
        p *= 2
    return total / max(1e-6, norm)


def _png_chunk(tag: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(tag + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)


def save_rgba_png(name: str, size: int, pixels_rgba: list[float], colorspace: str = "sRGB") -> bpy.types.Image:
    os.makedirs(TEXTURES_DIR, exist_ok=True)
    path = os.path.join(TEXTURES_DIR, f"{name}.png")
    rows = bytearray()
    for y in range(size - 1, -1, -1):
        rows.append(0)
        base = y * size * 4
        for x in range(size):
            idx = base + x * 4
            for ch in range(4):
                rows.append(int(round(clamp01(pixels_rgba[idx + ch]) * 255.0)))
    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    png_bytes = (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", zlib.compress(bytes(rows), 9))
        + _png_chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(png_bytes)
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    img.pack()
    return img


def heightmap_to_normal_rgba(heights: list[float], size: int, strength: float) -> list[float]:
    out = [0.0] * (size * size * 4)
    for y in range(size):
        ym = (y - 1) % size
        yp = (y + 1) % size
        for x in range(size):
            xm = (x - 1) % size
            xp = (x + 1) % size
            dx = (heights[y * size + xp] - heights[y * size + xm]) * strength
            dy = (heights[yp * size + x] - heights[ym * size + x]) * strength
            nx, ny, nz = -dx, -dy, 1.0
            inv = 1.0 / max(1e-6, math.sqrt(nx * nx + ny * ny + nz * nz))
            idx = (y * size + x) * 4
            out[idx] = nx * inv * 0.5 + 0.5
            out[idx + 1] = ny * inv * 0.5 + 0.5
            out[idx + 2] = nz * inv * 0.5 + 0.5
            out[idx + 3] = 1.0
    return out


def make_pbr_tex(name_prefix: str, rgb: tuple[float, float, float], rough_base: float, seed: int, metallic: float = 0.25, stripe_rgb: tuple[float, float, float] | None = None) -> bpy.types.Material:
    sz = 128
    alb, rgh, hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4
            grit = tile_fbm(u, v, 8, 3, seed)
            scuff = 1.0 if tile_fbm(u, v, 6, 2, seed + 173) > 0.74 else 0.0
            hgt[y * sz + x] = clamp01(0.45 + grit * 0.28 - scuff * 0.20)
            tone = 0.85 + grit * 0.26
            use_stripe = (stripe_rgb is not None) and (0.40 < ((u + v) * 2.0) % 1.0 < 0.54)
            c = stripe_rgb if use_stripe else rgb
            alb[idx] = clamp01(lerp(c[0] * tone, 0.36, scuff * 0.42))
            alb[idx + 1] = clamp01(lerp(c[1] * tone, 0.36, scuff * 0.42))
            alb[idx + 2] = clamp01(lerp(c[2] * tone, 0.38, scuff * 0.42))
            alb[idx + 3] = 1.0
            rgh[idx] = rgh[idx + 1] = rgh[idx + 2] = clamp01(rough_base - scuff * 0.18)
            rgh[idx + 3] = 1.0

    mat = bpy.data.materials.new(name=name_prefix)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tc = nt.nodes.new("ShaderNodeTexCoord")

    def add_img(img: bpy.types.Image, yp: float) -> bpy.types.ShaderNodeTexImage:
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        node.interpolation = "Closest"
        node.location = (-440, yp)
        nt.links.new(tc.outputs["UV"], node.inputs["Vector"])
        return node

    t_alb = add_img(save_rgba_png(f"{name_prefix}_albedo", sz, alb, "sRGB"), 260)
    t_rgh = add_img(save_rgba_png(f"{name_prefix}_rough", sz, rgh, "Non-Color"), 0)
    t_nrm = add_img(save_rgba_png(f"{name_prefix}_normal", sz, heightmap_to_normal_rgba(hgt, sz, 2.4), "Non-Color"), -260)
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.location = (-180, -260)
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(t_nrm.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def make_flat_material(name: str, color: tuple[float, float, float, float], metallic: float, roughness: float, emission: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emission > 0.0:
            bsdf.inputs["Emission Color"].default_value = color
            bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def assign_uvs(bm: bmesh.types.BMesh, uv_layer: bmesh.types.BMLayerItem, verts: list[bmesh.types.BMVert], mat_idx: int) -> None:
    vset = set(verts)
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx
            n = f.normal
            for lp in f.loops:
                p = lp.vert.co
                if abs(n.z) >= abs(n.x) and abs(n.z) >= abs(n.y):
                    lp[uv_layer].uv = (p.x * 2.5 + 0.5, p.y * 2.5 + 0.5)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 2.5 + 0.5, p.z * 2.5 + 0.5)
                else:
                    lp[uv_layer].uv = (p.x * 2.5 + 0.5, p.z * 2.5 + 0.5)


def add_box(bm: bmesh.types.BMesh, uv_layer: bmesh.types.BMLayerItem, size: tuple[float, float, float], center: tuple[float, float, float], mat_idx: int, bevel_w: float = 0.0, rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> None:
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    xform = Matrix.Translation(center) @ Euler(rot_euler).to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    for v in verts:
        v.co = xform @ v.co
    vset = set(verts)
    if bevel_w > 0.0:
        edges = [e for e in bm.edges if all(v in vset for v in e.verts)]
        b_res = bmesh.ops.bevel(bm, geom=edges, offset=bevel_w, segments=1, affect="EDGES")
        vset.update(b_res.get("verts", []))
    assign_uvs(bm, uv_layer, list(vset), mat_idx)


def add_cyl(bm: bmesh.types.BMesh, uv_layer: bmesh.types.BMLayerItem, radius: float, depth: float, center: tuple[float, float, float], mat_idx: int, rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> None:
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=12,
        radius1=radius,
        radius2=radius,
        depth=depth,
        matrix=Matrix.Translation(center) @ Euler(rot_euler).to_matrix().to_4x4(),
    )
    assign_uvs(bm, uv_layer, res["verts"], mat_idx)


def build_flare_gun() -> None:
    """Emergency Signal Flare Gun (approx 0.24m long, pointing forward along -Y -> -Z in Godot)."""
    clear_scene()
    mats = [
        make_pbr_tex("flare_body", (0.90, 0.28, 0.08), 0.50, 6101, metallic=0.14),
        make_pbr_tex("flare_grip", (0.14, 0.16, 0.20), 0.72, 6211, metallic=0.32),
        make_flat_material("FlareCrimsonShell", (0.95, 0.14, 0.14, 1.0), 0.15, 0.30, emission=0.8),
        make_flat_material("FlareSightGlow", (0.24, 0.98, 0.72, 1.0), 0.10, 0.18, emission=2.6),
    ]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Thick safety-orange flare barrel along Y (forward = -Y -> -Z in Godot)
    add_cyl(bm, uv, 0.024, 0.175, (0.0, -0.055, 0.032), 0, rot_euler=(math.pi * 0.5, 0.0, 0.0))
    # Flared muzzle ring + crimson flare shell tip
    add_cyl(bm, uv, 0.029, 0.024, (0.0, -0.140, 0.032), 1, rot_euler=(math.pi * 0.5, 0.0, 0.0))
    add_cyl(bm, uv, 0.017, 0.022, (0.0, -0.152, 0.032), 2, rot_euler=(math.pi * 0.5, 0.0, 0.0))
    # Lower receiver & breech block
    add_box(bm, uv, (0.042, 0.130, 0.038), (0.0, 0.005, 0.008), 0, bevel_w=0.005)
    add_box(bm, uv, (0.046, 0.034, 0.046), (0.0, 0.045, 0.032), 1, bevel_w=0.004)
    # Angled dark ergonomic pistol grip + trigger guard + trigger
    add_box(bm, uv, (0.036, 0.044, 0.108), (0.0, 0.050, -0.058), 1, bevel_w=0.005, rot_euler=(-0.26, 0.0, 0.0))
    add_box(bm, uv, (0.014, 0.046, 0.008), (0.0, -0.002, -0.036), 1)
    add_box(bm, uv, (0.014, 0.008, 0.028), (0.0, -0.022, -0.022), 1)
    add_box(bm, uv, (0.010, 0.012, 0.022), (0.0, 0.004, -0.020), 2, rot_euler=(-0.3, 0.0, 0.0))
    # Illuminated iron sight post & top rail
    add_box(bm, uv, (0.016, 0.090, 0.010), (0.0, -0.055, 0.056), 1)
    add_box(bm, uv, (0.010, 0.012, 0.012), (0.0, -0.125, 0.062), 3)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    mesh = bpy.data.meshes.new("prop_flare_gun_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("prop_flare_gun", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(PROJECT_DIR, "blender", "flare_gun.blend"))
    os.makedirs(MODELS_DIR, exist_ok=True)
    out_glb = os.path.join(MODELS_DIR, "prop_flare_gun.glb")
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB")
    print(f"Exported {out_glb}")


def build_loot_drop() -> None:
    """Heavy Orbital Supply Drop Pod / Crate (approx 0.96m x 0.96m x 0.92m)."""
    clear_scene()
    mats = [
        make_pbr_tex("loot_drop_hull", (0.19, 0.23, 0.28), 0.62, 7103, metallic=0.45),
        make_pbr_tex("loot_drop_doors", (0.86, 0.42, 0.10), 0.48, 7219, metallic=0.22, stripe_rgb=(0.94, 0.78, 0.16)),
        make_flat_material("DropBeaconGlow", (0.24, 0.96, 1.0, 1.0), 0.10, 0.15, emission=3.4),
        make_flat_material("DropChuteFabric", (0.94, 0.34, 0.14, 1.0), 0.05, 0.75),
    ]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Main heavy armored octagonal/chamfered core (grounded at z=0..0.92)
    add_box(bm, uv, (0.78, 0.78, 0.72), (0.0, 0.0, 0.44), 0, bevel_w=0.05)
    # 4 Rugged landing shock corner pillars / pads
    for sx in (-0.36, 0.36):
        for sy in (-0.36, 0.36):
            add_box(bm, uv, (0.18, 0.18, 0.80), (sx, sy, 0.42), 0, bevel_w=0.025)
            add_box(bm, uv, (0.24, 0.24, 0.08), (sx, sy, 0.04), 0, bevel_w=0.015)
    # 4 Hazard orange supply cargo doors & central latch bars
    add_box(bm, uv, (0.50, 0.82, 0.50), (0.0, 0.0, 0.45), 1, bevel_w=0.02)
    add_box(bm, uv, (0.82, 0.50, 0.50), (0.0, 0.0, 0.45), 1, bevel_w=0.02)
    # Top parachute collar & luminous locator beacon dome
    add_box(bm, uv, (0.64, 0.64, 0.08), (0.0, 0.0, 0.84), 0, bevel_w=0.02)
    add_cyl(bm, uv, 0.14, 0.10, (0.0, 0.0, 0.90), 0)
    add_cyl(bm, uv, 0.09, 0.08, (0.0, 0.0, 0.97), 2)
    # 4 vertical emissive beacon light strips on corners
    for sx in (-0.40, 0.40):
        add_box(bm, uv, (0.04, 0.04, 0.28), (sx, -0.40, 0.58), 2)
        add_box(bm, uv, (0.04, 0.04, 0.28), (sx, 0.40, 0.58), 2)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    mesh = bpy.data.meshes.new("prop_loot_drop_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("prop_loot_drop", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(PROJECT_DIR, "blender", "loot_drop.blend"))
    os.makedirs(MODELS_DIR, exist_ok=True)
    out_glb = os.path.join(MODELS_DIR, "prop_loot_drop.glb")
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB")
    print(f"Exported {out_glb}")


if __name__ == "__main__":
    build_flare_gun()
    build_loot_drop()
