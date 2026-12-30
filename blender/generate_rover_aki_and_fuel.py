"""Generates 3D retro-gritty Expedition assets for Rover Aki (vehicle battery) & Fuel Can (bensin).

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_rover_aki_and_fuel.py

Outputs:
    - assets/models/prop_rover_aki.glb (+ blender/rover_aki.blend)
    - assets/models/prop_fuel_can.glb (+ blender/fuel_can.blend)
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


def make_pbr_tex(name_prefix: str, rgb: tuple[float, float, float], rough_base: float, seed: int, metallic: float = 0.2, stripe_rgb: tuple[float, float, float] | None = None) -> bpy.types.Material:
    sz = 128
    alb, rgh, hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4
            grit = tile_fbm(u, v, 8, 3, seed)
            scuff = 1.0 if tile_fbm(u, v, 6, 2, seed + 193) > 0.75 else 0.0
            hgt[y * sz + x] = clamp01(0.45 + grit * 0.28 - scuff * 0.22)
            tone = 0.85 + grit * 0.28
            use_stripe = (stripe_rgb is not None) and (0.42 < v < 0.56)
            base_c = stripe_rgb if use_stripe else rgb
            r_c = lerp(base_c[0] * tone, 0.34, scuff * 0.45)
            g_c = lerp(base_c[1] * tone, 0.34, scuff * 0.45)
            b_c = lerp(base_c[2] * tone, 0.36, scuff * 0.45)
            alb[idx], alb[idx + 1], alb[idx + 2], alb[idx + 3] = clamp01(r_c), clamp01(g_c), clamp01(b_c), 1.0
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


def build_rover_aki() -> None:
    """Heavy 0.30m x 0.21m x 0.24m Rover Aki (12V/24V Vehicle Battery)."""
    clear_scene()
    mats = [
        make_pbr_tex("aki_casing", (0.14, 0.17, 0.22), 0.72, 4101, metallic=0.18, stripe_rgb=(0.88, 0.56, 0.10)),
        make_pbr_tex("aki_top", (0.10, 0.12, 0.16), 0.60, 4217, metallic=0.12),
        make_flat_material("AkiTerminalPos", (0.86, 0.16, 0.14, 1.0), 0.25, 0.38),
        make_flat_material("AkiTerminalNeg", (0.14, 0.44, 0.90, 1.0), 0.25, 0.38),
        make_flat_material("AkiBrassPost", (0.85, 0.68, 0.28, 1.0), 0.90, 0.26),
        make_flat_material("AkiLed", (0.20, 0.95, 0.88, 1.0), 0.1, 0.15, emission=3.0),
    ]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Main heavy casing + vertical stiffening ribs
    add_box(bm, uv, (0.28, 0.19, 0.175), (0.0, 0.0, -0.012), 0, bevel_w=0.008)
    for rx in (-0.09, -0.03, 0.03, 0.09):
        add_box(bm, uv, (0.016, 0.204, 0.145), (rx, 0.0, -0.015), 0, bevel_w=0.003)
    # Reinforced top manifold cover + bottom mounting flange
    add_box(bm, uv, (0.295, 0.205, 0.036), (0.0, 0.0, 0.088), 1, bevel_w=0.006)
    add_box(bm, uv, (0.300, 0.210, 0.022), (0.0, 0.0, -0.105), 1, bevel_w=0.004)
    # Top carry handle arch
    add_box(bm, uv, (0.020, 0.024, 0.044), (-0.085, 0.0, 0.124), 1, bevel_w=0.003)
    add_box(bm, uv, (0.020, 0.024, 0.044), (0.085, 0.0, 0.124), 1, bevel_w=0.003)
    add_box(bm, uv, (0.195, 0.028, 0.020), (0.0, 0.0, 0.146), 1, bevel_w=0.004)
    # Twin lead terminals (+ red left, - blue right) + brass posts
    add_box(bm, uv, (0.046, 0.046, 0.018), (-0.102, -0.052, 0.112), 2, bevel_w=0.003)
    add_cyl(bm, uv, 0.015, 0.030, (-0.102, -0.052, 0.126), 4)
    add_box(bm, uv, (0.046, 0.046, 0.018), (0.102, -0.052, 0.112), 3, bevel_w=0.003)
    add_cyl(bm, uv, 0.015, 0.030, (0.102, -0.052, 0.126), 4)
    # 6 top cell vent plugs
    for cx in (-0.095, -0.057, -0.019, 0.019, 0.057, 0.095):
        add_cyl(bm, uv, 0.013, 0.012, (cx, 0.045, 0.108), 1)
    # Front charge health status LED bar
    add_box(bm, uv, (0.075, 0.012, 0.020), (0.0, -0.102, 0.035), 5)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    mesh = bpy.data.meshes.new("prop_rover_aki_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("prop_rover_aki", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(PROJECT_DIR, "blender", "rover_aki.blend"))
    os.makedirs(MODELS_DIR, exist_ok=True)
    out_glb = os.path.join(MODELS_DIR, "prop_rover_aki.glb")
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB")
    print(f"Exported {out_glb}")


def build_fuel_can() -> None:
    """Heavy 0.25m x 0.15m x 0.34m Expedition Red Fuel Jerrycan (Bensin)."""
    clear_scene()
    mats = [
        make_pbr_tex("fuel_can_body", (0.64, 0.11, 0.09), 0.56, 5119, metallic=0.28),
        make_pbr_tex("fuel_can_trim", (0.14, 0.16, 0.19), 0.68, 5233, metallic=0.35),
        make_flat_material("FuelHazardCap", (0.94, 0.72, 0.12, 1.0), 0.12, 0.42),
        make_flat_material("FuelNozzleBrass", (0.78, 0.62, 0.26, 1.0), 0.88, 0.28),
    ]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Main jerrycan body + recessed/stamped X side ribs + bottom bumper rim
    add_box(bm, uv, (0.23, 0.138, 0.245), (0.0, 0.0, -0.028), 0, bevel_w=0.014)
    add_box(bm, uv, (0.242, 0.148, 0.024), (0.0, 0.0, -0.145), 1, bevel_w=0.005)
    # Crossed X stamping ribs on both flat sides
    for sy in (-0.072, 0.072):
        add_box(bm, uv, (0.155, 0.012, 0.022), (0.0, sy, -0.028), 0, bevel_w=0.003, rot_euler=(0.0, 0.62, 0.0))
        add_box(bm, uv, (0.155, 0.012, 0.022), (0.0, sy, -0.028), 0, bevel_w=0.003, rot_euler=(0.0, -0.62, 0.0))
    # Top grip bridge (cutout look via upper shoulder pillars + bar)
    add_box(bm, uv, (0.135, 0.115, 0.042), (-0.045, 0.0, 0.105), 0, bevel_w=0.008)
    add_box(bm, uv, (0.028, 0.095, 0.045), (-0.098, 0.0, 0.142), 0, bevel_w=0.006)
    add_box(bm, uv, (0.028, 0.095, 0.045), (0.010, 0.0, 0.142), 0, bevel_w=0.006)
    add_box(bm, uv, (0.145, 0.040, 0.026), (-0.044, 0.0, 0.162), 1, bevel_w=0.005)
    # Angled filler neck + screw cap + pour spout collar
    add_cyl(bm, uv, 0.026, 0.046, (0.078, 0.0, 0.110), 2, rot_euler=(0.0, 0.58, 0.0))
    add_cyl(bm, uv, 0.032, 0.022, (0.094, 0.0, 0.134), 2, rot_euler=(0.0, 0.58, 0.0))
    add_cyl(bm, uv, 0.015, 0.035, (0.106, 0.0, 0.152), 3, rot_euler=(0.0, 0.58, 0.0))
    # Yellow hazard label badge on front side
    add_box(bm, uv, (0.095, 0.010, 0.032), (0.0, -0.072, 0.055), 2, bevel_w=0.002)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    mesh = bpy.data.meshes.new("prop_fuel_can_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("prop_fuel_can", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(PROJECT_DIR, "blender", "fuel_can.blend"))
    os.makedirs(MODELS_DIR, exist_ok=True)
    out_glb = os.path.join(MODELS_DIR, "prop_fuel_can.glb")
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB")
    print(f"Exported {out_glb}")


if __name__ == "__main__":
    build_rover_aki()
    build_fuel_can()
