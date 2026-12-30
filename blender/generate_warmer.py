"""Generates 3D retro-sci-fi Portable Thermal Warmer (Penghangat) asset.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_warmer.py

Outputs:
    - assets/models/prop_warmer.glb (+ blender/warmer.blend), powered ON
    - assets/models/prop_warmer_off.glb (+ blender/warmer_off.blend), powered OFF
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


def make_pbr_tex(name_prefix: str, rgb: tuple[float, float, float], rough_base: float, seed: int, metallic: float = 0.28) -> bpy.types.Material:
    sz = 128
    alb, rgh, hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4
            grit = tile_fbm(u, v, 8, 3, seed)
            scuff = 1.0 if tile_fbm(u, v, 6, 2, seed + 131) > 0.75 else 0.0
            hgt[y * sz + x] = clamp01(0.45 + grit * 0.26 - scuff * 0.18)
            tone = 0.85 + grit * 0.26
            alb[idx] = clamp01(lerp(rgb[0] * tone, 0.34, scuff * 0.4))
            alb[idx + 1] = clamp01(lerp(rgb[1] * tone, 0.34, scuff * 0.4))
            alb[idx + 2] = clamp01(lerp(rgb[2] * tone, 0.36, scuff * 0.4))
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
                    lp[uv_layer].uv = (p.x * 3.0 + 0.5, p.y * 3.0 + 0.5)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 3.0 + 0.5, p.z * 3.0 + 0.5)
                else:
                    lp[uv_layer].uv = (p.x * 3.0 + 0.5, p.z * 3.0 + 0.5)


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


def export_warmer_off(obj: bpy.types.Object) -> None:
    """Export the same mesh silhouette with completely non-emissive coils.

    Call after exporting and saving the ON asset, or on a freshly loaded ON
    blend. Never save over the original warmer.blend from this function.
    """
    coil_slot = next((i for i, mat in enumerate(obj.data.materials)
                      if mat is not None and mat.name.startswith("WarmerCoilGlow")), None)
    if coil_slot is None:
        raise RuntimeError("WarmerCoilGlow material not found")
    cold_coil = make_flat_material("WarmerCoilCold", (0.095, 0.052, 0.025, 1.0), 0.24, 0.72)
    cold_coil.diffuse_color = (0.095, 0.052, 0.025, 1.0)
    bsdf = cold_coil.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Emission Color"].default_value = (0.0, 0.0, 0.0, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 0.0
    obj.data.materials[coil_slot] = cold_coil
    obj.name = "prop_warmer_off"
    obj.data.name = "prop_warmer_off_Mesh"
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(PROJECT_DIR, "blender", "warmer_off.blend"))
    out_glb = os.path.join(MODELS_DIR, "prop_warmer_off.glb")
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB")
    print(f"Exported {out_glb}")


def build_warmer() -> None:
    """Handheld / Portable Thermal Warmer Unit (0.16m wide x 0.10m deep x 0.22m tall)."""
    clear_scene()
    mats = [
        make_pbr_tex("warmer_chassis", (0.18, 0.22, 0.26), 0.66, 8101, metallic=0.32),
        make_pbr_tex("warmer_trim", (0.86, 0.42, 0.10), 0.48, 8219, metallic=0.16),
        make_flat_material("WarmerCoilGlow", (1.0, 0.42, 0.08, 1.0), 0.12, 0.22, emission=3.8),
        make_flat_material("WarmerGrilleSteel", (0.10, 0.11, 0.13, 1.0), 0.78, 0.36),
    ]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Main insulated body + orange thermal bumper rails + lower grip
    add_box(bm, uv, (0.145, 0.082, 0.165), (0.0, 0.0, -0.01), 0, bevel_w=0.008)
    add_box(bm, uv, (0.158, 0.092, 0.024), (0.0, 0.0, 0.068), 1, bevel_w=0.005)
    add_box(bm, uv, (0.158, 0.092, 0.024), (0.0, 0.0, -0.088), 1, bevel_w=0.005)
    # Top carrying handle bar
    add_box(bm, uv, (0.018, 0.022, 0.036), (-0.052, 0.0, 0.096), 3)
    add_box(bm, uv, (0.018, 0.022, 0.036), (0.052, 0.0, 0.096), 3)
    add_box(bm, uv, (0.124, 0.024, 0.016), (0.0, 0.0, 0.112), 1, bevel_w=0.003)

    # Front glowing thermal coil plate + horizontal protective grate bars (-Y faces forward/outward)
    add_box(bm, uv, (0.110, 0.014, 0.105), (0.0, -0.040, -0.005), 2)
    for gz in (-0.044, -0.022, 0.0, 0.022, 0.044):
        add_box(bm, uv, (0.122, 0.010, 0.008), (0.0, -0.048, gz - 0.005), 3)
    for gx in (-0.042, 0.0, 0.042):
        add_box(bm, uv, (0.008, 0.010, 0.110), (gx, -0.048, -0.005), 3)

    # Rear glowing coil plate too (looks great in viewmodel facing player!) + battery compartment bulge
    add_box(bm, uv, (0.096, 0.012, 0.086), (0.0, 0.040, 0.002), 2)
    for gz in (-0.028, 0.0, 0.028):
        add_box(bm, uv, (0.106, 0.010, 0.008), (0.0, 0.047, gz + 0.002), 3)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    mesh = bpy.data.meshes.new("prop_warmer_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("prop_warmer", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(PROJECT_DIR, "blender", "warmer.blend"))
    os.makedirs(MODELS_DIR, exist_ok=True)
    out_glb = os.path.join(MODELS_DIR, "prop_warmer.glb")
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB")
    print(f"Exported {out_glb}")
    export_warmer_off(obj)


if __name__ == "__main__":
    build_warmer()
