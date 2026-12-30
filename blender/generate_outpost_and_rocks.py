"""Retro-gritty Abandoned Research Outpost & Alien Valley Rock/Cliff generator.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_outpost_and_rocks.py

Generates:
    - Textures in assets/textures/ (outpost_wall_*, outpost_teal_*, rock_basalt_*)
    - Editable Blender file: blender/outpost_and_rocks.blend
    - Game-ready GLBs with -convcolonly colliders in assets/models/:
        - prop_research_outpost.glb (enterable hab module with lab table inside)
        - env_rock_01..03.glb (crouch-cover basalt boulders)
        - env_cliff_ridge_01..02.glb (tall valley cliff/ridge walls)
"""

import math
import os
import random
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "outpost_and_rocks.blend")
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
        total += tile_value_noise(u, v, p, seed + o * 79) * amp
        norm += amp
        amp *= 0.5
        p *= 2
    return total / max(1e-6, norm)


def _png_chunk(tag: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(tag + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)


def save_rgba_png(name: str, size: int, pixels_rgba: list[float], colorspace: str = "sRGB") -> bpy.types.Image:
    os.makedirs(TEXTURES_DIR, exist_ok=True)
    filepath = os.path.join(TEXTURES_DIR, f"{name}.png")
    rows = bytearray()
    row_stride = size * 4
    for y in range(size - 1, -1, -1):
        rows.append(0)
        base = y * row_stride
        for x in range(row_stride):
            val = pixels_rgba[base + x]
            rows.append(0 if val <= 0.0 else (255 if val >= 1.0 else int(val * 255.0 + 0.5)))

    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(rows), level=6)
    png_bytes = b"\x89PNG\r\n\x1a\n" + _png_chunk(b"IHDR", ihdr) + _png_chunk(b"IDAT", idat) + _png_chunk(b"IEND", b"")
    with open(filepath, "wb") as f:
        f.write(png_bytes)

    img = bpy.data.images.load(filepath)
    img.name = name
    img.colorspace_settings.name = colorspace
    return img


def heightmap_to_normal_rgba(height: list[float], size: int, strength: float = 3.0) -> list[float]:
    out = [0.0] * (size * size * 4)
    for y in range(size):
        ym = (y - 1) % size
        yp = (y + 1) % size
        for x in range(size):
            xm = (x - 1) % size
            xp = (x + 1) % size
            dx = (height[y * size + xp] - height[y * size + xm]) * strength
            dy = (height[yp * size + x] - height[ym * size + x]) * strength
            nx, ny, nz = -dx, -dy, 1.0
            inv_len = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            idx = (y * size + x) * 4
            out[idx] = (nx * inv_len) * 0.5 + 0.5
            out[idx + 1] = (ny * inv_len) * 0.5 + 0.5
            out[idx + 2] = (nz * inv_len) * 0.5 + 0.5
            out[idx + 3] = 1.0
    return out


