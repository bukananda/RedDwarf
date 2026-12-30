"""Tall Firewatch-style Mountain Lookout Outpost & Rotating-Pivot Optical Telescope generator.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_lookout_outpost.py

Generates:
    - Textures in assets/textures/ (lookout_wood_*, lookout_metal_*, telescope_brass_*)
    - Editable Blender scene: blender/lookout_outpost.blend
    - Game-ready GLBs with smooth 31.6-degree exterior 3-flight stairs in assets/models/:
        * prop_lookout_outpost.glb  (tall 9.6m deck, exterior switchback stairs clear of all legs, knee-braced catwalk, glowing cabin)
        * prop_telescope.glb        (tripod base + separate ScopePivot optical head for live rotation)
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "lookout_outpost.blend")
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
    wd_alb, wd_rgh, wd_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    mt_alb, mt_rgh, mt_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    br_alb, br_rgh, br_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        plank_seam = 1.0 if (y % 32) < 2 else 0.0
        for x in range(sz):
            u = x / sz
            grain = tile_fbm(u * 1.2, v * 5.0, 8, 3, 2101)
            knot = tile_fbm(u, v, 6, 2, 2123)
            wh = clamp01(grain * 0.65 + knot * 0.35 - plank_seam * 0.45)
            wd_hgt[y * sz + x] = wh
            i = (y * sz + x) * 4
            tone = 0.72 + wh * 0.45 - plank_seam * 0.25
            wd_alb[i] = clamp01(0.36 * tone)
            wd_alb[i + 1] = clamp01(0.24 * tone)
            wd_alb[i + 2] = clamp01(0.16 * tone)
            wd_alb[i + 3] = 1.0
            wd_rgh[i] = wd_rgh[i + 1] = wd_rgh[i + 2] = clamp01(0.88 - wh * 0.16)
            wd_rgh[i + 3] = 1.0

            m_noise = tile_fbm(u, v, 10, 3, 2207)
            rust = clamp01((m_noise - 0.56) * 2.4)
            mh = clamp01(m_noise)
            mt_hgt[y * sz + x] = mh
            mt_alb[i] = clamp01(0.16 + rust * 0.26)
            mt_alb[i + 1] = clamp01(0.17 + rust * 0.10)
            mt_alb[i + 2] = clamp01(0.19 + rust * 0.04)
            mt_alb[i + 3] = 1.0
            mt_rgh[i] = mt_rgh[i + 1] = mt_rgh[i + 2] = clamp01(0.48 + rust * 0.38)
            mt_rgh[i + 3] = 1.0

            b_noise = tile_fbm(u, v, 8, 2, 2311)
            br_hgt[y * sz + x] = b_noise
            br_alb[i] = clamp01(0.68 + b_noise * 0.18)
            br_alb[i + 1] = clamp01(0.50 + b_noise * 0.14)
            br_alb[i + 2] = clamp01(0.22 + b_noise * 0.08)
            br_alb[i + 3] = 1.0
            br_rgh[i] = br_rgh[i + 1] = br_rgh[i + 2] = clamp01(0.28 + (1.0 - b_noise) * 0.22)
            br_rgh[i + 3] = 1.0

    return {
        "wood": {
            "albedo": save_rgba_png("lookout_wood_albedo", sz, wd_alb, "sRGB"),
            "normal": save_rgba_png("lookout_wood_normal", sz, heightmap_to_normal_rgba(wd_hgt, sz, 2.8), "Non-Color"),
            "rough": save_rgba_png("lookout_wood_rough", sz, wd_rgh, "Non-Color"),
        },
        "metal": {
            "albedo": save_rgba_png("lookout_metal_albedo", sz, mt_alb, "sRGB"),
            "normal": save_rgba_png("lookout_metal_normal", sz, heightmap_to_normal_rgba(mt_hgt, sz, 2.5), "Non-Color"),
            "rough": save_rgba_png("lookout_metal_rough", sz, mt_rgh, "Non-Color"),
        },
        "brass": {
            "albedo": save_rgba_png("telescope_brass_albedo", sz, br_alb, "sRGB"),
            "normal": save_rgba_png("telescope_brass_normal", sz, heightmap_to_normal_rgba(br_hgt, sz, 1.8), "Non-Color"),
            "rough": save_rgba_png("telescope_brass_rough", sz, br_rgh, "Non-Color"),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image], metallic: float = 0.15) -> bpy.types.Material:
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

    t_alb = add_tex(tex_set["albedo"], 260)
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])
    t_rgh = add_tex(tex_set["rough"], 0)
    nt.links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])
    t_nrm = add_tex(tex_set["normal"], -260)
    nrm_map = nt.nodes.new("ShaderNodeNormalMap")
    nrm_map.location = (-180, -260)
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
        bsdf.inputs["Roughness"].default_value = 0.22
        bsdf.inputs["Emission Color"].default_value = color
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def make_glass_window_material(name: str) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.blend_method = "BLEND" if hasattr(mat, "blend_method") else "OPAQUE"
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (1.0, 0.72, 0.36, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.14
        bsdf.inputs["Alpha"].default_value = 0.38
        bsdf.inputs["Emission Color"].default_value = (1.0, 0.56, 0.20, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 0.78
    return mat


def add_box(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    size: tuple[float, float, float],
    center: tuple[float, float, float],
    mat_index: int,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> None:
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    xform = Matrix.Translation(center) @ rot @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    vset = set(verts)
    for v in verts:
        v.co = xform @ v.co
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


def add_beam_between(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    p0: tuple[float, float, float],
    p1: tuple[float, float, float],
    thickness: tuple[float, float],
    mat_index: int,
) -> None:
    a, b = Vector(p0), Vector(p1)
    delta = b - a
    length = delta.length
    if length < 1e-4:
        return
    center = (a + b) * 0.5
    z_axis = delta.normalized()
    up = Vector((0.0, 1.0, 0.0)) if abs(z_axis.y) < 0.92 else Vector((1.0, 0.0, 0.0))
    x_axis = up.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    rot_m = Matrix((x_axis, y_axis, z_axis)).transposed().to_4x4()
    xform = Matrix.Translation(center) @ rot_m @ Matrix.Diagonal((thickness[0], thickness[1], length, 1.0))

    res = bmesh.ops.create_cube(bm, size=1.0)
    vset = set(res["verts"])
    for v in res["verts"]:
        v.co = xform @ v.co
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_index
            for lp in f.loops:
                p = lp.vert.co
                lp[uv_layer].uv = ((p.x + p.y) * 0.4, p.z * 0.4)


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
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments, radius1=r1, radius2=r2, depth=depth)
    verts = res["verts"]
    rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    xform = Matrix.Translation(center) @ rot
    vset = set(verts)
    for v in verts:
        v.co = xform @ v.co
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_index
            f.smooth = True
            for lp in f.loops:
                p = lp.vert.co
                lp[uv_layer].uv = (math.atan2(p.y, p.x) / math.pi * 0.5 + 0.5, p.z * 0.8)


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


def add_collider_ramp_between(
    parent: bpy.types.Object,
    name: str,
    p0: tuple[float, float, float],
    p1: tuple[float, float, float],
    width: float,
    thickness: float = 0.16,
) -> None:
    """Walkable inclined ramp slab whose top surface aligns smoothly from p0 to p1."""
    a, b = Vector(p0), Vector(p1)
    delta = b - a
    length = delta.length
    z_axis_up = Vector((0.0, 0.0, 1.0))
    fwd = delta.normalized()
    right = fwd.cross(z_axis_up).normalized()
    up_n = right.cross(fwd).normalized()

    # Build exact rotated frame: local X = fwd (length), local Y = right (width), local Z = up_n (thickness)
    rot_m = Matrix((fwd, right, up_n)).transposed().to_4x4()
    center = (a + b) * 0.5 - up_n * (thickness * 0.5)

    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    xform = Matrix.Translation(center) @ rot_m @ Matrix.Diagonal((length, width, thickness, 1.0))
    for v in bm.verts:
        v.co = xform @ v.co
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    col_obj = bpy.data.objects.new(f"{name}-convcolonly", mesh)
    col_obj.parent = parent
    bpy.context.scene.collection.objects.link(col_obj)


def _add_stair_flight(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    parent: bpy.types.Object,
    flight_name: str,
    p0: tuple[float, float, float],
    p1: tuple[float, float, float],
    width: float,
    num_treads: int,
) -> None:
    """Visual treads + steel stringers + handrails + exact smooth walkable ramp collider."""
    a, b = Vector(p0), Vector(p1)
    delta = b - a
    horiz = Vector((delta.x, delta.y, 0.0)).normalized()
    right = horiz.cross(Vector((0.0, 0.0, 1.0))).normalized()
    yaw = math.atan2(horiz.y, horiz.x)
    tread_depth = delta.xy.length / float(num_treads) + 0.04

    for s in range(num_treads):
        t = (s + 0.5) / float(num_treads)
        pt = a.lerp(b, t)
        add_box(bm, uv_layer, (tread_depth, width, 0.08), (pt.x, pt.y, pt.z - 0.04), mat_index=0, rot_euler=(0.0, 0.0, yaw))

    half_w = width * 0.5 + 0.04
    for side in (-1.0, 1.0):
        off = right * (side * half_w)
        # Stringer beam
        add_beam_between(bm, uv_layer, tuple(a + off - Vector((0, 0, 0.08))), tuple(b + off - Vector((0, 0, 0.08))), (0.09, 0.18), mat_index=1)
        # Sloped handrail
        add_beam_between(bm, uv_layer, tuple(a + off + Vector((0, 0, 0.92))), tuple(b + off + Vector((0, 0, 0.92))), (0.07, 0.07), mat_index=0)
        # Posts along flight
        for k in range(3):
            fk = k / 2.0
            post_base = a.lerp(b, fk) + off
            add_box(bm, uv_layer, (0.08, 0.08, 0.96), (post_base.x, post_base.y, post_base.z + 0.48), mat_index=0)

    add_collider_ramp_between(parent, f"Col_{flight_name}", p0, p1, width=width, thickness=0.16)
    flight_dir = (b - a).normalized()
    flight_len = (b - a).length
    trim_s = min(0.45, flight_len * 0.12)
    trim_e = min(0.60, flight_len * 0.14)
    a_rail = a + flight_dir * trim_s
    b_rail = b - flight_dir * trim_e
    for side_tag, side in (("L", -1.0), ("R", 1.0)):
        rail_off = right * (side * (width * 0.5 + 0.08))
        add_collider_ramp_between(
            parent,
            f"Col_{flight_name}Rail{side_tag}",
            tuple(a_rail + rail_off + Vector((0, 0, 1.06))),
            tuple(b_rail + rail_off + Vector((0, 0, 1.06))),
            width=0.12,
            thickness=1.10,
        )


def build_lookout_outpost(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Tall Firewatch-style Mountain Lookout Tower (deck at Z = 9.60m, total roof/beacon ~14.2m).

    Exterior 3-flight 31.6-degree switchback stairs sit completely OUTSIDE the +/-2.8m tower legs
    so nothing ever blocks climbing up to the observation balcony & cabin!
    """
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    deck_z = 9.60

    # Dummy mesh created after we also attach colliders
    mesh = bpy.data.meshes.new("prop_lookout_outpost_Mesh")
    obj = bpy.data.objects.new("prop_lookout_outpost", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    # 1. Four tall splayed timber stilts extending deep below ground Z = -4.20 up to Z = 9.48 (X/Y +/-2.85 at Z=0 -> +/-2.05 top)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            s_bot = lerp(2.85, 2.05, -4.20 / deck_z)
            add_beam_between(
                bm, uv_layer,
                (sx * s_bot, sy * s_bot, -4.20),
                (sx * 2.05, sy * 2.05, deck_z - 0.12),
                (0.32, 0.32),
                mat_index=0,
            )
            add_box(bm, uv_layer, (0.52, 0.52, 0.42), (sx * 2.82, sy * 2.82, 0.08), mat_index=1)

    # Multi-tier horizontal girts & X-bracing across all 4 tower bays (stays strictly inside +/-2.85)
    for tier in range(3):
        z0 = tier * 3.10 + 0.20
        z1 = z0 + 3.00
        t0 = z0 / deck_z
        t1 = z1 / deck_z
        s0 = lerp(2.68, 2.05, t0)
        s1 = lerp(2.68, 2.05, t1)
        for sign in (-1.0, 1.0):
            # Front/Back girts & X-braces
            add_beam_between(bm, uv_layer, (-s1, sign * s1, z1), (s1, sign * s1, z1), (0.16, 0.16), mat_index=0)
            add_beam_between(bm, uv_layer, (-s0, sign * s0, z0), (s1, sign * s1, z1), (0.12, 0.12), mat_index=0)
            add_beam_between(bm, uv_layer, (s0, sign * s0, z0), (-s1, sign * s1, z1), (0.12, 0.12), mat_index=0)
            # Left/Right girts & X-braces
            add_beam_between(bm, uv_layer, (sign * s1, -s1, z1), (sign * s1, s1, z1), (0.16, 0.16), mat_index=0)
            add_beam_between(bm, uv_layer, (sign * s0, -s0, z0), (sign * s1, s1, z1), (0.12, 0.12), mat_index=0)
            add_beam_between(bm, uv_layer, (sign * s0, s0, z0), (sign * s1, -s1, z1), (0.12, 0.12), mat_index=0)

    # Diagonal under-deck knee-braces supporting the wide overhanging 8.6m x 8.6m balcony
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_beam_between(bm, uv_layer, (sx * 2.12, sy * 2.12, deck_z - 1.95), (sx * 4.02, sy * 4.02, deck_z - 0.14), (0.18, 0.18), mat_index=0)
    for sign in (-1.0, 1.0):
        add_beam_between(bm, uv_layer, (sign * 2.12, 0.0, deck_z - 1.75), (sign * 3.95, 0.0, deck_z - 0.14), (0.16, 0.16), mat_index=0)
        add_beam_between(bm, uv_layer, (0.0, sign * 2.12, deck_z - 1.75), (0.0, sign * 3.95, deck_z - 0.14), (0.16, 0.16), mat_index=0)

    # 2. Exterior 3-Flight Switchback Staircase (clear outside +/-4.30m widened balcony deck!)
    stair_w = 1.45
    l1_z, l2_z = 3.20, 6.40
    stair_x = 4.95
    front_y = -5.05
    # Ground entry apron at (-4.95, +1.85, 0.0) + 3-sided sloped concrete ramps into mountain ridge
    add_box(bm, uv_layer, (1.72, 1.35, 0.24), (-stair_x, 1.85, -0.10), mat_index=1)
    add_collider_box(obj, "Col_StairGroundPad", (1.72, 1.35, 0.32), (-stair_x, 1.85, -0.14))
    # Front (+Y) apron ramp
    add_beam_between(bm, uv_layer, (-stair_x, 3.85, -0.86), (-stair_x, 2.45, -0.04), (1.70, 0.14), mat_index=1)
    add_collider_ramp_between(obj, "Col_StairEntryRamp", (-stair_x, 3.85, -0.82), (-stair_x, 2.45, 0.02), width=1.80, thickness=0.28)
    # Left (-X) & Right (+X) apron ramps so approaching stairs from the side never catches a step edge
    add_beam_between(bm, uv_layer, (-stair_x - 1.75, 2.00, -0.86), (-stair_x - 0.80, 2.00, -0.04), (1.40, 0.14), mat_index=1)
    add_collider_ramp_between(obj, "Col_StairEntryRampL", (-stair_x - 1.75, 2.00, -0.82), (-stair_x - 0.80, 2.00, 0.02), width=1.55, thickness=0.28)
    add_beam_between(bm, uv_layer, (-stair_x + 1.75, 2.00, -0.86), (-stair_x + 0.80, 2.00, -0.04), (1.40, 0.14), mat_index=1)
    add_collider_ramp_between(obj, "Col_StairEntryRampR", (-stair_x + 1.75, 2.00, -0.82), (-stair_x + 0.80, 2.00, 0.02), width=1.55, thickness=0.28)

    # Flight 1: (-4.95, 1.35, 0.0) -> Landing 1 (-4.95, -4.25, 3.20) [run 5.6m, rise 3.2m = 29.7 deg]
    _add_stair_flight(bm, uv_layer, obj, "Flight1", (-stair_x, 1.35, 0.0), (-stair_x, front_y + 0.80, l1_z), stair_w, 17)
    # Landing 1 platform centered at (-4.95, -5.05, 3.20), size (1.65 x 1.65)
    l1_cx, l1_cy = -stair_x, front_y
    add_box(bm, uv_layer, (1.65, 1.65, 0.20), (l1_cx, l1_cy, l1_z - 0.10), mat_index=0)
    add_collider_box(obj, "Col_Landing1", (1.65, 1.65, 0.20), (l1_cx, l1_cy, l1_z - 0.10))
    add_beam_between(bm, uv_layer, (l1_cx - 0.72, l1_cy - 0.72, -4.5), (l1_cx - 0.72, l1_cy - 0.72, l1_z), (0.20, 0.20), mat_index=0)
    add_beam_between(bm, uv_layer, (l1_cx + 0.72, l1_cy - 0.72, -4.5), (l1_cx + 0.72, l1_cy - 0.72, l1_z), (0.20, 0.20), mat_index=0)
    # Guardrails on outer Left (-X) & Front (-Y) of Landing 1
    add_box(bm, uv_layer, (0.08, 1.65, 0.08), (l1_cx - 0.78, l1_cy, l1_z + 0.92), mat_index=0)
    add_box(bm, uv_layer, (1.65, 0.08, 0.08), (l1_cx, l1_cy - 0.78, l1_z + 0.92), mat_index=0)
    add_collider_box(obj, "Col_L1RailL", (0.14, 1.65, 1.00), (l1_cx - 0.78, l1_cy, l1_z + 0.50))
    add_collider_box(obj, "Col_L1RailF", (1.65, 0.14, 1.00), (l1_cx, l1_cy - 0.78, l1_z + 0.50))

    # Flight 2: (-4.12, -5.05, 3.20) -> Landing 2 (+4.12, -5.05, 6.40) [run 8.24m, rise 3.2m = 21.2 deg]
    _add_stair_flight(bm, uv_layer, obj, "Flight2", (-(stair_x - 0.83), front_y, l1_z), (stair_x - 0.83, front_y, l2_z), stair_w, 22)
    # Landing 2 platform centered at (+4.95, -5.05, 6.40), size (1.65 x 1.65)
    l2_cx, l2_cy = stair_x, front_y
    add_box(bm, uv_layer, (1.65, 1.65, 0.20), (l2_cx, l2_cy, l2_z - 0.10), mat_index=0)
    add_collider_box(obj, "Col_Landing2", (1.65, 1.65, 0.20), (l2_cx, l2_cy, l2_z - 0.10))
    add_beam_between(bm, uv_layer, (l2_cx + 0.72, l2_cy - 0.72, -4.5), (l2_cx + 0.72, l2_cy - 0.72, l2_z), (0.20, 0.20), mat_index=0)
    add_beam_between(bm, uv_layer, (l2_cx - 0.72, l2_cy - 0.72, -4.5), (l2_cx - 0.72, l2_cy - 0.72, l2_z), (0.20, 0.20), mat_index=0)
    # Guardrails on outer Right (+X) & Front (-Y) of Landing 2
    add_box(bm, uv_layer, (0.08, 1.65, 0.08), (l2_cx + 0.78, l2_cy, l2_z + 0.92), mat_index=0)
    add_box(bm, uv_layer, (1.65, 0.08, 0.08), (l2_cx, l2_cy - 0.78, l2_z + 0.92), mat_index=0)
    add_collider_box(obj, "Col_L2RailR", (0.14, 1.65, 1.00), (l2_cx + 0.78, l2_cy, l2_z + 0.50))
    add_collider_box(obj, "Col_L2RailF", (1.65, 0.14, 1.00), (l2_cx, l2_cy - 0.78, l2_z + 0.50))

    # Flight 3: (+4.95, -4.22, 6.40) -> Upper Vestibule (+4.95, 1.45, 9.60) [run 5.67m, rise 3.2m = 29.4 deg]
    _add_stair_flight(bm, uv_layer, obj, "Flight3", (stair_x, front_y + 0.83, l2_z), (stair_x, 1.45, deck_z), stair_w, 17)
    # Upper Vestibule landing connecting Flight 3 seamlessly onto the main Balcony Deck (+4.20..+5.72, +1.45..+3.20)
    add_box(bm, uv_layer, (1.60, 1.80, 0.22), (stair_x + 0.05, 2.35, deck_z - 0.11), mat_index=0)
    add_collider_box(obj, "Col_DeckVestibule", (1.65, 1.80, 0.22), (stair_x + 0.05, 2.35, deck_z - 0.11))
    # Upper Vestibule full-height ground support columns (anchored down to Z = -4.5 so nothing ever hangs!)
    add_beam_between(bm, uv_layer, (stair_x + 0.75, 3.15, -4.5), (stair_x + 0.75, 3.15, deck_z), (0.20, 0.20), mat_index=0)
    add_beam_between(bm, uv_layer, (stair_x + 0.75, 1.52, -4.5), (stair_x + 0.75, 1.52, deck_z), (0.18, 0.18), mat_index=0)
    add_beam_between(bm, uv_layer, (stair_x + 0.75, 1.52, 3.20), (stair_x + 0.75, 3.15, 3.20), (0.14, 0.14), mat_index=0)
    add_beam_between(bm, uv_layer, (stair_x + 0.75, 1.52, 6.40), (stair_x + 0.75, 3.15, 6.40), (0.14, 0.14), mat_index=0)
    add_beam_between(bm, uv_layer, (stair_x + 0.75, 1.52, 3.20), (stair_x + 0.75, 3.15, 6.40), (0.11, 0.11), mat_index=0)
    add_beam_between(bm, uv_layer, (stair_x + 0.75, 3.15, 3.20), (stair_x + 0.75, 1.52, 6.40), (0.11, 0.11), mat_index=0)
    add_beam_between(bm, uv_layer, (2.25, 2.35, deck_z - 2.6), (stair_x + 0.70, 2.35, deck_z - 0.12), (0.16, 0.16), mat_index=0)
    add_box(bm, uv_layer, (0.08, 1.80, 0.08), (stair_x + 0.78, 2.35, deck_z + 0.96), mat_index=0)
    add_box(bm, uv_layer, (1.60, 0.08, 0.08), (stair_x + 0.05, 3.22, deck_z + 0.96), mat_index=0)
    add_collider_box(obj, "Col_VestRailR", (0.14, 1.80, 1.05), (stair_x + 0.78, 2.35, deck_z + 0.52))
    add_collider_box(obj, "Col_VestRailB", (1.60, 0.14, 1.05), (stair_x + 0.05, 3.22, deck_z + 0.52))

    # 3. Wide Main Elevated Observation Deck & Wraparound Catwalk (8.60m x 8.60m at Z = 9.60)
    deck_half = 4.30
    rail_pos = 4.24
    add_box(bm, uv_layer, (deck_half * 2.0, deck_half * 2.0, 0.24), (0.0, 0.0, deck_z - 0.12), mat_index=0)
    add_box(bm, uv_layer, (deck_half * 2.0 + 0.18, deck_half * 2.0 + 0.18, 0.10), (0.0, 0.0, deck_z - 0.26), mat_index=1)
    add_collider_box(obj, "Col_DeckFloor", (deck_half * 2.0, deck_half * 2.0, 0.24), (0.0, 0.0, deck_z - 0.12))

    # Perimeter Balcony Railings (leaving wide 1.80m entry gap on Right side Y = +1.45..+3.25 for Vestibule!)
    add_box(bm, uv_layer, (deck_half * 2.0, 0.08, 0.08), (0.0, rail_pos, deck_z + 0.96), mat_index=0)
    add_box(bm, uv_layer, (deck_half * 2.0, 0.06, 0.06), (0.0, rail_pos, deck_z + 0.48), mat_index=0)
    add_box(bm, uv_layer, (deck_half * 2.0, 0.08, 0.08), (0.0, -rail_pos, deck_z + 0.96), mat_index=0)
    add_box(bm, uv_layer, (deck_half * 2.0, 0.06, 0.06), (0.0, -rail_pos, deck_z + 0.48), mat_index=0)
    add_box(bm, uv_layer, (0.08, rail_pos * 2.0, 0.08), (-rail_pos, 0.0, deck_z + 0.96), mat_index=0)
    add_box(bm, uv_layer, (0.06, rail_pos * 2.0, 0.06), (-rail_pos, 0.0, deck_z + 0.48), mat_index=0)
    # Right balcony rail segments leave Y = +1.45..+3.25 wide open for the Vestibule!
    add_box(bm, uv_layer, (0.08, 5.70, 0.08), (rail_pos, -1.40, deck_z + 0.96), mat_index=0)
    add_box(bm, uv_layer, (0.06, 5.70, 0.06), (rail_pos, -1.40, deck_z + 0.48), mat_index=0)
    add_box(bm, uv_layer, (0.08, 1.04, 0.08), (rail_pos, 3.74, deck_z + 0.96), mat_index=0)
    add_box(bm, uv_layer, (0.06, 1.04, 0.06), (rail_pos, 3.74, deck_z + 0.48), mat_index=0)

    for px in (-rail_pos, -2.12, 0.0, 2.12, rail_pos):
        add_box(bm, uv_layer, (0.10, 0.10, 1.00), (px, rail_pos, deck_z + 0.50), mat_index=0)
        add_box(bm, uv_layer, (0.10, 0.10, 1.00), (px, -rail_pos, deck_z + 0.50), mat_index=0)
    for py in (-2.12, 0.0, 1.45, 3.25):
        add_box(bm, uv_layer, (0.10, 0.10, 1.00), (-rail_pos, py, deck_z + 0.50), mat_index=0)
        add_box(bm, uv_layer, (0.10, 0.10, 1.00), (rail_pos, py, deck_z + 0.50), mat_index=0)

    add_collider_box(obj, "Col_RailBack", (deck_half * 2.0, 0.14, 1.05), (0.0, rail_pos, deck_z + 0.52))
    add_collider_box(obj, "Col_RailFront", (deck_half * 2.0, 0.14, 1.05), (0.0, -rail_pos, deck_z + 0.52))
    add_collider_box(obj, "Col_RailLeft", (0.14, rail_pos * 2.0, 1.05), (-rail_pos, 0.0, deck_z + 0.52))
    add_collider_box(obj, "Col_RailRightFront", (0.14, 5.70, 1.05), (rail_pos, -1.40, deck_z + 0.52))
    add_collider_box(obj, "Col_RailRightBack", (0.14, 1.04, 1.05), (rail_pos, 3.74, deck_z + 0.52))

    # 4. Enclosed Lookout Cabin Room (4.0m x 4.0m interior, Z = 9.60 .. 12.25)
    add_box(bm, uv_layer, (4.00, 0.18, 0.98), (0.0, 1.91, deck_z + 0.49), mat_index=0)
    add_box(bm, uv_layer, (0.18, 4.00, 0.98), (-1.91, 0.0, deck_z + 0.49), mat_index=0)
    add_box(bm, uv_layer, (0.18, 4.00, 0.98), (1.91, 0.0, deck_z + 0.49), mat_index=0)
    add_box(bm, uv_layer, (1.42, 0.18, 0.98), (-1.29, -1.91, deck_z + 0.49), mat_index=0)
    add_box(bm, uv_layer, (1.42, 0.18, 0.98), (1.29, -1.91, deck_z + 0.49), mat_index=0)

    add_box(bm, uv_layer, (4.00, 0.18, 0.36), (0.0, 1.91, deck_z + 2.44), mat_index=0)
    add_box(bm, uv_layer, (0.18, 4.00, 0.36), (-1.91, 0.0, deck_z + 2.44), mat_index=0)
    add_box(bm, uv_layer, (0.18, 4.00, 0.36), (1.91, 0.0, deck_z + 2.44), mat_index=0)
    add_box(bm, uv_layer, (4.00, 0.18, 0.36), (0.0, -1.91, deck_z + 2.44), mat_index=0)

    for cx in (-1.91, 1.91):
        for cy in (-1.91, 1.91):
            add_box(bm, uv_layer, (0.22, 0.22, 2.62), (cx, cy, deck_z + 1.31), mat_index=0)
    add_box(bm, uv_layer, (0.14, 0.18, 2.30), (-0.60, -1.91, deck_z + 1.15), mat_index=0)
    add_box(bm, uv_layer, (0.14, 0.18, 2.30), (0.60, -1.91, deck_z + 1.15), mat_index=0)

    for m_off in (-1.00, 0.0, 1.00):
        add_box(bm, uv_layer, (0.09, 0.14, 1.30), (m_off, 1.91, deck_z + 1.62), mat_index=0)
        add_box(bm, uv_layer, (0.14, 0.09, 1.30), (-1.91, m_off, deck_z + 1.62), mat_index=0)
        add_box(bm, uv_layer, (0.14, 0.09, 1.30), (1.91, m_off, deck_z + 1.62), mat_index=0)
    add_box(bm, uv_layer, (3.68, 0.04, 1.26), (0.0, 1.91, deck_z + 1.62), mat_index=2)
    add_box(bm, uv_layer, (0.04, 3.68, 1.26), (-1.91, 0.0, deck_z + 1.62), mat_index=2)
    add_box(bm, uv_layer, (0.04, 3.68, 1.26), (1.91, 0.0, deck_z + 1.62), mat_index=2)
    add_box(bm, uv_layer, (1.16, 0.04, 1.26), (-1.24, -1.91, deck_z + 1.62), mat_index=2)
    add_box(bm, uv_layer, (1.16, 0.04, 1.26), (1.24, -1.91, deck_z + 1.62), mat_index=2)

    add_collider_box(obj, "Col_CabinBack", (4.00, 0.22, 2.62), (0.0, 1.91, deck_z + 1.31))
    add_collider_box(obj, "Col_CabinLeft", (0.22, 4.00, 2.62), (-1.91, 0.0, deck_z + 1.31))
    add_collider_box(obj, "Col_CabinRight", (0.22, 4.00, 2.62), (1.91, 0.0, deck_z + 1.31))
    add_collider_box(obj, "Col_CabinFrontL", (1.42, 0.22, 2.62), (-1.29, -1.91, deck_z + 1.31))
    add_collider_box(obj, "Col_CabinFrontR", (1.42, 0.22, 2.62), (1.29, -1.91, deck_z + 1.31))

    # Interior Table at back wall (top at Z = 9.60 + 0.85 = 10.45)
    add_box(bm, uv_layer, (2.20, 0.82, 0.08), (0.0, 1.32, deck_z + 0.81), mat_index=0)
    for lx in (-0.98, 0.98):
        for ly in (0.98, 1.64):
            add_box(bm, uv_layer, (0.10, 0.10, 0.78), (lx, ly, deck_z + 0.39), mat_index=1)
    add_collider_box(obj, "Col_CabinTable", (2.20, 0.82, 0.85), (0.0, 1.32, deck_z + 0.425))

    # 5. Dramatic Overhanging Firewatch Hip Roof + Mast + Red Beacon (Z = 12.22 .. 14.35)
    roof_z = deck_z + 2.62
    add_box(bm, uv_layer, (7.10, 7.10, 0.22), (0.0, 0.0, roof_z + 0.11), mat_index=1)
    add_box(bm, uv_layer, (5.80, 5.80, 0.22), (0.0, 0.0, roof_z + 0.31), mat_index=0)
    add_box(bm, uv_layer, (4.10, 4.10, 0.20), (0.0, 0.0, roof_z + 0.50), mat_index=1)
    add_box(bm, uv_layer, (2.20, 2.20, 0.18), (0.0, 0.0, roof_z + 0.68), mat_index=0)
    add_cylinder(bm, uv_layer, 0.06, 0.03, 1.45, (0.0, 0.0, roof_z + 1.45), (0.0, 0.0, 0.0), 8, mat_index=1)
    add_cylinder(bm, uv_layer, 0.18, 0.14, 0.22, (0.0, 0.0, roof_z + 2.20), (0.0, 0.0, 0.0), 10, mat_index=3)
    add_collider_box(obj, "Col_CabinRoof", (7.10, 7.10, 0.32), (0.0, 0.0, roof_z + 0.16))

    # Tower legs colliders (lower bays strictly inside +/-2.85, completely clear of exterior stairs at +/-3.55 and -4.45!)
    for idx, (sx, sy) in enumerate([(-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)]):
        add_collider_box(obj, f"Col_Leg_{idx}", (0.38, 0.38, deck_z + 1.0), (sx * 2.38, sy * 2.38, (deck_z - 1.0) * 0.5))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.material_index != 3:
            f.smooth = False
    bm.to_mesh(mesh)
    bm.free()

    return obj


def build_telescope_with_pivot(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Builds prop_telescope with stationary TripodBase + rotatable ScopePivot child at (0, 0, 1.28) in Blender -> (0, 1.28, 0) in Godot."""
    # 1. Tripod Base
    bm_base = bmesh.new()
    uv_b = bm_base.loops.layers.uv.new("UVMap")
    for k in range(3):
        ang = (k / 3.0) * math.tau + math.radians(30.0)
        foot = (math.cos(ang) * 0.42, math.sin(ang) * 0.42, 0.0)
        hub = (math.cos(ang) * 0.06, math.sin(ang) * 0.06, 1.12)
        add_beam_between(bm_base, uv_b, foot, hub, (0.055, 0.055), mat_index=0)
        mid_f = (math.cos(ang) * 0.24, math.sin(ang) * 0.24, 0.48)
        add_beam_between(bm_base, uv_b, mid_f, (0.0, 0.0, 0.56), (0.03, 0.03), mat_index=1)
    add_cylinder(bm_base, uv_b, 0.11, 0.10, 0.12, (0.0, 0.0, 1.16), (0.0, 0.0, 0.0), 12, mat_index=1)
    bmesh.ops.recalc_face_normals(bm_base, faces=bm_base.faces)
    mesh_base = bpy.data.meshes.new("prop_telescope_Mesh")
    bm_base.to_mesh(mesh_base)
    bm_base.free()

    root_obj = bpy.data.objects.new("prop_telescope", mesh_base)
    bpy.context.scene.collection.objects.link(root_obj)
    for m in mats:
        root_obj.data.materials.append(m)

    add_collider_box(root_obj, "Col_Telescope", (0.76, 0.76, 1.48), (0.0, 0.0, 0.74))

    # 2. Rotating ScopePivot child located at yoke center Z = 1.28 (horizontal tube facing -Y Blender -> +Z Godot)
    bm_scope = bmesh.new()
    uv_s = bm_scope.loops.layers.uv.new("UVMap")
    add_box(bm_scope, uv_s, (0.20, 0.09, 0.16), (0.0, 0.0, -0.02), mat_index=1)
    tilt = math.radians(90.0) # Align cylinder axis cleanly with horizontal -Y (Blender) = +Z (Godot)
    add_cylinder(bm_scope, uv_s, 0.075, 0.095, 0.85, (0.0, -0.05, 0.06), (tilt, 0.0, 0.0), 14, mat_index=4)
    add_cylinder(bm_scope, uv_s, 0.105, 0.11, 0.24, (0.0, -0.52, 0.06), (tilt, 0.0, 0.0), 14, mat_index=1)
    add_cylinder(bm_scope, uv_s, 0.088, 0.088, 0.03, (0.0, -0.58, 0.06), (tilt, 0.0, 0.0), 14, mat_index=2)
    add_cylinder(bm_scope, uv_s, 0.042, 0.032, 0.22, (0.0, 0.42, 0.06), (tilt, 0.0, 0.0), 10, mat_index=1)
    add_cylinder(bm_scope, uv_s, 0.024, 0.026, 0.30, (0.07, 0.05, 0.18), (tilt, 0.0, 0.0), 8, mat_index=1)

    bmesh.ops.recalc_face_normals(bm_scope, faces=bm_scope.faces)
    mesh_scope = bpy.data.meshes.new("ScopePivot_Mesh")
    bm_scope.to_mesh(mesh_scope)
    bm_scope.free()

    pivot_obj = bpy.data.objects.new("ScopePivot", mesh_scope)
    pivot_obj.parent = root_obj
    pivot_obj.location = (0.0, 0.0, 1.28)
    bpy.context.scene.collection.objects.link(pivot_obj)
    for m in mats:
        pivot_obj.data.materials.append(m)

    return root_obj


def export_glb(obj: bpy.types.Object, filepath: str) -> None:
    orig_loc = obj.location.copy()
    obj.location = (0.0, 0.0, 0.0)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    for ch in obj.children:
        ch.select_set(True)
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

    mat_wood = make_pbr_material("Mat_LookoutWood", tex["wood"], metallic=0.05)
    mat_metal = make_pbr_material("Mat_LookoutMetal", tex["metal"], metallic=0.55)
    mat_glass = make_glass_window_material("Mat_LookoutWarmWindow")
    mat_beacon = make_emissive_material("Mat_LookoutBeacon", (1.0, 0.22, 0.14, 1.0), 3.6)
    mat_brass = make_pbr_material("Mat_TelescopeBrass", tex["brass"], metallic=0.78)
    mat_lens = make_emissive_material("Mat_TelescopeLens", (0.28, 0.82, 0.96, 1.0), 1.4)

    lookout = build_lookout_outpost([mat_wood, mat_metal, mat_glass, mat_beacon])
    export_glb(lookout, os.path.join(MODELS_DIR, "prop_lookout_outpost.glb"))

    telescope = build_telescope_with_pivot([mat_wood, mat_metal, mat_lens, mat_beacon, mat_brass])
    telescope.location = (12.0, 0.0, 0.0)
    export_glb(telescope, os.path.join(MODELS_DIR, "prop_telescope.glb"))

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print("Exported tall Lookout Outpost + rotating ScopePivot Telescope successfully!")


if __name__ == "__main__":
    main()
