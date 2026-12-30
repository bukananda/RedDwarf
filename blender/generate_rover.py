"""Retro-sci-fi SAR Deployable Rover Briefcase & Expedition Rover generator.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_rover.py

Generates:
    - 128x128 Closest-ready rugged alloy, orange vinyl, & rubber tread textures in assets/textures/
    - Editable Blender scene: blender/rover.blend
    - Game-ready GLBs:
        * assets/models/prop_rover_case.glb   (deployable suitcase)
        * assets/models/prop_rover.glb        (expedition rover chassis + rear cargo bay)
        * assets/models/prop_rover_wheel.glb  (all-terrain treaded wheel, spinable around X)

Axis mapping (glTF +Y up):
    - +Y in Blender -> -Z in Godot (Rover forward, headlights)
    - -Y in Blender -> +Z in Godot (Rover rear heavy cargo bay)
    - +Z in Blender -> +Y in Godot (Up from ground Z=0)
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "rover.blend")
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
        total += tile_value_noise(u, v, p, seed + o * 73) * amp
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
    return img


def heightmap_to_normal_rgba(height: list[float], size: int, strength: float = 2.4) -> list[float]:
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
            inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            idx = (y * size + x) * 4
            out[idx] = nx * inv * 0.5 + 0.5
            out[idx + 1] = ny * inv * 0.5 + 0.5
            out[idx + 2] = nz * inv * 0.5 + 0.5
            out[idx + 3] = 1.0
    return out


def generate_textures() -> dict[str, dict[str, bpy.types.Image]]:
    sz = 128
    # 1. Brushed slate-titanium hull alloy
    h_alb, h_rgh, h_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # 2. Rescue safety orange frame & trim
    o_alb, o_rgh, o_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # 3. Rugged dark carbon-rubber treads & pads
    r_alb, r_rgh, r_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4
            brush = tile_fbm(u, v * 0.35, 10, 3, 7103)
            grit = tile_fbm(u, v, 8, 3, 7211)
            chip = 1.0 if tile_fbm(u, v, 6, 2, 7331) > 0.77 else 0.0
            h_hgt[y * sz + x] = clamp01(0.50 + brush * 0.22 + grit * 0.16 - chip * 0.22)
            t_h = 0.86 + brush * 0.18 + grit * 0.10
            h_alb[idx] = clamp01(lerp(0.24 * t_h, 0.42, chip))
            h_alb[idx + 1] = clamp01(lerp(0.27 * t_h, 0.44, chip))
            h_alb[idx + 2] = clamp01(lerp(0.30 * t_h, 0.48, chip))
            h_alb[idx + 3] = 1.0
            h_rgh[idx] = h_rgh[idx + 1] = h_rgh[idx + 2] = clamp01(0.46 + chip * 0.24)
            h_rgh[idx + 3] = 1.0

            o_hgt[y * sz + x] = clamp01(0.54 + grit * 0.20 - chip * 0.26)
            t_o = 0.86 + grit * 0.18
            o_alb[idx] = clamp01(lerp(0.90 * t_o, 0.30, chip))
            o_alb[idx + 1] = clamp01(lerp(0.35 * t_o, 0.28, chip))
            o_alb[idx + 2] = clamp01(lerp(0.08 * t_o, 0.26, chip))
            o_alb[idx + 3] = 1.0
            o_rgh[idx] = o_rgh[idx + 1] = o_rgh[idx + 2] = clamp01(0.48 + chip * 0.28)
            o_rgh[idx + 3] = 1.0

            chevron = 1.0 if ((int(u * 12.0 + abs(v - 0.5) * 6.0)) % 2 == 0) else 0.35
            r_hgt[y * sz + x] = clamp01(0.38 + chevron * 0.34 + grit * 0.18)
            t_r = 0.78 + chevron * 0.16 + grit * 0.16
            r_alb[idx] = clamp01(0.11 * t_r)
            r_alb[idx + 1] = clamp01(0.11 * t_r)
            r_alb[idx + 2] = clamp01(0.12 * t_r)
            r_alb[idx + 3] = 1.0
            r_rgh[idx] = r_rgh[idx + 1] = r_rgh[idx + 2] = clamp01(0.88 - chevron * 0.08)
            r_rgh[idx + 3] = 1.0

    return {
        "hull": {
            "albedo": save_rgba_png("rover_hull_albedo", sz, h_alb, "sRGB"),
            "normal": save_rgba_png("rover_hull_normal", sz, heightmap_to_normal_rgba(h_hgt, sz, 2.4), "Non-Color"),
            "rough": save_rgba_png("rover_hull_rough", sz, h_rgh, "Non-Color"),
        },
        "orange": {
            "albedo": save_rgba_png("rover_orange_albedo", sz, o_alb, "sRGB"),
            "normal": save_rgba_png("rover_orange_normal", sz, heightmap_to_normal_rgba(o_hgt, sz, 2.4), "Non-Color"),
            "rough": save_rgba_png("rover_orange_rough", sz, o_rgh, "Non-Color"),
        },
        "rubber": {
            "albedo": save_rgba_png("rover_rubber_albedo", sz, r_alb, "sRGB"),
            "normal": save_rgba_png("rover_rubber_normal", sz, heightmap_to_normal_rgba(r_hgt, sz, 2.8), "Non-Color"),
            "rough": save_rgba_png("rover_rubber_rough", sz, r_rgh, "Non-Color"),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image], metallic: float = 0.25) -> bpy.types.Material:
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
        bsdf.inputs["Roughness"].default_value = 0.18
        bsdf.inputs["Emission Color"].default_value = color
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def apply_box_uv(bm: bmesh.types.BMesh, uv_layer, faces: list[bmesh.types.BMFace], scale: float = 1.6) -> None:
    for f in faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv_layer].uv = (co.x * scale + 0.5, co.y * scale + 0.5)
            elif ax >= ay:
                loop[uv_layer].uv = (co.y * scale + 0.5, co.z * scale + 0.5)
            else:
                loop[uv_layer].uv = (co.x * scale + 0.5, co.z * scale + 0.5)


def add_box(
    bm: bmesh.types.BMesh,
    uv_layer,
    size: tuple[float, float, float],
    center: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_index: int = 0,
    bevel_width: float = 0.0,
) -> None:
    mat = Matrix.Translation(center) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    for v in verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
        v.co = mat @ v.co
    faces = [f for v in verts for f in v.link_faces]
    if bevel_width > 0.0:
        edges = list({e for v in verts for e in v.link_edges})
        b_res = bmesh.ops.bevel(bm, geom=edges, offset=bevel_width, segments=1, affect="EDGES")
        faces = [f for f in (set(faces) | set(b_res.get("faces", []))) if f.is_valid]
    else:
        faces = [f for f in set(faces) if f.is_valid]
    for f in faces:
        f.material_index = mat_index
    apply_box_uv(bm, uv_layer, faces)


def add_cylinder(
    bm: bmesh.types.BMesh,
    uv_layer,
    radius: float,
    depth: float,
    segments: int = 16,
    center: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_index: int = 0,
) -> None:
    mat = Matrix.Translation(center) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=depth,
        matrix=mat,
    )
    verts = res["verts"]
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_index
    apply_box_uv(bm, uv_layer, faces)


def build_rover_case(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Compact tactical deployable Rover Pelican Briefcase (0.44m x 0.16m x 0.30m)."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Main titanium ribbed pelican shell (0: hull, 1: orange, 2: rubber, 3: cyan/amber LED)
    add_box(bm, uv_layer, (0.42, 0.15, 0.28), (0.0, 0.0, 0.0), mat_index=0, bevel_width=0.014)
    # Protective corner bumpers
    for sx in (-0.19, 0.19):
        for sz in (-0.125, 0.125):
            add_box(bm, uv_layer, (0.065, 0.165, 0.065), (sx, 0.0, sz), mat_index=1, bevel_width=0.008)
    # Vertical structural reinforcement ribs on front & back faces
    for rx in (-0.11, 0.0, 0.11):
        for sy in (-0.078, 0.078):
            add_box(bm, uv_layer, (0.032, 0.016, 0.21), (rx, sy, -0.01), mat_index=0, bevel_width=0.003)
    # Dual front clamping latches
    for lx in (-0.12, 0.12):
        add_box(bm, uv_layer, (0.044, 0.032, 0.056), (lx, 0.075, 0.06), mat_index=1, bevel_width=0.004)
    # Folded ergonomic top carry handle
    for hx in (-0.065, 0.065):
        add_box(bm, uv_layer, (0.024, 0.036, 0.052), (hx, 0.0, 0.162), mat_index=2)
    add_box(bm, uv_layer, (0.16, 0.042, 0.026), (0.0, 0.0, 0.188), mat_index=2, bevel_width=0.005)
    # Central arming beacon core & hazard chevron badge
    add_box(bm, uv_layer, (0.11, 0.020, 0.052), (0.0, 0.080, 0.015), mat_index=2)
    add_box(bm, uv_layer, (0.082, 0.016, 0.026), (0.0, 0.087, 0.015), mat_index=3)
    add_box(bm, uv_layer, (0.082, 0.016, 0.026), (0.0, -0.084, 0.015), mat_index=3)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_rover_case_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_rover_case", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    return obj


def build_rover_wheel(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """All-terrain rover wheel centered at origin, rotating around X axis (radius = 0.36m)."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Main rubber tire (axis along X -> rotate cylinder Y by 90 deg)
    add_cylinder(bm, uv_layer, 0.35, 0.24, segments=18, center=(0.0, 0.0, 0.0), rot=(0.0, math.pi * 0.5, 0.0), mat_index=2)
    # Side rim discs
    add_cylinder(bm, uv_layer, 0.21, 0.26, segments=14, center=(0.0, 0.0, 0.0), rot=(0.0, math.pi * 0.5, 0.0), mat_index=0)
    # Outer rescue-orange planetary hubcap + bolt cap
    add_cylinder(bm, uv_layer, 0.12, 0.285, segments=12, center=(0.0, 0.0, 0.0), rot=(0.0, math.pi * 0.5, 0.0), mat_index=1)
    # 12 chunky perimeter tread lugs so wheel spin is unmistakably readable
    for i in range(12):
        ang = (i / 12.0) * math.tau
        ly = math.cos(ang) * 0.345
        lz = math.sin(ang) * 0.345
        add_box(bm, uv_layer, (0.22, 0.055, 0.042), (0.0, ly, lz), rot=(-ang, 0.0, 0.0), mat_index=2, bevel_width=0.004)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_rover_wheel_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_rover_wheel", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    return obj