def generate_textures() -> dict[str, dict[str, bpy.types.Image]]:
    sz = 128

    # 1. Weathered Lab Panel (dirty pale slate with rust stains & panel seams)
    w_alb, w_rgh, w_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            grime = tile_fbm(u, v, 6, 3, 1301)
            rust = 1.0 if tile_fbm(u, v, 10, 3, 1319) > 0.68 else 0.0
            seam = (abs((u * 2.0) % 1.0 - 0.5) > 0.475) or (abs((v * 2.0) % 1.0 - 0.5) > 0.475)
            w_hgt[y * sz + x] = clamp01(0.65 - (0.35 if seam else 0.0) - rust * 0.12)
            base = (0.42 + grime * 0.14) * (0.45 if seam else 1.0)
            i = (y * sz + x) * 4
            if rust > 0.5 and not seam:
                w_alb[i] = clamp01(base * 0.95 + 0.12)
                w_alb[i + 1] = clamp01(base * 0.62)
                w_alb[i + 2] = clamp01(base * 0.45)
            else:
                w_alb[i] = clamp01(base * 0.92)
                w_alb[i + 1] = clamp01(base * 0.94)
                w_alb[i + 2] = clamp01(base * 0.90)
            w_alb[i + 3] = 1.0
            rv = clamp01(0.82 + rust * 0.12 - grime * 0.15)
            w_rgh[i] = w_rgh[i + 1] = w_rgh[i + 2] = rv
            w_rgh[i + 3] = 1.0

    # 2. Dusty Science-Teal Expedition Trim (peeling paint & dirt)
    t_alb, t_rgh, t_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            wear = tile_fbm(u, v, 8, 3, 1361)
            chip = 1.0 if tile_fbm(u * 2.0, v, 14, 2, 1381) > 0.74 else 0.0
            t_hgt[y * sz + x] = clamp01(0.6 + wear * 0.2 - chip * 0.18)
            i = (y * sz + x) * 4
            if chip > 0.5:
                cr, cg, cb = 0.26, 0.25, 0.27
            else:
                cr, cg, cb = 0.14, 0.40, 0.38
            dirt = 0.72 + wear * 0.35
            t_alb[i] = clamp01(cr * dirt)
            t_alb[i + 1] = clamp01(cg * dirt)
            t_alb[i + 2] = clamp01(cb * dirt)
            t_alb[i + 3] = 1.0
            rv = clamp01(0.78 - chip * 0.25)
            t_rgh[i] = t_rgh[i + 1] = t_rgh[i + 2] = rv
            t_rgh[i + 3] = 1.0

    # 3. Dark Rusted Frame / Grated Metal
    f_alb, f_rgh, f_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            wear = tile_fbm(u, v, 10, 3, 1409)
            rust = 1.0 if tile_fbm(u, v, 14, 2, 1427) > 0.70 else 0.0
            f_hgt[y * sz + x] = clamp01(wear)
            i = (y * sz + x) * 4
            base = 0.11 + wear * 0.10
            f_alb[i] = clamp01(base + (0.12 if rust > 0.5 else 0.0))
            f_alb[i + 1] = clamp01(base + (0.03 if rust > 0.5 else 0.0))
            f_alb[i + 2] = clamp01(base * 1.04)
            f_alb[i + 3] = 1.0
            rv = clamp01(0.72 + rust * 0.20 - wear * 0.20)
            f_rgh[i] = f_rgh[i + 1] = f_rgh[i + 2] = rv
            f_rgh[i + 3] = 1.0

    # 4. Dark Alien Basalt / Obsidian-Violet Stratified Rock
    r_alb, r_rgh, r_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            strata = abs(math.sin(v * math.pi * 6.0 + tile_fbm(u, v, 4, 2, 1451) * 2.2))
            crag = tile_fbm(u, v, 10, 3, 1471)
            crack = 1.0 if abs(crag - 0.5) < 0.045 else 0.0
            h = clamp01(strata * 0.45 + crag * 0.55 - crack * 0.35)
            r_hgt[y * sz + x] = h
            i = (y * sz + x) * 4
            r_alb[i] = clamp01(0.08 + h * 0.14)
            r_alb[i + 1] = clamp01(0.05 + h * 0.075)
            r_alb[i + 2] = clamp01(0.07 + h * 0.10)
            r_alb[i + 3] = 1.0
            rv = clamp01(0.95 - h * 0.22)
            r_rgh[i] = r_rgh[i + 1] = r_rgh[i + 2] = rv
            r_rgh[i + 3] = 1.0

    return {
        "wall": {
            "albedo": save_rgba_png("outpost_wall_albedo", sz, w_alb, "sRGB"),
            "normal": save_rgba_png("outpost_wall_normal", sz, heightmap_to_normal_rgba(w_hgt, sz, 2.8), "Non-Color"),
            "rough": save_rgba_png("outpost_wall_rough", sz, w_rgh, "Non-Color"),
        },
        "teal": {
            "albedo": save_rgba_png("outpost_teal_albedo", sz, t_alb, "sRGB"),
            "normal": save_rgba_png("outpost_teal_normal", sz, heightmap_to_normal_rgba(t_hgt, sz, 2.6), "Non-Color"),
            "rough": save_rgba_png("outpost_teal_rough", sz, t_rgh, "Non-Color"),
        },
        "frame": {
            "albedo": save_rgba_png("outpost_frame_albedo", sz, f_alb, "sRGB"),
            "normal": save_rgba_png("outpost_frame_normal", sz, heightmap_to_normal_rgba(f_hgt, sz, 2.8), "Non-Color"),
            "rough": save_rgba_png("outpost_frame_rough", sz, f_rgh, "Non-Color"),
        },
        "rock": {
            "albedo": save_rgba_png("rock_basalt_albedo", sz, r_alb, "sRGB"),
            "normal": save_rgba_png("rock_basalt_normal", sz, heightmap_to_normal_rgba(r_hgt, sz, 3.8), "Non-Color"),
            "rough": save_rgba_png("rock_basalt_rough", sz, r_rgh, "Non-Color"),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image], metallic: float = 0.2) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        return mat
    tex_coord = nt.nodes.new("ShaderNodeTexCoord")

    def add_tex(img: bpy.types.Image, y_pos: float) -> bpy.types.ShaderNodeTexImage:
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        node.interpolation = "Closest"
        node.location = (-450, y_pos)
        nt.links.new(tex_coord.outputs["UV"], node.inputs["Vector"])
        return node

    t_alb = add_tex(tex_set["albedo"], 280)
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])
    t_rgh = add_tex(tex_set["rough"], 0)
    nt.links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])
    t_nrm = add_tex(tex_set["normal"], -280)
    nrm_map = nt.nodes.new("ShaderNodeNormalMap")
    nrm_map.location = (-180, -280)
    nt.links.new(t_nrm.outputs["Color"], nrm_map.inputs["Color"])
    nt.links.new(nrm_map.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def make_emissive_material(name: str, color: tuple[float, float, float, float], strength: float) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = 0.25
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
        edges = [e for e in bm.edges if e.verts[0] in vset and e.verts[1] in vset]
        b_res = bmesh.ops.bevel(bm, geom=edges, offset=bevel_width, segments=1, affect="EDGES")
        for v in b_res["verts"]:
            vset.add(v)

    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_index
            n = f.normal
            for lp in f.loops:
                p = lp.vert.co
                if abs(n.z) >= abs(n.x) and abs(n.z) >= abs(n.y):
                    lp[uv_layer].uv = (p.x * 0.5, p.y * 0.5)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 0.5, p.z * 0.5)
                else:
                    lp[uv_layer].uv = (p.x * 0.5, p.z * 0.5)


