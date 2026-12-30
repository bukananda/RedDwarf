"""Retro-gritty SAR Dropship generator for Ekspedisi Katai Merah.

Builds an enterable low-to-mid poly rescue dropship with:
  - Open rear boarding ramp (-Y in Blender -> -Z in Godot, facing the valley)
  - Walk-in cargo / med-bay cabin with interior ribs, console, and warm ceiling strips
  - Twin angled VTOL thruster pods, landing skids, cockpit nose, and top comm mast
  - Multi-part `-convcolonly` colliders so players can walk up the ramp and inside cleanly

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_dropship.py
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "dropship_sar.blend")
MODELS_DIR = os.path.join(PROJECT_DIR, "assets", "models")
TEXTURES_DIR = os.path.join(PROJECT_DIR, "assets", "textures")
SHIP_SCALE_X = 1.35
SHIP_SCALE_Y = 2.05
SHIP_SCALE_Z = 1.35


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


def heightmap_to_normal_rgba(height: list[float], size: int, strength: float = 2.8) -> list[float]:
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


def generate_ship_textures() -> dict[str, dict[str, bpy.types.Image]]:
    sz = 128

    # 1. Weathered White-Slate Hull Panels with seams, rivets, and grime
    h_alb, h_rgh, h_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            soot = tile_fbm(u, v, 6, 3, 901)
            grain = tile_fbm(u, v, 18, 2, 919)
            seam = (abs((u * 2.0) % 1.0 - 0.5) > 0.475) or (abs((v * 2.0) % 1.0 - 0.5) > 0.475)
            h = 0.65 - (0.38 if seam else 0.0) + grain * 0.12
            h_hgt[y * sz + x] = clamp01(h)

            base = (0.48 + grain * 0.12) * (0.72 + soot * 0.36)
            if seam:
                base *= 0.42
            i = (y * sz + x) * 4
            h_alb[i] = clamp01(base * 0.98)
            h_alb[i + 1] = clamp01(base * 0.96)
            h_alb[i + 2] = clamp01(base * 0.92)
            h_alb[i + 3] = 1.0

            rv = clamp01(0.76 - grain * 0.25 + (1.0 - soot) * 0.18)
            h_rgh[i] = h_rgh[i + 1] = h_rgh[i + 2] = rv
            h_rgh[i + 3] = 1.0

    # 2. SAR Rescue-Orange Armor Stripe Plating
    o_alb, o_rgh, o_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            wear = tile_fbm(u, v, 8, 3, 937)
            scratch = 1.0 if tile_fbm(u * 2.0, v, 16, 2, 947) > 0.76 else 0.0
            seam = (u < 0.04 or u > 0.96 or v < 0.04 or v > 0.96)
            o_hgt[y * sz + x] = clamp01(0.65 - (0.35 if seam else 0.0) + scratch * 0.1)

            if scratch > 0.5:
                cr, cg, cb = 0.42, 0.43, 0.46
            else:
                cr, cg, cb = 0.84, 0.30, 0.07
            dirt = 0.70 + wear * 0.38
            if seam:
                dirt *= 0.45
            i = (y * sz + x) * 4
            o_alb[i] = clamp01(cr * dirt)
            o_alb[i + 1] = clamp01(cg * dirt)
            o_alb[i + 2] = clamp01(cb * dirt)
            o_alb[i + 3] = 1.0
            rv = clamp01(0.70 - scratch * 0.35)
            o_rgh[i] = o_rgh[i + 1] = o_rgh[i + 2] = rv
            o_rgh[i + 3] = 1.0

    # 3. Industrial Grated Cargo Deck & Ramp
    d_alb, d_rgh, d_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            tread = 1.0 if ((int(u * 16) + int(v * 16)) % 2 == 0 and (int(u * 32) % 2 == 0)) else 0.0
            grime = tile_fbm(u, v, 8, 3, 971)
            d_hgt[y * sz + x] = clamp01(0.4 + tread * 0.35 + grime * 0.15)
            base = (0.14 + tread * 0.07) * (0.75 + grime * 0.35)
            i = (y * sz + x) * 4
            d_alb[i] = base
            d_alb[i + 1] = base * 1.02
            d_alb[i + 2] = base * 1.08
            d_alb[i + 3] = 1.0
            rv = clamp01(0.65 - tread * 0.25)
            d_rgh[i] = d_rgh[i + 1] = d_rgh[i + 2] = rv
            d_rgh[i + 3] = 1.0

    return {
        "hull": {
            "albedo": save_rgba_png("ship_hull_albedo", sz, h_alb, "sRGB"),
            "normal": save_rgba_png("ship_hull_normal", sz, heightmap_to_normal_rgba(h_hgt, sz, 2.8), "Non-Color"),
            "rough": save_rgba_png("ship_hull_rough", sz, h_rgh, "Non-Color"),
        },
        "orange": {
            "albedo": save_rgba_png("ship_orange_albedo", sz, o_alb, "sRGB"),
            "normal": save_rgba_png("ship_orange_normal", sz, heightmap_to_normal_rgba(o_hgt, sz, 2.8), "Non-Color"),
            "rough": save_rgba_png("ship_orange_rough", sz, o_rgh, "Non-Color"),
        },
        "deck": {
            "albedo": save_rgba_png("ship_deck_albedo", sz, d_alb, "sRGB"),
            "normal": save_rgba_png("ship_deck_normal", sz, heightmap_to_normal_rgba(d_hgt, sz, 3.2), "Non-Color"),
            "rough": save_rgba_png("ship_deck_rough", sz, d_rgh, "Non-Color"),
        },
    }


def make_pbr_material(
    name: str,
    tex_set: dict[str, bpy.types.Image],
    metallic: float = 0.25,
) -> bpy.types.Material:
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
                    lp[uv_layer].uv = (p.x * 0.45, p.y * 0.45)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 0.45, p.z * 0.45)
                else:
                    lp[uv_layer].uv = (p.x * 0.45, p.z * 0.45)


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
                lp[uv_layer].uv = (p.x * 0.6, p.z * 0.6)


def add_collider_box(
    parent: bpy.types.Object,
    name: str,
    size: tuple[float, float, float],
    center: tuple[float, float, float],
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    hull_scale: tuple[float, float, float] = (1.0, 1.0, 1.0),
) -> None:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    xform = Matrix.Translation(center) @ rot @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    for v in bm.verts:
        v.co = xform @ v.co
    bmesh.ops.scale(bm, vec=hull_scale, verts=bm.verts)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    col_obj = bpy.data.objects.new(f"{name}-convcolonly", mesh)
    col_obj.parent = parent
    bpy.context.scene.collection.objects.link(col_obj)


def build_dropship_sar(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Builds the SAR Dropship centered around X=0, rear door facing -Y (Godot -Z).

    Material indices:
      0 = hull (weathered white-slate)
      1 = orange (SAR rescue orange armor)
      2 = deck (dark industrial metal floor/skids)
      3 = warm cabin light strip
      4 = cockpit / telemetry cyan glass
      5 = amber beacon / thruster glow
    """
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Cabin floor spans Y = -3.2 (rear doorway) to +3.2 (front bulkhead), deck top at Z = 0.55
    # 1. Cabin Deck & Underbelly Armor
    add_box(bm, uv_layer, (4.4, 6.6, 0.35), (0.0, 0.0, 0.375), mat_index=2, bevel_width=0.03)
    add_box(bm, uv_layer, (4.6, 6.4, 0.22), (0.0, 0.0, 0.19), mat_index=0, bevel_width=0.03)

    # 2. Compact Rear Doorway Threshold Sill (cleanly behind CabinDeck Y=-3.30, stepped slightly lower to avoid Z-fighting)
    add_box(bm, uv_layer, (2.35, 0.36, 0.24), (0.0, -3.48, 0.415), mat_index=2, bevel_width=0.02)

    # 3. Left & Right Cabin Walls + Exterior Armor Ribs + SAR Orange Stripes
    for sx in (-2.05, 2.05):
        add_box(bm, uv_layer, (0.36, 6.5, 2.75), (sx, 0.0, 1.90), mat_index=0, bevel_width=0.03)
        # Exterior orange SAR stripe panels
        add_box(bm, uv_layer, (0.14, 5.4, 0.65), (sx * 1.10, 0.1, 1.85), mat_index=1, bevel_width=0.02)
        # Interior structural ribs
        for ry in (-2.4, -0.8, 0.8, 2.4):
            add_box(bm, uv_layer, (0.16, 0.22, 2.55), (sx * 0.88, ry, 1.85), mat_index=2)

    # 4. Cabin Roof + Upper Spine + Overhead Interior Warm Light Strips
    add_box(bm, uv_layer, (4.3, 6.6, 0.38), (0.0, 0.0, 3.38), mat_index=0, bevel_width=0.06)
    add_box(bm, uv_layer, (2.8, 5.4, 0.32), (0.0, 0.3, 3.68), mat_index=1, bevel_width=0.05)
    for ly in (-1.6, 0.4, 2.2):
        add_box(bm, uv_layer, (1.4, 0.28, 0.06), (0.0, ly, 3.17), mat_index=3)

    # 5. Rear Armored Bulkhead Wings, Tighter Blast Doorway, & Doorway Hazard Light
    # Trimmed so wings, jambs, header, and sliding doors never share coplanar overlapping faces.
    for sx in (-1.48, 1.48):
        add_box(bm, uv_layer, (0.76, 0.40, 2.64), (sx, -3.15, 1.87), mat_index=0, bevel_width=0.02)
    for sx in (-1.08, 1.08):
        add_box(bm, uv_layer, (0.20, 0.46, 1.94), (sx, -3.15, 1.52), mat_index=2, bevel_width=0.02)
    add_box(bm, uv_layer, (3.74, 0.46, 0.72), (0.0, -3.15, 2.86), mat_index=1, bevel_width=0.03)
    add_box(bm, uv_layer, (0.55, 0.14, 0.14), (0.0, -3.38, 2.95), mat_index=5)

    # 6. Front Bulkhead + Lowered Center SAR Terminal + Left Supply Rack + Right O2/Med Station
    add_box(bm, uv_layer, (3.9, 0.38, 2.75), (0.0, 3.12, 1.90), mat_index=2)

    # Lowered center terminal desk (waist height ~0.85m above floor) + angled keyboard + monitor
    add_box(bm, uv_layer, (1.38, 0.62, 0.63), (0.0, 2.64, 0.865), mat_index=2, bevel_width=0.02)
    add_box(bm, uv_layer, (1.05, 0.24, 0.05), (0.0, 2.48, 1.20), mat_index=0, rot_euler=(math.radians(-10), 0.0, 0.0), bevel_width=0.008)
    add_box(bm, uv_layer, (1.24, 0.12, 0.48), (0.0, 2.72, 1.48), mat_index=2, rot_euler=(math.radians(-14), 0.0, 0.0), bevel_width=0.015)
    add_box(bm, uv_layer, (1.10, 0.04, 0.36), (0.0, 2.66, 1.49), mat_index=4, rot_euler=(math.radians(-14), 0.0, 0.0))

    # Left side: SAR Supply / Gear Storage Rack (X = -1.28)
    add_box(bm, uv_layer, (0.86, 0.58, 0.58), (-1.28, 2.64, 0.84), mat_index=2, bevel_width=0.02)
    add_box(bm, uv_layer, (0.86, 0.54, 0.06), (-1.28, 2.64, 1.38), mat_index=1, bevel_width=0.01)
    add_box(bm, uv_layer, (0.86, 0.56, 0.08), (-1.28, 2.64, 1.72), mat_index=1, bevel_width=0.015)
    for rx in (-1.67, -0.89):
        add_box(bm, uv_layer, (0.06, 0.52, 0.62), (rx, 2.64, 1.42), mat_index=2)
    add_box(bm, uv_layer, (0.34, 0.32, 0.20), (-1.38, 2.62, 1.23), mat_index=1, bevel_width=0.015)

    # Right side: Life-Support / Oxygen Recharge Station (X = +1.28)
    add_box(bm, uv_layer, (0.86, 0.58, 0.58), (1.28, 2.64, 0.84), mat_index=2, bevel_width=0.02)
    add_box(bm, uv_layer, (0.82, 0.24, 0.62), (1.28, 2.78, 1.44), mat_index=0, bevel_width=0.02)
    add_box(bm, uv_layer, (0.86, 0.56, 0.08), (1.28, 2.64, 1.72), mat_index=1, bevel_width=0.015)
    for tx in (1.08, 1.30):
        add_cylinder(bm, uv_layer, 0.08, 0.08, 0.50, (tx, 2.58, 1.38), (0.0, 0.0, 0.0), 10, mat_index=1)
    add_box(bm, uv_layer, (0.18, 0.04, 0.26), (1.52, 2.64, 1.42), mat_index=4)

    # Left & Right fold-down med-benches inside cabin
    for sx in (-1.45, 1.45):
        add_box(bm, uv_layer, (0.72, 3.2, 0.16), (sx, 0.2, 1.02), mat_index=1, bevel_width=0.02)

    # 7. Tapered Cockpit Nose (+Y forward) + Glowing Visor Canopy
    add_box(bm, uv_layer, (3.6, 2.6, 2.2), (0.0, 4.4, 1.65), mat_index=0, bevel_width=0.14)
    add_box(bm, uv_layer, (2.6, 1.7, 1.35), (0.0, 5.7, 1.42), mat_index=1, bevel_width=0.12)
    # Angled cockpit windshield
    add_box(bm, uv_layer, (2.4, 1.15, 0.68), (0.0, 4.75, 2.48), mat_index=4, rot_euler=(math.radians(28), 0.0, 0.0))
    add_box(bm, uv_layer, (2.55, 0.16, 0.78), (0.0, 4.22, 2.52), mat_index=2)

    # 8. Twin VTOL Wing Stubs & Thruster Pods (Left & Right)
    for sx in (-1.0, 1.0):
        # Wing pylon connecting hull to pod
        add_box(bm, uv_layer, (1.4, 2.2, 0.42), (sx * 2.75, 0.3, 2.25), mat_index=2, rot_euler=(0.0, sx * math.radians(-10), 0.0), bevel_width=0.03)
        # Main thruster nacelle
        add_box(bm, uv_layer, (1.45, 4.0, 1.35), (sx * 3.55, 0.3, 2.05), mat_index=0, bevel_width=0.10)
        add_box(bm, uv_layer, (1.52, 2.2, 0.45), (sx * 3.55, 0.4, 2.05), mat_index=1, bevel_width=0.02)
        # Front intake & downward VTOL thruster bells + glow cores
        add_cylinder(bm, uv_layer, 0.56, 0.42, 0.65, (sx * 3.55, 0.3, 1.18), (0.0, 0.0, 0.0), 12, mat_index=2)
        add_cylinder(bm, uv_layer, 0.38, 0.38, 0.12, (sx * 3.55, 0.3, 0.90), (0.0, 0.0, 0.0), 10, mat_index=5)
        add_cylinder(bm, uv_layer, 0.48, 0.36, 0.55, (sx * 3.55, -1.85, 2.05), (math.pi * 0.5, 0.0, 0.0), 12, mat_index=2)
        add_cylinder(bm, uv_layer, 0.32, 0.32, 0.10, (sx * 3.55, -2.10, 2.05), (math.pi * 0.5, 0.0, 0.0), 10, mat_index=5)

    # 9. Four Heavy Landing Struts & Skids resting solidly at Z = 0
    for sx in (-2.25, 2.25):
        for sy in (-2.2, 2.8):
            add_cylinder(bm, uv_layer, 0.14, 0.11, 0.85, (sx, sy, 0.42), (0.0, sx * math.radians(-8), 0.0), 8, mat_index=2)
        # Long landing skid bar on ground
        add_box(bm, uv_layer, (0.36, 6.2, 0.16), (sx * 1.05, 0.3, 0.08), mat_index=2, bevel_width=0.02)

    # 10. Top Communications Mast & Rescue Beacon Dome
    add_box(bm, uv_layer, (0.55, 0.75, 0.45), (0.0, 1.4, 3.95), mat_index=2, bevel_width=0.02)
    add_cylinder(bm, uv_layer, 0.06, 0.03, 1.35, (0.45, 1.6, 4.65), (0.0, 0.0, 0.0), 8, mat_index=2)
    add_cylinder(bm, uv_layer, 0.18, 0.15, 0.28, (0.0, -1.5, 3.95), (0.0, 0.0, 0.0), 10, mat_index=5)

    hull_scale = (SHIP_SCALE_X, SHIP_SCALE_Y, SHIP_SCALE_Z)
    bmesh.ops.scale(bm, vec=hull_scale, verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_dropship_sar_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_dropship_sar", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    # Multi-part `-convcolonly` colliders matching the elongated hull proportions
    add_collider_box(obj, "Col_CabinFloor", (4.4, 6.6, 0.55), (0.0, 0.0, 0.275), hull_scale=hull_scale)
    add_collider_box(obj, "Col_DoorSill", (2.4, 0.36, 0.30), (0.0, -3.48, 0.385), hull_scale=hull_scale)
    add_collider_box(obj, "Col_WallLeft", (0.42, 6.5, 2.9), (-2.08, 0.0, 1.95), hull_scale=hull_scale)
    add_collider_box(obj, "Col_WallRight", (0.42, 6.5, 2.9), (2.08, 0.0, 1.95), hull_scale=hull_scale)
    add_collider_box(obj, "Col_RearWingLeft", (0.98, 0.52, 2.8), (-1.48, -3.15, 1.90), hull_scale=hull_scale)
    add_collider_box(obj, "Col_RearWingRight", (0.98, 0.52, 2.8), (1.48, -3.15, 1.90), hull_scale=hull_scale)
    add_collider_box(obj, "Col_RearHeader", (4.2, 0.52, 0.80), (0.0, -3.15, 2.90), hull_scale=hull_scale)
    add_collider_box(obj, "Col_Roof", (4.4, 6.7, 0.55), (0.0, 0.0, 3.45), hull_scale=hull_scale)
    add_collider_box(obj, "Col_FrontNose", (3.8, 3.8, 2.9), (0.0, 4.7, 1.45), hull_scale=hull_scale)
    add_collider_box(obj, "Col_PodLeft", (1.6, 4.2, 1.8), (-3.55, 0.3, 1.85), hull_scale=hull_scale)
    add_collider_box(obj, "Col_PodRight", (1.6, 4.2, 1.8), (3.55, 0.3, 1.85), hull_scale=hull_scale)
    add_collider_box(obj, "Col_BenchLeft", (0.74, 3.24, 0.55), (-1.45, 0.2, 0.825), hull_scale=hull_scale)
    add_collider_box(obj, "Col_BenchRight", (0.74, 3.24, 0.55), (1.45, 0.2, 0.825), hull_scale=hull_scale)
    add_collider_box(obj, "Col_TerminalConsole", (1.44, 0.74, 1.25), (0.0, 2.62, 1.18), hull_scale=hull_scale)
    add_collider_box(obj, "Col_FrontLeftRack", (0.90, 0.68, 1.25), (-1.28, 2.64, 1.18), hull_scale=hull_scale)
    add_collider_box(obj, "Col_FrontRightStation", (0.90, 0.68, 1.25), (1.28, 2.64, 1.18), hull_scale=hull_scale)

    return obj


def build_door_panel(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Builds one sliding hydraulic blast-door panel (1.42m wide x 2.66m tall x 0.22m thick)."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Main armored plate (bottom rests at Z = 0)
    add_box(bm, uv_layer, (1.40, 0.18, 2.64), (0.0, 0.0, 1.32), mat_index=2, bevel_width=0.02)
    # SAR orange upper/lower reinforcement ribs
    add_box(bm, uv_layer, (1.32, 0.22, 0.55), (0.0, 0.0, 0.45), mat_index=1, bevel_width=0.015)
    add_box(bm, uv_layer, (1.32, 0.22, 0.42), (0.0, 0.0, 2.25), mat_index=1, bevel_width=0.015)
    # Recessed armored viewport window strip at eye level (Z = 1.65)
    add_box(bm, uv_layer, (0.85, 0.21, 0.24), (0.0, 0.0, 1.65), mat_index=4)
    # Heavy vertical locking seam rib
    add_box(bm, uv_layer, (0.14, 0.24, 2.60), (0.0, 0.0, 1.32), mat_index=0, bevel_width=0.01)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_dropship_door_panel_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_dropship_door_panel", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    add_collider_box(obj, "Col_DoorPanel", (1.42, 0.24, 2.66), (0.0, 0.0, 1.33))
    return obj


def build_door_switch(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Builds a wall-mounted pneumatic door control switch box."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Backing housing mounted flush at Y = 0 (faces +Y in Blender -> -Z inside cabin)
    add_box(bm, uv_layer, (0.30, 0.10, 0.44), (0.0, 0.05, 0.0), mat_index=2, bevel_width=0.012)
    # Orange safety bezel
    add_box(bm, uv_layer, (0.24, 0.04, 0.34), (0.0, 0.11, 0.0), mat_index=1, bevel_width=0.008)
    # Chunky push-button pad
    add_box(bm, uv_layer, (0.14, 0.06, 0.14), (0.0, 0.14, -0.04), mat_index=0, bevel_width=0.008)
    # Top glowing status indicator strip
    add_box(bm, uv_layer, (0.16, 0.05, 0.06), (0.0, 0.13, 0.10), mat_index=5)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_door_switch_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_door_switch", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    # Slightly generous collider box for comfortable E-key raycast targeting
    add_collider_box(obj, "Col_DoorSwitch", (0.40, 0.24, 0.56), (0.0, 0.10, 0.0))
    return obj


def export_glb(obj: bpy.types.Object, filepath: str) -> None:
    bpy.ops.object.select_all(action="DESELECT")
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


def main() -> None:
    os.makedirs(MODELS_DIR, exist_ok=True)
    clear_scene()
    tex = generate_ship_textures()

    mats = [
        make_pbr_material("Mat_ShipHull", tex["hull"], metallic=0.35),
        make_pbr_material("Mat_ShipOrange", tex["orange"], metallic=0.20),
        make_pbr_material("Mat_ShipDeck", tex["deck"], metallic=0.65),
        make_emissive_material("Mat_ShipCabinLight", (1.0, 0.90, 0.72, 1.0), strength=2.2),
        make_emissive_material("Mat_ShipCockpit", (0.20, 0.85, 0.92, 1.0), strength=1.4),
        make_emissive_material("Mat_ShipAmberGlow", (1.0, 0.52, 0.12, 1.0), strength=2.6),
    ]

    ship = build_dropship_sar(mats)
    door_panel = build_door_panel(mats)
    door_switch = build_door_switch(mats)

    for idx, (obj, fname) in enumerate([
        (ship, "prop_dropship_sar.glb"),
        (door_panel, "prop_dropship_door_panel.glb"),
        (door_switch, "prop_door_switch.glb"),
    ]):
        orig_loc = obj.location.copy()
        obj.location = (0.0, 0.0, 0.0)
        glb_path = os.path.join(MODELS_DIR, fname)
        export_glb(obj, glb_path)
        print(f"Exported: {glb_path}")
        obj.location = (idx * 16.0, 0.0, 0.0)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