def build_rover_chassis(mats: list[bpy.types.Material], damage_stage: int = 0, object_name: str = "prop_rover") -> bpy.types.Object:
    """Drivable SAR Expedition Rover chassis (forward = +Y in Blender -> -Z in Godot) with rear heavy cargo rack."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Lower armored battery tub & skid plate (wheels touch Z=0, radius=0.36 -> hub Z=0.36)
    add_box(bm, uv_layer, (1.06, 2.08, 0.24), (0.0, 0.0, 0.48), mat_index=0, bevel_width=0.024)
    add_box(bm, uv_layer, (0.88, 2.24, 0.14), (0.0, 0.05, 0.42), mat_index=2, bevel_width=0.015)

    # 2. Four rugged suspension wishbone arms & spring struts out to wheel hubs (+-0.82, +-0.86, 0.36)
    for sy in (-0.86, 0.86):
        add_box(bm, uv_layer, (1.58, 0.12, 0.09), (0.0, sy, 0.38), mat_index=0, bevel_width=0.008)
        for sx in (-0.64, 0.64):
            ang_x = 0.38 if sx < 0 else -0.38
            add_cylinder(bm, uv_layer, 0.038, 0.36, segments=10, center=(sx, sy, 0.50), rot=(0.0, ang_x, 0.0), mat_index=1)

    # 3. Forward nose hood, orange bullbar & twin LED headlights (facing +Y forward).
    # The damage stages retain the same origin, seat, battery mount and wheel centers.
    if damage_stage == 0:
        add_box(bm, uv_layer, (1.02, 0.58, 0.22), (0.0, 0.86, 0.66), rot=(-0.18, 0.0, 0.0), mat_index=0, bevel_width=0.02)
        add_box(bm, uv_layer, (1.14, 0.08, 0.12), (0.0, 1.20, 0.52), mat_index=1, bevel_width=0.01)
    elif damage_stage == 1:
        # Mild impact: asymmetric stamped panels and a twisted, scraped bullbar.
        add_box(bm, uv_layer, (0.51, 0.58, 0.21), (-0.252, 0.86, 0.64), rot=(-0.18, 0.12, -0.09), mat_index=0, bevel_width=0.016)
        add_box(bm, uv_layer, (0.51, 0.57, 0.22), (0.252, 0.85, 0.66), rot=(-0.18, 0.0, 0.045), mat_index=0, bevel_width=0.016)
        add_box(bm, uv_layer, (1.12, 0.08, 0.12), (0.015, 1.17, 0.50), rot=(0.08, 0.14, -0.08), mat_index=1, bevel_width=0.009)
        for sx in (-0.46, -0.32, -0.17):
            add_box(bm, uv_layer, (0.13, 0.007, 0.014), (sx, 1.221 - 0.07 * sx, 0.49 + 0.14 * sx), rot=(0.08, 0.14, -0.08), mat_index=5)
    else:
        # Major damage: exposed motor/vents and visibly crumpled side panels.
        burnt = damage_stage == 3
        add_box(bm, uv_layer, (0.48, 0.42, 0.23), (0.0, 0.84, 0.65), mat_index=6 if burnt else 4, bevel_width=0.009)
        for sx in (-0.15, -0.075, 0.0, 0.075, 0.15):
            add_box(bm, uv_layer, (0.035, 0.30, 0.04), (sx, 0.84, 0.78), mat_index=5 if not burnt else 4, bevel_width=0.003)
        add_box(bm, uv_layer, (0.33, 0.48, 0.08), (-0.36, 0.85, 0.76 if not burnt else 0.72), rot=(-0.31, -0.32, -0.23), mat_index=0, bevel_width=0.009)
        add_box(bm, uv_layer, (0.33, 0.44, 0.085), (0.36, 0.81, 0.62), rot=(0.25, 0.36, 0.21), mat_index=0, bevel_width=0.009)
        add_box(bm, uv_layer, (0.53, 0.085, 0.12), (-0.30, 1.10, 0.45), rot=(0.17, 0.30, -0.16), mat_index=1, bevel_width=0.009)
        add_box(bm, uv_layer, (0.52, 0.085, 0.12), (0.29, 1.14, 0.49), rot=(-0.18, -0.24, 0.16), mat_index=1, bevel_width=0.009)
        # Torn metal edges and soot marks, following the panel geometry.
        for sx in (-0.48, 0.48):
            add_box(bm, uv_layer, (0.09, 0.25, 0.04), (sx, 0.72, 0.72), rot=(0.12, sx * 0.7, -0.08), mat_index=6, bevel_width=0.004)
            add_box(bm, uv_layer, (0.012, 0.17, 0.055), (0.535 if sx > 0 else -0.535, 0.05, 0.48), rot=(0.13, 0.0, 0.0), mat_index=5 if not burnt else 6)
    for sx in (-0.34, 0.34):
        z = 0.66 if damage_stage < 2 else (0.60 if sx < 0 else 0.64)
        add_box(bm, uv_layer, (0.18, 0.05, 0.10), (sx, 1.16, z), mat_index=2)
        add_box(bm, uv_layer, (0.15, 0.02, 0.08), (sx, 1.185, z), mat_index=7 if damage_stage == 3 else 3)

    # 4. Cockpit seat + padded cushion + angled steering console (driver sits facing +Y)
    add_box(bm, uv_layer, (0.58, 0.52, 0.10), (0.0, 0.08, 0.64), mat_index=2, bevel_width=0.015)
    add_box(bm, uv_layer, (0.54, 0.10, 0.58), (0.0, -0.18, 0.94), rot=(-0.16, 0.0, 0.0), mat_index=2, bevel_width=0.015)
    add_box(bm, uv_layer, (0.58, 0.12, 0.62), (0.0, -0.22, 0.95), rot=(-0.16, 0.0, 0.0), mat_index=1, bevel_width=0.012)
    # Steering column + yoke + cyan dash telemetry readout
    add_cylinder(bm, uv_layer, 0.032, 0.42, segments=10, center=(0.0, 0.56, 0.78), rot=(0.45, 0.0, 0.0), mat_index=0)
    add_box(bm, uv_layer, (0.34, 0.05, 0.10), (0.0, 0.48, 0.95), rot=(0.45, 0.0, 0.0), mat_index=2, bevel_width=0.008)
    add_box(bm, uv_layer, (0.28, 0.04, 0.11), (0.0, 0.66, 0.85), rot=(-0.55, 0.0, 0.0), mat_index=3)

    # 5. Open rescue-orange roll cage: roof members sit above the seated eye line.
    # The old 1.44 m front crossmember sat directly across the driver's 1.46 m view.
    roof_z = 1.84
    foot_z = 0.62
    front_bottom_y = 0.745
    front_top_y = 0.50
    pillar_h = roof_z - foot_z
    pillar_run = front_bottom_y - front_top_y
    for sx in (-0.48, 0.48):
        add_box(bm, uv_layer, (0.055, 0.055, pillar_h), (sx, -0.26, (roof_z + foot_z) * 0.5), mat_index=1, bevel_width=0.006)
        add_box(bm, uv_layer, (0.055, 0.055, math.hypot(pillar_h, pillar_run)), (sx, (front_bottom_y + front_top_y) * 0.5, (roof_z + foot_z) * 0.5), rot=(math.atan2(pillar_run, pillar_h), 0.0, 0.0), mat_index=1, bevel_width=0.006)
        add_box(bm, uv_layer, (0.055, 0.82, 0.055), (sx, 0.12, roof_z), mat_index=1, bevel_width=0.006)
    add_box(bm, uv_layer, (1.02, 0.06, 0.06), (0.0, -0.26, roof_z), mat_index=1, bevel_width=0.006)
    if damage_stage == 3:
        # Split crossmember with bent, open ends after the blast.
        add_box(bm, uv_layer, (0.37, 0.06, 0.06), (-0.31, 0.50, roof_z - 0.045), rot=(0.12, 0.23, 0.18), mat_index=1, bevel_width=0.004)
        add_box(bm, uv_layer, (0.37, 0.06, 0.06), (0.31, 0.50, roof_z - 0.09), rot=(-0.22, -0.28, -0.12), mat_index=1, bevel_width=0.004)
    else:
        add_box(bm, uv_layer, (1.02, 0.06, 0.06), (0.0, 0.50, roof_z), mat_index=1, bevel_width=0.006)
    # Side rocker bars
    for sx in (-0.54, 0.54):
        add_box(bm, uv_layer, (0.06, 0.82, 0.06), (sx, 0.16, 0.58), mat_index=1, bevel_width=0.005)
    # Roof floodlight bar + comms whip antenna
    if damage_stage == 3:
        # One crushed light housing and a short broken antenna stub.
        add_box(bm, uv_layer, (0.23, 0.08, 0.07), (-0.32, 0.53, roof_z - 0.015), rot=(0.4, 0.3, -0.15), mat_index=0, bevel_width=0.005)
        add_box(bm, uv_layer, (0.14, 0.02, 0.045), (-0.32, 0.578, roof_z - 0.025), rot=(0.4, 0.3, -0.15), mat_index=7)
        add_cylinder(bm, uv_layer, 0.014, 0.21, segments=8, center=(-0.39, -0.26, roof_z + 0.085), rot=(0.1, 0.55, 0.0), mat_index=0)
    else:
        add_box(bm, uv_layer, (0.58, 0.08, 0.07), (0.0, 0.52, roof_z + 0.065), mat_index=0, bevel_width=0.006)
        for sx in (-0.18, 0.18):
            add_box(bm, uv_layer, (0.14, 0.02, 0.06), (sx, 0.565, roof_z + 0.065), mat_index=3)
        # Keep the same antenna length, anchored to the raised rear crossmember.
        add_cylinder(bm, uv_layer, 0.014, 0.72, segments=8, center=(-0.44, -0.26, roof_z + 0.36), mat_index=0)
        add_box(bm, uv_layer, (0.036, 0.036, 0.05), (-0.44, -0.26, roof_z + 0.72), mat_index=3)

    # 6. Rear Heavy Equipment Cargo Bay (centered at Y_bl=-0.76 -> Z_godot=+0.76, floor Z_bl=0.62)
    add_box(bm, uv_layer, (0.86, 0.76, 0.06), (0.0, -0.76, 0.62), mat_index=2, bevel_width=0.006)
    for sx in (-0.42, 0.42):
        add_box(bm, uv_layer, (0.055, 0.78, 0.18), (sx, -0.76, 0.72), mat_index=1, bevel_width=0.006)
    add_box(bm, uv_layer, (0.88, 0.055, 0.18), (0.0, -1.12, 0.72), mat_index=1, bevel_width=0.006)
    # Rear hazard tail beacon bar
    add_box(bm, uv_layer, (0.64, 0.02, 0.055), (0.0, -1.155, 0.60), mat_index=3)

    # Buckle the side/front bodywork around the impact while keeping the camera's
    # overhead cage unchanged until the vehicle is completely destroyed.
    if damage_stage > 0:
        severity = (0.0, 0.045, 0.10, 0.16)[damage_stage]
        for v in bm.verts:
            x, y, z = v.co
            if y > 0.76 and z < 0.92:
                dent = max(0.0, min(1.0, (y - 0.76) / 0.45))
                asym = 0.7 + 0.3 * (1.0 if x < 0.0 else -1.0)
                v.co.y -= severity * dent * asym
                v.co.z -= severity * 0.40 * dent * asym
                v.co.x += severity * dent * 0.18
            if damage_stage == 3 and z > 1.22:
                bend = min(1.0, (z - 1.22) / 0.64)
                v.co.z -= (0.13 + max(0.0, x) * 0.23) * bend
                v.co.x += 0.11 * bend
                v.co.y -= 0.09 * bend

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new(object_name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(object_name, mesh)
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
    m_hull = make_pbr_material("RoverHullAlloy", textures["hull"], metallic=0.45)
    m_orange = make_pbr_material("RoverOrangeCage", textures["orange"], metallic=0.14)
    m_rubber = make_pbr_material("RoverRubberTread", textures["rubber"], metallic=0.04)
    m_glow = make_emissive_material("RoverLampGlow", (0.42, 0.96, 1.0, 1.0), strength=2.4)
    m_case_glow = make_emissive_material("RoverCaseBeacon", (1.0, 0.62, 0.14, 1.0), strength=2.4)

    os.makedirs(MODELS_DIR, exist_ok=True)

    case_obj = build_rover_case([m_hull, m_orange, m_rubber, m_case_glow])
    _export_single(case_obj, os.path.join(MODELS_DIR, "prop_rover_case.glb"))

    wheel_obj = build_rover_wheel([m_hull, m_orange, m_rubber, m_glow])
    wheel_obj.location = (2.2, 0.0, 0.36)
    _export_single(wheel_obj, os.path.join(MODELS_DIR, "prop_rover_wheel.glb"))

    chassis_obj = build_rover_chassis([m_hull, m_orange, m_rubber, m_glow])
    chassis_obj.location = (4.2, 0.0, 0.0)
    _export_single(chassis_obj, os.path.join(MODELS_DIR, "prop_rover.glb"))

    os.makedirs(os.path.dirname(BLEND_PATH), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)


if __name__ == "__main__":
    main()