def add_cylinder(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    r1: float,
    r2: float,
    depth: float,
    center: tuple[float, float, float],
    rot_euler: tuple[float, float, float],
    segments: int,
    mat_index: int,
) -> None:
    rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    xform = Matrix.Translation(center) @ rot
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=r1,
        radius2=r2,
        depth=depth,
        matrix=xform,
    )
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_index
            for lp in f.loops:
                p = lp.vert.co
                lp[uv_layer].uv = (p.x * 0.7, p.z * 0.7)


def add_collider_box(
    parent: bpy.types.Object,
    name: str,
    size: tuple[float, float, float],
    center: tuple[float, float, float],
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> None:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    xform = Matrix.Translation(center) @ rot @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    for v in bm.verts:
        v.co = xform @ v.co
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    col_obj = bpy.data.objects.new(f"{name}-convcolonly", mesh)
    col_obj.parent = parent
    bpy.context.scene.collection.objects.link(col_obj)


def build_research_outpost(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Enterable abandoned expedition research pod (~6.2m x 7.0m x 3.8m).

    Open doorway faces -Y in Blender (+Z in Godot), with low floor (Z = 0.20)
    so players walk right inside without needing to jump.
    Material indices: 0=wall, 1=teal, 2=frame, 3=red_emergency_glow, 4=broken_monitor_amber.
    """
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Ground-level Floor Slab (top at Z = 0.20) + gentle sloped metal threshold lip at doorway
    add_box(bm, uv_layer, (6.0, 6.8, 0.20), (0.0, 0.0, 0.10), mat_index=2, bevel_width=0.02)
    add_box(bm, uv_layer, (2.1, 0.56, 0.10), (0.0, -3.55, 0.08), mat_index=2, rot_euler=(math.radians(16), 0.0, 0.0))
    for sx in (-2.8, 2.8):
        for sy in (-3.2, 3.2):
            add_box(bm, uv_layer, (0.65, 0.65, 0.34), (sx, sy, 0.17), mat_index=2, bevel_width=0.02)

    # 2. Back Wall (+Y) & Left Wall (-X) with exterior teal trim bands & structural ribs
    add_box(bm, uv_layer, (6.0, 0.32, 3.20), (0.0, 3.24, 1.80), mat_index=0, bevel_width=0.03)
    add_box(bm, uv_layer, (6.15, 0.12, 0.55), (0.0, 3.42, 1.80), mat_index=1, bevel_width=0.02)

    add_box(bm, uv_layer, (0.32, 6.8, 3.20), (-2.84, 0.0, 1.80), mat_index=0, bevel_width=0.03)
    add_box(bm, uv_layer, (0.12, 6.2, 0.55), (-3.02, 0.0, 1.80), mat_index=1, bevel_width=0.02)

    # 3. Right Wall (+X) with Broken Observation Window Opening (Y = -0.6..+1.0, Z = 1.25..2.35)
    add_box(bm, uv_layer, (0.32, 2.8, 3.20), (2.84, -2.0, 1.80), mat_index=0, bevel_width=0.03)
    add_box(bm, uv_layer, (0.32, 2.4, 3.20), (2.84, 2.2, 1.80), mat_index=0, bevel_width=0.03)
    add_box(bm, uv_layer, (0.32, 1.7, 1.05), (2.84, 0.2, 0.72), mat_index=0, bevel_width=0.02)
    add_box(bm, uv_layer, (0.32, 1.7, 1.05), (2.84, 0.2, 2.88), mat_index=0, bevel_width=0.02)
    # Dark window frame
    add_box(bm, uv_layer, (0.38, 1.65, 0.08), (2.84, 0.2, 1.26), mat_index=2)
    add_box(bm, uv_layer, (0.38, 1.65, 0.08), (2.84, 0.2, 2.34), mat_index=2)

    # 4. Front Wall (-Y) with Jammed Half-Open Airlock Doorway (opening X = -1.0..+1.0, Z = 0.20..2.50)
    add_box(bm, uv_layer, (2.0, 0.34, 3.20), (-2.0, -3.23, 1.80), mat_index=0, bevel_width=0.03)
    add_box(bm, uv_layer, (2.0, 0.34, 3.20), (2.0, -3.23, 1.80), mat_index=0, bevel_width=0.03)
    add_box(bm, uv_layer, (2.1, 0.36, 0.90), (0.0, -3.23, 2.95), mat_index=1, bevel_width=0.03)
    # Jammed sliding door leaf stuck crookedly half-open on the left jamb
    add_box(bm, uv_layer, (0.75, 0.14, 2.25), (-0.82, -3.23, 1.32), mat_index=2, rot_euler=(0.0, math.radians(3.5), 0.0), bevel_width=0.015)
    # Emergency red beacon above doorway
    add_box(bm, uv_layer, (0.34, 0.16, 0.14), (0.0, -3.44, 2.68), mat_index=3)

    # 5. Roof Module + Tilted Rooftop Solar Array & Broken Comms Dish
    add_box(bm, uv_layer, (6.2, 7.0, 0.36), (0.0, 0.0, 3.56), mat_index=0, bevel_width=0.05)
    add_box(bm, uv_layer, (4.4, 5.2, 0.24), (0.0, 0.2, 3.84), mat_index=1, bevel_width=0.04)
    # Tilted solar wing on roof
    add_box(bm, uv_layer, (2.4, 1.5, 0.08), (-1.4, -0.4, 4.18), mat_index=2, rot_euler=(math.radians(22), math.radians(-10), 0.0))
    # Tilted communications mast & dish
    add_cylinder(bm, uv_layer, 0.08, 0.05, 1.75, (1.8, 1.6, 4.45), (0.0, math.radians(11), 0.0), 8, mat_index=2)
    add_cylinder(bm, uv_layer, 0.55, 0.12, 0.22, (1.98, 1.6, 5.22), (math.radians(-35), math.radians(15), 0.0), 10, mat_index=0)

    # 6. Interior Research Workbench (where Black Box sits: top at Z = 1.05!) + Sample Rack + Flickering Ceiling Lamp
    # Workbench base ends cleanly at Z = 0.97 so teal tabletop (0.97..1.05) has zero Z-fighting
    add_box(bm, uv_layer, (2.2, 0.92, 0.79), (-1.1, 2.48, 0.575), mat_index=2, bevel_width=0.02)
    add_box(bm, uv_layer, (2.28, 0.98, 0.08), (-1.1, 2.48, 1.01), mat_index=1, bevel_width=0.01)
    # Broken tilted data screen on right end of workbench
    add_box(bm, uv_layer, (0.62, 0.10, 0.42), (-0.42, 2.68, 1.28), mat_index=2, rot_euler=(math.radians(-12), math.radians(18), 0.0), bevel_width=0.01)
    add_box(bm, uv_layer, (0.50, 0.04, 0.30), (-0.41, 2.62, 1.29), mat_index=4, rot_euler=(math.radians(-12), math.radians(18), 0.0))

    # Tall storage/sample cabinet in back-right corner (X = +1.95, Y = 2.45)
    add_box(bm, uv_layer, (1.25, 0.82, 2.15), (1.95, 2.55, 1.275), mat_index=2, bevel_width=0.02)
    add_box(bm, uv_layer, (0.95, 0.06, 0.42), (1.95, 2.13, 1.85), mat_index=1)

    # Interior ceiling emergency strip light
    add_box(bm, uv_layer, (1.4, 0.22, 0.06), (0.0, 0.6, 3.35), mat_index=3)

    # 7. Exterior Auxiliary Generator Crate tucked beside left wall (-X = -3.45)
    add_box(bm, uv_layer, (0.95, 1.55, 1.15), (-3.48, 1.2, 0.575), mat_index=2, bevel_width=0.03)
    add_box(bm, uv_layer, (0.98, 0.45, 0.22), (-3.48, 1.2, 0.95), mat_index=1)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = False  # Keep planar architectural walls & desk surfaces crisp without diagonal normal glitches

    mesh = bpy.data.meshes.new("prop_research_outpost_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_research_outpost", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    # Multi-part `-convcolonly` colliders for walk-in exploration & cover
    add_collider_box(obj, "Col_LabFloor", (6.0, 6.8, 0.20), (0.0, 0.0, 0.10))
    add_collider_box(obj, "Col_LabEntryRamp", (2.1, 0.58, 0.10), (0.0, -3.55, 0.08), rot_euler=(math.radians(16), 0.0, 0.0))
    add_collider_box(obj, "Col_LabBackWall", (6.0, 0.38, 3.25), (0.0, 3.24, 1.80))
    add_collider_box(obj, "Col_LabLeftWall", (0.38, 6.8, 3.25), (-2.84, 0.0, 1.80))
    add_collider_box(obj, "Col_LabRightWall", (0.38, 6.8, 3.25), (2.84, 0.0, 1.80))
    add_collider_box(obj, "Col_LabFrontLeft", (2.55, 0.40, 3.25), (-1.72, -3.23, 1.80))
    add_collider_box(obj, "Col_LabFrontRight", (2.05, 0.40, 3.25), (2.00, -3.23, 1.80))
    add_collider_box(obj, "Col_LabFrontHeader", (2.2, 0.40, 0.95), (0.0, -3.23, 2.95))
    add_collider_box(obj, "Col_LabRoof", (6.2, 7.0, 0.40), (0.0, 0.0, 3.56))
    add_collider_box(obj, "Col_LabWorkbench", (2.30, 1.00, 0.90), (-1.10, 2.48, 0.65))
    add_collider_box(obj, "Col_LabCabinet", (1.30, 0.88, 2.20), (1.95, 2.55, 1.30))
    add_collider_box(obj, "Col_LabGenerator", (1.02, 1.60, 1.20), (-3.48, 1.20, 0.60))

    return obj


def build_rock_formation(
    name: str,
    seed: int,
    scale_xyz: tuple[float, float, float],
    subdivisions: int,
    rock_mat: bpy.types.Material,
    flat_shaded: bool = False,
) -> bpy.types.Object:
    """Builds craggy angular alien basalt cover boulder or valley cliff ridge with convex collider."""
    rng = random.Random(seed)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    res = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=1.0)
    verts = res["verts"]

    # Deterministic craggy facets + stratified ledges
    p_off_x = rng.uniform(0.0, 10.0)
    p_off_y = rng.uniform(0.0, 10.0)
    for v in verts:
        p = v.co.copy()
        n = tile_fbm(p.x * 0.35 + p_off_x, p.y * 0.35 + p_off_y, 6, 3, seed)
        # Flatten bottom firmly onto ground and step the sides like stratified basalt
        disp = 0.72 + n * 0.56
        vx = p.x * disp * scale_xyz[0]
        vy = p.y * disp * scale_xyz[1]
        vz = p.z * disp * scale_xyz[2]
        # Shift up so ~85% rises cleanly above ground Z=0, base slightly embedded (-0.15)
        vz = max(-0.15, vz + scale_xyz[2] * 0.52)
        v.co = Vector((vx, vy, vz))

    for f in bm.faces:
        f.material_index = 0
        f.smooth = not flat_shaded
        for lp in f.loops:
            c = lp.vert.co
            lp[uv_layer].uv = ((c.x + c.y) * 0.22, c.z * 0.28)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(rock_mat)

    # Low-poly convex hull collider duplicating simplified outer silhouette
    col_bm = bmesh.new()
    col_res = bmesh.ops.create_icosphere(col_bm, subdivisions=1, radius=1.0)
    for v in col_res["verts"]:
        p = v.co.copy()
        n = tile_fbm(p.x * 0.35 + p_off_x, p.y * 0.35 + p_off_y, 6, 3, seed)
        disp = 0.74 + n * 0.52
        vx = p.x * disp * scale_xyz[0]
        vy = p.y * disp * scale_xyz[1]
        vz = max(-0.15, p.z * disp * scale_xyz[2] + scale_xyz[2] * 0.52)
        v.co = Vector((vx, vy, vz))
    col_mesh = bpy.data.meshes.new(name + "_ColMesh")
    col_bm.to_mesh(col_mesh)
    col_bm.free()

    col_obj = bpy.data.objects.new(f"{name}-convcolonly", col_mesh)
    col_obj.parent = obj
    bpy.context.scene.collection.objects.link(col_obj)

    return obj


def export_glb(obj: bpy.types.Object, filepath: str) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    orig_loc = obj.location.copy()
    obj.location = (0.0, 0.0, 0.0)
    obj.select_set(True)
    for child in obj.children:
        child.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
    )
    obj.location = orig_loc


def main() -> None:
    os.makedirs(MODELS_DIR, exist_ok=True)
    clear_scene()
    tex = generate_textures()

    mat_wall = make_pbr_material("Mat_OutpostWall", tex["wall"], metallic=0.25)
    mat_teal = make_pbr_material("Mat_OutpostTeal", tex["teal"], metallic=0.18)
    mat_frame = make_pbr_material("Mat_OutpostFrame", tex["frame"], metallic=0.65)
    mat_red = make_emissive_material("Mat_OutpostRedEmergency", (1.0, 0.16, 0.10, 1.0), strength=2.4)
    mat_amber = make_emissive_material("Mat_OutpostMonitor", (1.0, 0.62, 0.16, 1.0), strength=1.5)
    mat_rock = make_pbr_material("Mat_AlienBasalt", tex["rock"], metallic=0.05)

    outpost = build_research_outpost([mat_wall, mat_teal, mat_frame, mat_red, mat_amber])
    rocks = [
        build_rock_formation("env_rock_01", 2001, (1.5, 1.3, 1.35), 2, mat_rock),
        build_rock_formation("env_rock_02", 2017, (2.1, 1.7, 1.65), 2, mat_rock),
        build_rock_formation("env_rock_03", 2039, (1.3, 2.2, 1.90), 2, mat_rock),
        build_rock_formation("env_cliff_ridge_01", 2111, (7.5, 3.8, 4.2), 2, mat_rock),
        build_rock_formation("env_cliff_ridge_02", 2143, (9.5, 4.5, 5.4), 2, mat_rock),
    ]

    all_assets = [outpost] + rocks
    offsets = [(0, 0, 0), (10, 0, 0), (16, 0, 0), (22, 0, 0), (34, 0, 0), (50, 0, 0)]
    for obj, loc in zip(all_assets, offsets):
        obj.location = loc
        glb_path = os.path.join(MODELS_DIR, f"{obj.name}.glb")
        export_glb(obj, glb_path)
        print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
