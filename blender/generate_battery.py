"""Retro-gritty SAR Dual-Cell Battery Pack generator for Ekspedisi Katai Merah.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_battery.py

Generates:
    - 128x128 Closest-ready rugged polymer & hazard amber textures in assets/textures/
    - Editable Blender file: blender/battery.blend
    - Game-ready GLB: assets/models/prop_battery.glb
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "battery.blend")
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
    b_alb, b_rgh, b_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    y_alb, y_rgh, y_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4
            grit = tile_fbm(u, v, 8, 3, 3109)
            scuff = 1.0 if tile_fbm(u, v, 6, 2, 3307) > 0.74 else 0.0
            b_hgt[y * sz + x] = clamp01(0.45 + grit * 0.30 - scuff * 0.2)
            base = 0.13 + grit * 0.07 + scuff * 0.10
            b_alb[idx] = clamp01(base * 0.94)
            b_alb[idx + 1] = clamp01(base)
            b_alb[idx + 2] = clamp01(base * 1.12)
            b_alb[idx + 3] = 1.0
            b_rgh[idx] = b_rgh[idx + 1] = b_rgh[idx + 2] = clamp01(0.76 - scuff * 0.22)
            b_rgh[idx + 3] = 1.0

            wear = tile_fbm(u, v, 10, 3, 3511)
            stripe = 1.0 if ((u + v) * 6.0) % 1.0 < 0.22 else 0.0
            chip = 1.0 if wear > 0.78 else 0.0
            y_hgt[y * sz + x] = clamp01(0.55 + wear * 0.20 - chip * 0.25)
            tone = 0.84 + wear * 0.20
            y_alb[idx] = clamp01(lerp(lerp(0.92 * tone, 0.20, stripe), 0.30, chip))
            y_alb[idx + 1] = clamp01(lerp(lerp(0.68 * tone, 0.20, stripe), 0.28, chip))
            y_alb[idx + 2] = clamp01(lerp(lerp(0.10 * tone, 0.22, stripe), 0.26, chip))
            y_alb[idx + 3] = 1.0
            y_rgh[idx] = y_rgh[idx + 1] = y_rgh[idx + 2] = clamp01(0.46 + chip * 0.30)
            y_rgh[idx + 3] = 1.0

    return {
        "casing": {
            "albedo": save_rgba_png("battery_casing_albedo", sz, b_alb, "sRGB"),
            "normal": save_rgba_png("battery_casing_normal", sz, heightmap_to_normal_rgba(b_hgt, sz, 2.5), "Non-Color"),
            "rough": save_rgba_png("battery_casing_rough", sz, b_rgh, "Non-Color"),
        },
        "hazard": {
            "albedo": save_rgba_png("battery_hazard_albedo", sz, y_alb, "sRGB"),
            "normal": save_rgba_png("battery_hazard_normal", sz, heightmap_to_normal_rgba(y_hgt, sz, 2.4), "Non-Color"),
            "rough": save_rgba_png("battery_hazard_rough", sz, y_rgh, "Non-Color"),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image], metallic: float = 0.15) -> bpy.types.Material:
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


def make_flat_material(name: str, color: tuple[float, float, float, float], metallic: float, roughness: float, emission_strength: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emission_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = color
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_box(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    size: tuple[float, float, float],
    center: tuple[float, float, float],
    mat_index: int,
    bevel_width: float = 0.0,
) -> None:
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    xform = Matrix.Translation(center) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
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
                    lp[uv_layer].uv = (p.x * 3.0 + 0.5, p.y * 3.0 + 0.5)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 3.0 + 0.5, p.z * 3.0 + 0.5)
                else:
                    lp[uv_layer].uv = (p.x * 3.0 + 0.5, p.z * 3.0 + 0.5)


def add_cylinder(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    radius: float,
    depth: float,
    center: tuple[float, float, float],
    mat_index: int,
) -> None:
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=10,
        radius1=radius,
        radius2=radius,
        depth=depth,
        matrix=Matrix.Translation(center),
    )
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_index
            for lp in f.loops:
                p = lp.vert.co
                lp[uv_layer].uv = (p.x * 3.0 + 0.5, p.z * 3.0 + 0.5)


def build_battery(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Build 0.14m wide x 0.095m deep x 0.19m tall centered dual-cell SAR Battery Pack."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Twin cylindrical cell ribs + main dark polymer housing
    for cx in (-0.032, 0.032):
        add_cylinder(bm, uv_layer, 0.040, 0.155, (cx, 0.0, -0.005), mat_index=0)
    add_box(bm, uv_layer, (0.128, 0.072, 0.152), (0.0, 0.0, -0.005), mat_index=0, bevel_width=0.008)

    # Top & bottom hazard amber reinforced caps
    add_box(bm, uv_layer, (0.136, 0.088, 0.028), (0.0, 0.0, 0.068), mat_index=1, bevel_width=0.006)
    add_box(bm, uv_layer, (0.136, 0.088, 0.024), (0.0, 0.0, -0.080), mat_index=1, bevel_width=0.006)
    # Center amber grip strap
    add_box(bm, uv_layer, (0.134, 0.086, 0.026), (0.0, 0.0, -0.010), mat_index=1, bevel_width=0.004)

    # Twin copper/brass power terminals on top
    for tx in (-0.032, 0.032):
        add_cylinder(bm, uv_layer, 0.014, 0.022, (tx, 0.0, 0.092), mat_index=2)

    # Glowing emerald-cyan charge indicator LED bars on front (-Y -> +Z in Godot)
    for lx in (-0.030, -0.010, 0.010, 0.030):
        add_box(bm, uv_layer, (0.014, 0.010, 0.022), (lx, -0.043, 0.028), mat_index=3)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_battery_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_battery", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    return obj


def main() -> None:
    clear_scene()
    textures = generate_textures()
    mats = [
        make_pbr_material("BatteryCasing", textures["casing"], metallic=0.22),
        make_pbr_material("BatteryHazard", textures["hazard"], metallic=0.10),
        make_flat_material("BatteryBrass", (0.86, 0.64, 0.24, 1.0), metallic=0.92, roughness=0.26),
        make_flat_material("BatteryChargeLed", (0.24, 0.96, 0.68, 1.0), metallic=0.10, roughness=0.12, emission_strength=3.2),
    ]
    build_battery(mats)

    os.makedirs(os.path.dirname(BLEND_PATH), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    os.makedirs(MODELS_DIR, exist_ok=True)
    glb_path = os.path.join(MODELS_DIR, "prop_battery.glb")
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB")
    print(f"Exported {glb_path}")


if __name__ == "__main__":
    main()
