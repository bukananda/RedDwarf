"""Retro-gritty SAR Field Expedition Backpack generator for Ekspedisi Katai Merah.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_backpack.py

Generates:
    - 128x128 Closest-ready heavy cordura & orange trim textures in assets/textures/
    - Editable Blender file: blender/backpack.blend
    - Game-ready GLB: assets/models/prop_backpack.glb
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "backpack.blend")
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


def generate_textures() -> dict[str, dict[str, bpy.types.Image]]:
    sz = 128
    # Rugged olive-slate SAR cordura weave (Lv1)
    c_alb, c_rgh, c_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # Rescue orange vinyl trim & buckles
    o_alb, o_rgh, o_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # Expedition deep teal-cobalt weave (Lv2)
    t_alb, t_rgh, t_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # Heavy Exo titanium-graphite ballistic composite (Lv3)
    a_alb, a_rgh, a_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4
            weave = 0.5 + 0.5 * math.sin(u * math.tau * 22.0) * math.cos(v * math.tau * 22.0)
            grit = tile_fbm(u, v, 8, 3, 2107)
            scuff = 1.0 if tile_fbm(u, v, 6, 2, 2341) > 0.72 else 0.0
            c_hgt[y * sz + x] = clamp01(0.45 + weave * 0.25 + grit * 0.20 - scuff * 0.15)
            tone = 0.80 + weave * 0.14 + grit * 0.18 + scuff * 0.12
            c_alb[idx] = clamp01(0.16 * tone)
            c_alb[idx + 1] = clamp01(0.21 * tone)
            c_alb[idx + 2] = clamp01(0.22 * tone)
            c_alb[idx + 3] = 1.0
            c_rgh[idx] = c_rgh[idx + 1] = c_rgh[idx + 2] = clamp01(0.84 - scuff * 0.18)
            c_rgh[idx + 3] = 1.0

            wear = tile_fbm(u, v, 10, 3, 2503)
            edge_chip = 1.0 if wear > 0.76 else 0.0
            o_hgt[y * sz + x] = clamp01(0.55 + wear * 0.2 - edge_chip * 0.25)
            t2 = 0.82 + wear * 0.22
            o_alb[idx] = clamp01(lerp(0.84 * t2, 0.28, edge_chip))
            o_alb[idx + 1] = clamp01(lerp(0.32 * t2, 0.26, edge_chip))
            o_alb[idx + 2] = clamp01(lerp(0.08 * t2, 0.24, edge_chip))
            o_alb[idx + 3] = 1.0
            o_rgh[idx] = o_rgh[idx + 1] = o_rgh[idx + 2] = clamp01(0.54 + edge_chip * 0.25)
            o_rgh[idx + 3] = 1.0

            ripstop = 0.5 + 0.5 * math.sin(u * math.tau * 18.0) * math.sin(v * math.tau * 18.0)
            t_hgt[y * sz + x] = clamp01(0.46 + ripstop * 0.22 + grit * 0.18 - scuff * 0.12)
            tone_t = 0.84 + ripstop * 0.14 + grit * 0.16 + scuff * 0.10
            t_alb[idx] = clamp01(0.11 * tone_t)
            t_alb[idx + 1] = clamp01(0.34 * tone_t)
            t_alb[idx + 2] = clamp01(0.42 * tone_t)
            t_alb[idx + 3] = 1.0
            t_rgh[idx] = t_rgh[idx + 1] = t_rgh[idx + 2] = clamp01(0.74 - scuff * 0.16)
            t_rgh[idx + 3] = 1.0

            hex_grid = 1.0 if (int(u * 12.0) + int(v * 12.0)) % 2 == 0 else 0.7
            a_hgt[y * sz + x] = clamp01(0.52 + hex_grid * 0.18 + wear * 0.15 - edge_chip * 0.20)
            tone_a = 0.82 + hex_grid * 0.12 + wear * 0.18
            a_alb[idx] = clamp01(lerp(0.18 * tone_a, 0.34, edge_chip))
            a_alb[idx + 1] = clamp01(lerp(0.20 * tone_a, 0.35, edge_chip))
            a_alb[idx + 2] = clamp01(lerp(0.25 * tone_a, 0.38, edge_chip))
            a_alb[idx + 3] = 1.0
            a_rgh[idx] = a_rgh[idx + 1] = a_rgh[idx + 2] = clamp01(0.42 + edge_chip * 0.20)
            a_rgh[idx + 3] = 1.0

    return {
        "cordura": {
            "albedo": save_rgba_png("backpack_cordura_albedo", sz, c_alb, "sRGB"),
            "normal": save_rgba_png("backpack_cordura_normal", sz, heightmap_to_normal_rgba(c_hgt, sz, 2.5), "Non-Color"),
            "rough": save_rgba_png("backpack_cordura_rough", sz, c_rgh, "Non-Color"),
        },
        "orange": {
            "albedo": save_rgba_png("backpack_orange_albedo", sz, o_alb, "sRGB"),
            "normal": save_rgba_png("backpack_orange_normal", sz, heightmap_to_normal_rgba(o_hgt, sz, 2.4), "Non-Color"),
            "rough": save_rgba_png("backpack_orange_rough", sz, o_rgh, "Non-Color"),
        },
        "lv2_teal": {
            "albedo": save_rgba_png("backpack_lv2_teal_albedo", sz, t_alb, "sRGB"),
            "normal": save_rgba_png("backpack_lv2_teal_normal", sz, heightmap_to_normal_rgba(t_hgt, sz, 2.5), "Non-Color"),
            "rough": save_rgba_png("backpack_lv2_teal_rough", sz, t_rgh, "Non-Color"),
        },
        "lv3_armor": {
            "albedo": save_rgba_png("backpack_lv3_armor_albedo", sz, a_alb, "sRGB"),
            "normal": save_rgba_png("backpack_lv3_armor_normal", sz, heightmap_to_normal_rgba(a_hgt, sz, 2.6), "Non-Color"),
            "rough": save_rgba_png("backpack_lv3_armor_rough", sz, a_rgh, "Non-Color"),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image], metallic: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        return mat
    tc = nt.nodes.new("ShaderNodeTexCoord")

    def add_tex(img: bpy.types.Image, y_pos: float) -> bpy.types.ShaderNodeTexImage:
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        node.interpolation = "Closest"
        node.location = (-440, y_pos)
        nt.links.new(tc.outputs["UV"], node.inputs["Vector"])
        return node

    t_alb = add_tex(tex_set["albedo"], 260)
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])
    t_rgh = add_tex(tex_set["rough"], 0)
    nt.links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])
    t_nrm = add_tex(tex_set["normal"], -260)
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.location = (-180, -260)
    nt.links.new(t_nrm.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def make_emissive_material(name: str, color: tuple[float, float, float, float], strength: float) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = 0.20
        bsdf.inputs["Emission Color"].default_value = color
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def add_box(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    size: tuple[float, float, float],
    center: tuple[float, float, float],
    mat_index: int,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    bevel_width: float = 0.0,
) -> None:
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    xform = Matrix.Translation(center) @ rot @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    for v in verts:
        v.co = xform @ v.co
    vset = set(verts)
    if bevel_width > 0.0:
        edges = [e for e in bm.edges if all(v in vset for v in e.verts)]
        b_res = bmesh.ops.bevel(bm, geom=edges, offset=bevel_width, segments=1, affect="EDGES")
        vset.update(b_res.get("verts", []))
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_index
            n = f.normal
            for lp in f.loops:
                p = lp.vert.co
                if abs(n.z) >= abs(n.x) and abs(n.z) >= abs(n.y):
                    lp[uv_layer].uv = (p.x * 2.2 + 0.5, p.y * 2.2 + 0.5)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 2.2 + 0.5, p.z * 2.2 + 0.5)
                else:
                    lp[uv_layer].uv = (p.x * 2.2 + 0.5, p.z * 2.2 + 0.5)


def build_backpack(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Build 0.34m wide x 0.22m deep x 0.42m tall centered SAR Expedition Backpack."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Main padded expedition shell (front faces -Y in Blender -> +Z in Godot)
    add_box(bm, uv_layer, (0.31, 0.16, 0.38), (0.0, 0.0, 0.0), mat_index=0, bevel_width=0.025)
    # Top storm flap + rescue orange top handle
    add_box(bm, uv_layer, (0.32, 0.18, 0.10), (0.0, -0.01, 0.16), mat_index=1, bevel_width=0.018)
    add_box(bm, uv_layer, (0.14, 0.04, 0.03), (0.0, 0.02, 0.225), mat_index=1, bevel_width=0.005)
    # Rear lower cargo pouch + orange buckle straps
    add_box(bm, uv_layer, (0.25, 0.065, 0.20), (0.0, -0.10, -0.05), mat_index=0, bevel_width=0.015)
    for sx in (-0.085, 0.085):
        add_box(bm, uv_layer, (0.038, 0.025, 0.24), (sx, -0.095, 0.04), mat_index=1, bevel_width=0.004)
    # Side utility pockets for battery/tool stashing
    for sx in (-0.17, 0.17):
        add_box(bm, uv_layer, (0.045, 0.11, 0.20), (sx, 0.0, -0.05), mat_index=0, bevel_width=0.010)
    # Front shoulder harness straps (+Y face)
    for sx in (-0.10, 0.10):
        add_box(bm, uv_layer, (0.055, 0.04, 0.30), (sx, 0.095, 0.01), mat_index=1, bevel_width=0.006)
    # Glowing cyan SAR reflective strip on storm flap
    add_box(bm, uv_layer, (0.18, 0.015, 0.024), (0.0, -0.104, 0.16), mat_index=2)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_backpack_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_backpack", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    return obj


def build_backpack_lv2(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Level 2 Expedition Field Pack (6 slots): wider teal-slate body, dual side panniers, & upper sleeping roll."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Expanded padded shell (0.37m x 0.20m x 0.45m)
    add_box(bm, uv_layer, (0.36, 0.19, 0.44), (0.0, 0.0, 0.02), mat_index=0, bevel_width=0.025)
    # Top storm hood + amber-gold expedition sleeping roll
    add_box(bm, uv_layer, (0.37, 0.21, 0.11), (0.0, -0.01, 0.21), mat_index=1, bevel_width=0.018)
    add_box(bm, uv_layer, (0.34, 0.13, 0.11), (0.0, -0.02, 0.295), mat_index=0, bevel_width=0.030)
    # Twin rear stacked cargo compartments
    add_box(bm, uv_layer, (0.29, 0.09, 0.18), (0.0, -0.125, -0.09), mat_index=0, bevel_width=0.015)
    add_box(bm, uv_layer, (0.25, 0.075, 0.13), (0.0, -0.120, 0.08), mat_index=0, bevel_width=0.012)
    for sx in (-0.10, 0.10):
        add_box(bm, uv_layer, (0.042, 0.025, 0.34), (sx, -0.125, 0.04), mat_index=1, bevel_width=0.004)
    # Enlarged dual side pannier pouches
    for sx in (-0.215, 0.215):
        add_box(bm, uv_layer, (0.075, 0.15, 0.28), (sx, 0.0, -0.03), mat_index=0, bevel_width=0.014)
        add_box(bm, uv_layer, (0.080, 0.03, 0.06), (sx, -0.06, 0.05), mat_index=1)
    # Shoulder harness straps
    for sx in (-0.115, 0.115):
        add_box(bm, uv_layer, (0.06, 0.045, 0.34), (sx, 0.11, 0.02), mat_index=1, bevel_width=0.006)
    # Twin glowing Lv2 cyan telemetry strips
    add_box(bm, uv_layer, (0.22, 0.016, 0.025), (0.0, -0.126, 0.21), mat_index=2)
    add_box(bm, uv_layer, (0.14, 0.016, 0.020), (0.0, -0.172, -0.04), mat_index=2)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_backpack_lv2_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_backpack_lv2", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    return obj


def build_backpack_lv3(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Level 3 Heavy Exo-Frame Pack (7 + 1 Large Item Cradle): armored shell + external frame + lower heavy rack."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Reinforced armored cargo core
    add_box(bm, uv_layer, (0.40, 0.22, 0.50), (0.0, 0.0, 0.04), mat_index=0, bevel_width=0.024)
    # External titanium exo-frame rails along sides & top arch
    for sx in (-0.21, 0.21):
        add_box(bm, uv_layer, (0.036, 0.055, 0.58), (sx, 0.06, 0.02), mat_index=1, bevel_width=0.006)
    add_box(bm, uv_layer, (0.44, 0.06, 0.042), (0.0, 0.06, 0.31), mat_index=1, bevel_width=0.006)
    # Lower protruding Heavy Equipment Cradle (for Black Box & oversized salvage!)
    add_box(bm, uv_layer, (0.38, 0.20, 0.048), (0.0, -0.14, -0.24), mat_index=1, bevel_width=0.008)
    for sx in (-0.17, 0.17):
        add_box(bm, uv_layer, (0.035, 0.22, 0.12), (sx, -0.14, -0.19), mat_index=1, bevel_width=0.005)
    add_box(bm, uv_layer, (0.36, 0.025, 0.04), (0.0, -0.24, -0.18), mat_index=1, bevel_width=0.004)
    # Armored top module + dual side canisters
    add_box(bm, uv_layer, (0.42, 0.23, 0.12), (0.0, -0.02, 0.26), mat_index=1, bevel_width=0.016)
    for sx in (-0.245, 0.245):
        add_box(bm, uv_layer, (0.085, 0.16, 0.32), (sx, -0.01, 0.03), mat_index=0, bevel_width=0.014)
    # Rear upper armored bulkhead
    add_box(bm, uv_layer, (0.32, 0.10, 0.24), (0.0, -0.14, 0.08), mat_index=0, bevel_width=0.016)
    # Heavy shoulder harness
    for sx in (-0.125, 0.125):
        add_box(bm, uv_layer, (0.068, 0.05, 0.38), (sx, 0.125, 0.03), mat_index=1, bevel_width=0.006)
    # High-output Lv3 glowing gold/cyan status array
    add_box(bm, uv_layer, (0.26, 0.018, 0.030), (0.0, -0.14, 0.27), mat_index=2)
    add_box(bm, uv_layer, (0.20, 0.018, 0.022), (0.0, -0.195, 0.08), mat_index=2)
    add_box(bm, uv_layer, (0.24, 0.018, 0.020), (0.0, -0.252, -0.18), mat_index=2)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_backpack_lv3_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_backpack_lv3", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    return obj


def _export_single(obj: bpy.types.Object, filepath: str) -> None:
    orig = obj.location.copy()
    obj.location = (0.0, 0.0, 0.0)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=filepath, export_format="GLB", use_selection=True, export_apply=True)
    obj.location = orig
    print(f"Exported {filepath}")


def main() -> None:
    clear_scene()
    textures = generate_textures()
    m_cordura = make_pbr_material("BackpackCordura", textures["cordura"], metallic=0.05)
    m_orange = make_pbr_material("BackpackOrangeTrim", textures["orange"], metallic=0.12)
    m_glow_cyan = make_emissive_material("BackpackTagGlow", (0.28, 0.92, 1.0, 1.0), strength=2.2)

    m_lv2 = make_pbr_material("BackpackLv2Teal", textures["lv2_teal"], metallic=0.08)
    m_lv3 = make_pbr_material("BackpackLv3Armor", textures["lv3_armor"], metallic=0.35)
    m_glow_gold = make_emissive_material("BackpackLv3Glow", (1.0, 0.78, 0.22, 1.0), strength=2.6)

    os.makedirs(MODELS_DIR, exist_ok=True)

    b1 = build_backpack([m_cordura, m_orange, m_glow_cyan])
    _export_single(b1, os.path.join(MODELS_DIR, "prop_backpack.glb"))

    b2 = build_backpack_lv2([m_lv2, m_orange, m_glow_cyan])
    b2.location = (0.85, 0.0, 0.0)
    _export_single(b2, os.path.join(MODELS_DIR, "prop_backpack_lv2.glb"))

    b3 = build_backpack_lv3([m_lv3, m_orange, m_glow_gold])
    b3.location = (1.75, 0.0, 0.0)
    _export_single(b3, os.path.join(MODELS_DIR, "prop_backpack_lv3.glb"))

    os.makedirs(os.path.dirname(BLEND_PATH), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)


if __name__ == "__main__":
    main()
