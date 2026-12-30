"""Incapacitated Expedition Scientist Astronaut generator for Ekspedisi Katai Merah.

Matches the chunky retro-gritty spacesuit style of char_astronaut.glb, re-colored
with dusty Science-Teal expedition armor (matching the Research Outpost), dirtier
ash-stained fabric, a dim cracked amber visor, and a weak red-amber SOS beacon.
Posed sprawled/propped against its backpack on the ground (Z = 0) with a convex collider.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_survivor.py
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "survivor_scientist.blend")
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
        total += tile_value_noise(u, v, p, seed + o * 67) * amp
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


def heightmap_to_normal_rgba(height: list[float], size: int, strength: float = 2.6) -> list[float]:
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


def generate_scientist_textures() -> dict[str, dict[str, bpy.types.Image]]:
    sz = 128

    # 1. Ash-stained dirty off-white expedition suit fabric
    f_alb, f_rgh, f_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            quilt = abs(math.sin(v * math.pi * 8.0)) * 0.4 + abs(math.sin(u * math.pi * 4.0)) * 0.15
            grime = tile_fbm(u, v, 7, 3, 1501)
            stain = 1.0 if tile_fbm(u, v, 5, 3, 1523) > 0.62 else 0.0
            f_hgt[y * sz + x] = clamp01(0.45 + quilt * 0.4 + grime * 0.15)
            tone = (0.50 + quilt * 0.16) * (0.65 + grime * 0.35)
            i = (y * sz + x) * 4
            if stain > 0.5:
                # Dusty crimson-ash planet soil stain
                f_alb[i] = clamp01(tone * 0.78 + 0.06)
                f_alb[i + 1] = clamp01(tone * 0.56)
                f_alb[i + 2] = clamp01(tone * 0.58)
            else:
                f_alb[i] = clamp01(tone * 0.92)
                f_alb[i + 1] = clamp01(tone * 0.90)
                f_alb[i + 2] = clamp01(tone * 0.86)
            f_alb[i + 3] = 1.0
            rv = clamp01(0.94 - quilt * 0.15)
            f_rgh[i] = f_rgh[i + 1] = f_rgh[i + 2] = rv
            f_rgh[i + 3] = 1.0

    # 2. Scuffed Science-Teal Expedition Armor Plates
    t_alb, t_rgh, t_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            wear = tile_fbm(u, v, 8, 3, 1549)
            scratch = 1.0 if tile_fbm(u * 2.0, v, 14, 2, 1571) > 0.76 else 0.0
            t_hgt[y * sz + x] = clamp01(0.6 + scratch * 0.15 + wear * 0.2)
            if scratch > 0.5:
                cr, cg, cb = 0.42, 0.44, 0.46
            else:
                cr, cg, cb = 0.13, 0.44, 0.41
            dirt = 0.72 + wear * 0.34
            i = (y * sz + x) * 4
            t_alb[i] = clamp01(cr * dirt)
            t_alb[i + 1] = clamp01(cg * dirt)
            t_alb[i + 2] = clamp01(cb * dirt)
            t_alb[i + 3] = 1.0
            rv = clamp01(0.68 - scratch * 0.32)
            t_rgh[i] = t_rgh[i + 1] = t_rgh[i + 2] = rv
            t_rgh[i + 3] = 1.0

    return {
        "fabric": {
            "albedo": save_rgba_png("survivor_fabric_albedo", sz, f_alb, "sRGB"),
            "normal": save_rgba_png("survivor_fabric_normal", sz, heightmap_to_normal_rgba(f_hgt, sz, 2.5), "Non-Color"),
            "rough": save_rgba_png("survivor_fabric_rough", sz, f_rgh, "Non-Color"),
        },
        "teal_armor": {
            "albedo": save_rgba_png("survivor_teal_albedo", sz, t_alb, "sRGB"),
            "normal": save_rgba_png("survivor_teal_normal", sz, heightmap_to_normal_rgba(t_hgt, sz, 2.6), "Non-Color"),
            "rough": save_rgba_png("survivor_teal_rough", sz, t_rgh, "Non-Color"),
        },
        "dark": {
            "albedo": bpy.data.images.load(os.path.join(TEXTURES_DIR, "suit_dark_albedo.png")),
            "normal": bpy.data.images.load(os.path.join(TEXTURES_DIR, "suit_dark_normal.png")),
            "rough": bpy.data.images.load(os.path.join(TEXTURES_DIR, "suit_dark_rough.png")),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image], metallic: float = 0.0) -> bpy.types.Material:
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
        bsdf.inputs["Metallic"].default_value = 0.25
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
                    lp[uv_layer].uv = (p.x * 1.8 + 0.5, p.y * 1.8 + 0.5)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 1.8 + 0.5, p.z * 1.8 + 0.5)
                else:
                    lp[uv_layer].uv = (p.x * 1.8 + 0.5, p.z * 1.8 + 0.5)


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
                lp[uv_layer].uv = (p.x * 2.0 + 0.5, p.z * 2.0 + 0.5)


def add_sphere(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    radius: float,
    scale_vec: tuple[float, float, float],
    center: tuple[float, float, float],
    mat_index: int,
    subdivisions: int = 2,
) -> None:
    res = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius)
    vset = set(res["verts"])
    xform = Matrix.Translation(center) @ Matrix.Diagonal((scale_vec[0], scale_vec[1], scale_vec[2], 1.0))
    for v in vset:
        v.co = xform @ v.co
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_index
            for lp in f.loops:
                d = (lp.vert.co - Vector(center)).normalized()
                lp[uv_layer].uv = (0.5 + math.atan2(d.y, d.x) / (2.0 * math.pi), 0.5 - math.asin(max(-1.0, min(1.0, d.z))) / math.pi)


def build_part_mesh(
    name: str,
    bm: bmesh.types.BMesh,
    mats: list[bpy.types.Material],
    location: tuple[float, float, float],
    rot_euler: tuple[float, float, float],
    parent: bpy.types.Object,
) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.parent = parent
    obj.location = location
    obj.rotation_euler = rot_euler
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    return obj


def _auto_ground_object_tree(root: bpy.types.Object) -> float:
    """Shift direct child pivot down/up so the lowest world-Z mesh vertex rests flush at Z = 0.0."""
    bpy.context.view_layer.update()
    min_z = 9999.0
    parts = []
    stack = [root]
    while stack:
        obj = stack.pop()
        if obj.type == "MESH" and not obj.name.endswith("-convcolonly"):
            wm = obj.matrix_world
            p_min, p_max = 9999.0, -9999.0
            for v in obj.data.vertices:
                wz = (wm @ v.co).z
                min_z = min(min_z, wz)
                p_min = min(p_min, wz)
                p_max = max(p_max, wz)
            parts.append((obj.name, p_min, p_max))
        for c in obj.children:
            stack.append(c)
    if min_z < 9000.0:
        for c in root.children:
            if not c.name.endswith("-convcolonly"):
                c.location.z -= min_z
        bpy.context.view_layer.update()
        for name, p_min, p_max in parts:
            print(f"  part {name}: z=[{p_min - min_z:.3f}, {p_max - min_z:.3f}]")
    return min_z


def build_downed_survivor(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Builds the incapacitated scientist slumped back (~28 deg) leaning firmly against a rock/wall.

    Local orientation in Godot after Y-up glTF export:
      -Z = front (legs/visor facing open area)
      +Z = back (backpack leaning against boulder/wall)
    """
    root = bpy.data.objects.new("SurvivorRoot", None)
    bpy.context.scene.collection.objects.link(root)

    # Recline +28 deg back toward -Y in Blender (+Z in Godot) so shoulders/backpack lean cleanly on boulder
    pose_pivot = bpy.data.objects.new("BodyPose", None)
    pose_pivot.parent = root
    pose_pivot.location = (0.0, 0.24, -0.64)
    pose_pivot.rotation_euler = (math.radians(28.0), math.radians(2.0), 0.0)
    bpy.context.scene.collection.objects.link(pose_pivot)

    # 1. Torso + Waist + Backpack
    bm_t = bmesh.new()
    uv_t = bm_t.loops.layers.uv.new("UVMap")
    add_box(bm_t, uv_t, (0.38, 0.26, 0.18), (0.0, 0.0, 0.90), mat_index=2, bevel_width=0.025)
    add_box(bm_t, uv_t, (0.40, 0.28, 0.07), (0.0, 0.0, 0.93), mat_index=1, bevel_width=0.01)
    add_box(bm_t, uv_t, (0.44, 0.30, 0.44), (0.0, 0.0, 1.20), mat_index=0, bevel_width=0.04)
    add_box(bm_t, uv_t, (0.36, 0.33, 0.28), (0.0, 0.02, 1.24), mat_index=1, bevel_width=0.025)
    # Chest SOS telemetry pad (dim red-amber)
    add_box(bm_t, uv_t, (0.18, 0.05, 0.12), (0.0, 0.18, 1.26), mat_index=2, bevel_width=0.008)
    add_box(bm_t, uv_t, (0.10, 0.02, 0.03), (0.0, 0.205, 1.28), mat_index=4)
    add_cylinder(bm_t, uv_t, 0.16, 0.14, 0.08, (0.0, 0.0, 1.44), (0.0, 0.0, 0.0), 12, mat_index=2)
    # Backpack behind torso (-Y Blender -> +Z Godot)
    add_box(bm_t, uv_t, (0.34, 0.20, 0.44), (0.0, -0.23, 1.21), mat_index=0, bevel_width=0.03)
    add_box(bm_t, uv_t, (0.36, 0.14, 0.14), (0.0, -0.25, 1.33), mat_index=1, bevel_width=0.02)
    for ox in (-0.09, 0.09):
        add_cylinder(bm_t, uv_t, 0.06, 0.06, 0.38, (ox, -0.32, 1.19), (0.0, 0.0, 0.0), 10, mat_index=2)
    add_cylinder(bm_t, uv_t, 0.010, 0.006, 0.26, (-0.13, -0.24, 1.54), (math.radians(-10), 0.0, 0.0), 6, mat_index=2)
    build_part_mesh("SurvivorTorso", bm_t, mats, (0.0, 0.0, 0.0), (0.0, 0.0, 0.0), pose_pivot)

    # 2. Helmet slumped sideways & back against rock
    bm_h = bmesh.new()
    uv_h = bm_h.loops.layers.uv.new("UVMap")
    add_sphere(bm_h, uv_h, 0.185, (0.96, 1.04, 0.98), (0.0, 0.0, 0.14), mat_index=0, subdivisions=2)
    add_box(bm_h, uv_h, (0.09, 0.24, 0.08), (0.0, -0.02, 0.30), mat_index=1, bevel_width=0.015)
    for ex in (-0.17, 0.17):
        add_cylinder(bm_h, uv_h, 0.06, 0.06, 0.05, (ex, 0.0, 0.14), (0.0, math.pi * 0.5, 0.0), 10, mat_index=1)
    add_box(bm_h, uv_h, (0.26, 0.10, 0.16), (0.0, 0.13, 0.14), mat_index=2, bevel_width=0.015)
    add_sphere(bm_h, uv_h, 0.14, (0.92, 0.72, 0.58), (0.0, 0.10, 0.14), mat_index=3, subdivisions=2)
    add_box(bm_h, uv_h, (0.14, 0.08, 0.07), (0.0, 0.16, 0.04), mat_index=2, bevel_width=0.01)
    build_part_mesh("SurvivorHelmet", bm_h, mats, (0.0, 0.02, 1.46), (math.radians(-16), math.radians(16), math.radians(-10)), pose_pivot)

    # 3. Arms resting limply down beside hips / lap
    arm_poses = (
        ("SurvivorArmLeft", -1.0, (math.radians(8), math.radians(14), math.radians(-10))),
        ("SurvivorArmRight", 1.0, (math.radians(6), math.radians(-12), math.radians(10))),
    )
    for side_name, sx, a_rot in arm_poses:
        bm_a = bmesh.new()
        uv_a = bm_a.loops.layers.uv.new("UVMap")
        add_sphere(bm_a, uv_a, 0.095, (1.0, 1.0, 0.9), (0.0, 0.0, -0.01), mat_index=1, subdivisions=1)
        add_cylinder(bm_a, uv_a, 0.072, 0.064, 0.28, (sx * 0.02, 0.0, -0.15), (0.0, 0.0, 0.0), 8, mat_index=0)
        add_cylinder(bm_a, uv_a, 0.068, 0.068, 0.06, (sx * 0.02, 0.0, -0.28), (0.0, 0.0, 0.0), 8, mat_index=2)
        add_cylinder(bm_a, uv_a, 0.062, 0.052, 0.24, (sx * 0.01, 0.07, -0.40), (math.radians(26), 0.0, 0.0), 8, mat_index=0)
        add_box(bm_a, uv_a, (0.085, 0.095, 0.12), (sx * 0.01, 0.14, -0.52), mat_index=2, bevel_width=0.015)
        build_part_mesh(side_name, bm_a, mats, (sx * 0.275, 0.0, 1.35), a_rot, pose_pivot)

    # 4. Legs resting cleanly down onto ground (world slope ~84 deg, zero floating heels)
    leg_poses = (
        ("SurvivorLegLeft", -1.0, (math.radians(56), math.radians(-8), math.radians(10))),
        ("SurvivorLegRight", 1.0, (math.radians(54), math.radians(10), math.radians(-12))),
    )
    for side_name, sx, l_rot in leg_poses:
        bm_l = bmesh.new()
        uv_l = bm_l.loops.layers.uv.new("UVMap")
        add_cylinder(bm_l, uv_l, 0.095, 0.082, 0.36, (0.0, 0.0, -0.18), (0.0, 0.0, 0.0), 8, mat_index=0)
        add_box(bm_l, uv_l, (0.11, 0.11, 0.10), (0.0, 0.04, -0.37), mat_index=1, bevel_width=0.015)
        add_cylinder(bm_l, uv_l, 0.080, 0.070, 0.34, (0.0, 0.0, -0.55), (0.0, 0.0, 0.0), 8, mat_index=0)
        add_box(bm_l, uv_l, (0.14, 0.24, 0.14), (0.0, 0.04, -0.77), mat_index=2, bevel_width=0.02)
        build_part_mesh(side_name, bm_l, mats, (sx * 0.115, 0.0, 0.84), l_rot, pose_pivot)

    _auto_ground_object_tree(root)
    _attach_bounds_collider(root, "Survivor", (0.10, 0.10, 0.04))
    return root


def _attach_bounds_collider(
    root: bpy.types.Object,
    name_prefix: str,
    shrink_xyz: tuple[float, float, float] = (0.10, 0.10, 0.04),
) -> None:
    """Create a -convcolonly box aligned strictly to the real body mesh bounds in root space."""
    bpy.context.view_layer.update()
    inv_root = root.matrix_world.inverted()
    bmin = [9999.0, 9999.0, 9999.0]
    bmax = [-9999.0, -9999.0, -9999.0]
    stack = [root]
    while stack:
        obj = stack.pop()
        if obj.type == "MESH" and not obj.name.endswith("-convcolonly"):
            to_root = inv_root @ obj.matrix_world
            for v in obj.data.vertices:
                p = to_root @ v.co
                for i in range(3):
                    if p[i] < bmin[i]:
                        bmin[i] = p[i]
                    if p[i] > bmax[i]:
                        bmax[i] = p[i]
        for c in obj.children:
            stack.append(c)

    if bmin[0] > 9000.0:
        return
    cx = (bmin[0] + bmax[0]) * 0.5
    cy = (bmin[1] + bmax[1]) * 0.5
    cz = (bmin[2] + bmax[2]) * 0.5
    sx = max(0.32, (bmax[0] - bmin[0]) - shrink_xyz[0])
    sy = max(0.32, (bmax[1] - bmin[1]) - shrink_xyz[1])
    sz = max(0.24, (bmax[2] - bmin[2]) - shrink_xyz[2])
    print(f"  collider {name_prefix}: center=({cx:.3f}, {cy:.3f}, {cz:.3f}) size=({sx:.3f}, {sy:.3f}, {sz:.3f})")

    c_bm = bmesh.new()
    bmesh.ops.create_cube(c_bm, size=1.0)
    for v in c_bm.verts:
        v.co = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((sx, sy, sz, 1.0)) @ v.co
    c_mesh = bpy.data.meshes.new(f"{name_prefix}_ColMesh")
    c_bm.to_mesh(c_mesh)
    c_bm.free()
    col_obj = bpy.data.objects.new(f"{name_prefix}-convcolonly", c_mesh)
    col_obj.parent = root
    bpy.context.scene.collection.objects.link(col_obj)


def _build_jointed_limb(
    prefix: str,
    mats: list[bpy.types.Material],
    hip_loc: tuple[float, float, float],
    upper_rot: tuple[float, float, float],
    lower_rot: tuple[float, float, float],
    sx: float,
    is_leg: bool,
    parent: bpy.types.Object,
) -> None:
    """Build an articulated upper/lower limb chain so knees and elbows bend naturally."""
    bm_u = bmesh.new()
    uv_u = bm_u.loops.layers.uv.new("UVMap")
    if is_leg:
        add_cylinder(bm_u, uv_u, 0.095, 0.082, 0.36, (0.0, 0.0, -0.18), (0.0, 0.0, 0.0), 8, mat_index=0)
        add_box(bm_u, uv_u, (0.11, 0.11, 0.10), (0.0, 0.03, -0.36), mat_index=1, bevel_width=0.015)
        joint_z = -0.37
    else:
        add_sphere(bm_u, uv_u, 0.095, (1.0, 1.0, 0.9), (0.0, 0.0, -0.01), mat_index=1, subdivisions=1)
        add_cylinder(bm_u, uv_u, 0.072, 0.064, 0.28, (sx * 0.01, 0.0, -0.15), (0.0, 0.0, 0.0), 8, mat_index=0)
        add_cylinder(bm_u, uv_u, 0.068, 0.068, 0.06, (sx * 0.01, 0.0, -0.28), (0.0, 0.0, 0.0), 8, mat_index=2)
        joint_z = -0.29
    upper_obj = build_part_mesh(prefix + "Upper", bm_u, mats, hip_loc, upper_rot, parent)

    bm_l = bmesh.new()
    uv_l = bm_l.loops.layers.uv.new("UVMap")
    if is_leg:
        add_cylinder(bm_l, uv_l, 0.080, 0.070, 0.34, (0.0, 0.0, -0.17), (0.0, 0.0, 0.0), 8, mat_index=0)
        add_box(bm_l, uv_l, (0.14, 0.24, 0.14), (0.0, 0.05, -0.39), mat_index=2, bevel_width=0.02)
    else:
        add_cylinder(bm_l, uv_l, 0.062, 0.052, 0.24, (0.0, 0.0, -0.12), (0.0, 0.0, 0.0), 8, mat_index=0)
        add_box(bm_l, uv_l, (0.085, 0.095, 0.12), (0.0, 0.01, -0.25), mat_index=2, bevel_width=0.015)
    build_part_mesh(prefix + "Lower", bm_l, mats, (0.0, 0.0, joint_z), lower_rot, upper_obj)


def _build_lying_torso_and_helmet(
    root: bpy.types.Object,
    mats: list[bpy.types.Material],
    tilt_y_deg: float,
    helmet_rot_deg: tuple[float, float, float],
) -> bpy.types.Object:
    """Shared flat face-down pivot, torso/backpack, and helmet for lying survivor variations."""
    pose_pivot = bpy.data.objects.new("LyingPose", None)
    pose_pivot.parent = root
    pose_pivot.rotation_mode = "YXZ"
    pose_pivot.location = (0.0, 0.35, 0.24)
    pose_pivot.rotation_euler = (math.radians(-89.0), math.radians(tilt_y_deg), 0.0)
    bpy.context.scene.collection.objects.link(pose_pivot)

    bm_t = bmesh.new()
    uv_t = bm_t.loops.layers.uv.new("UVMap")
    add_box(bm_t, uv_t, (0.38, 0.26, 0.18), (0.0, 0.0, 0.90), mat_index=2, bevel_width=0.025)
    add_box(bm_t, uv_t, (0.40, 0.28, 0.07), (0.0, 0.0, 0.93), mat_index=1, bevel_width=0.01)
    add_box(bm_t, uv_t, (0.44, 0.30, 0.44), (0.0, 0.0, 1.20), mat_index=0, bevel_width=0.04)
    add_box(bm_t, uv_t, (0.36, 0.33, 0.28), (0.0, 0.02, 1.24), mat_index=1, bevel_width=0.025)
    add_box(bm_t, uv_t, (0.18, 0.05, 0.12), (0.0, 0.18, 1.26), mat_index=2, bevel_width=0.008)
    add_box(bm_t, uv_t, (0.10, 0.02, 0.03), (0.0, 0.205, 1.28), mat_index=4)
    add_cylinder(bm_t, uv_t, 0.16, 0.14, 0.08, (0.0, 0.0, 1.44), (0.0, 0.0, 0.0), 12, mat_index=2)
    add_box(bm_t, uv_t, (0.34, 0.20, 0.44), (0.0, -0.23, 1.21), mat_index=0, bevel_width=0.03)
    add_box(bm_t, uv_t, (0.36, 0.14, 0.14), (0.0, -0.25, 1.33), mat_index=1, bevel_width=0.02)
    add_box(bm_t, uv_t, (0.12, 0.03, 0.04), (0.0, -0.335, 1.34), mat_index=4)
    for ox in (-0.09, 0.09):
        add_cylinder(bm_t, uv_t, 0.06, 0.06, 0.38, (ox, -0.32, 1.19), (0.0, 0.0, 0.0), 10, mat_index=2)
    add_cylinder(bm_t, uv_t, 0.010, 0.006, 0.26, (-0.13, -0.24, 1.54), (math.radians(-10), 0.0, 0.0), 6, mat_index=2)
    build_part_mesh("SurvivorLyingTorso", bm_t, mats, (0.0, 0.0, 0.0), (0.0, 0.0, 0.0), pose_pivot)

    bm_h = bmesh.new()
    uv_h = bm_h.loops.layers.uv.new("UVMap")
    add_sphere(bm_h, uv_h, 0.185, (0.96, 1.04, 0.98), (0.0, 0.0, 0.14), mat_index=0, subdivisions=2)
    add_box(bm_h, uv_h, (0.09, 0.24, 0.08), (0.0, -0.02, 0.30), mat_index=1, bevel_width=0.015)
    for ex in (-0.17, 0.17):
        add_cylinder(bm_h, uv_h, 0.06, 0.06, 0.05, (ex, 0.0, 0.14), (0.0, math.pi * 0.5, 0.0), 10, mat_index=1)
    add_box(bm_h, uv_h, (0.26, 0.10, 0.16), (0.0, 0.13, 0.14), mat_index=2, bevel_width=0.015)
    add_sphere(bm_h, uv_h, 0.14, (0.92, 0.72, 0.58), (0.0, 0.10, 0.14), mat_index=3, subdivisions=2)
    add_box(bm_h, uv_h, (0.14, 0.08, 0.07), (0.0, 0.16, 0.04), mat_index=2, bevel_width=0.01)
    h_rot = tuple(math.radians(a) for a in helmet_rot_deg)
    build_part_mesh("SurvivorLyingHelmet", bm_h, mats, (0.0, 0.02, 1.46), h_rot, pose_pivot)
    return pose_pivot


def _attach_lying_collider(root: bpy.types.Object) -> None:
    _attach_bounds_collider(root, "SurvivorLying", (0.16, 0.16, 0.06))


def build_lying_proned(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Lying Variation 1: flat face-down prone sprawl with legs spread in an inverted V and arms bent beside ribs."""
    root = bpy.data.objects.new("SurvivorLyingRoot", None)
    bpy.context.scene.collection.objects.link(root)
    pose_pivot = _build_lying_torso_and_helmet(root, mats, 2.0, (-10.0, 14.0, -6.0))

    _build_jointed_limb(
        "SurvivorLyingArmLeft", mats, (-0.275, 0.02, 1.34),
        (math.radians(-3), math.radians(38), 0.0),
        (math.radians(5), math.radians(-22), 0.0),
        -1.0, False, pose_pivot,
    )
    _build_jointed_limb(
        "SurvivorLyingArmRight", mats, (0.275, 0.02, 1.34),
        (math.radians(-3), math.radians(-38), 0.0),
        (math.radians(5), math.radians(22), 0.0),
        1.0, False, pose_pivot,
    )
    _build_jointed_limb(
        "SurvivorLyingLegLeft", mats, (-0.125, 0.01, 0.84),
        (math.radians(-2), math.radians(15), 0.0),
        (math.radians(-5), math.radians(-4), 0.0),
        -1.0, True, pose_pivot,
    )
    _build_jointed_limb(
        "SurvivorLyingLegRight", mats, (0.125, 0.01, 0.84),
        (math.radians(-2), math.radians(-15), 0.0),
        (math.radians(-5), math.radians(4), 0.0),
        1.0, True, pose_pivot,
    )
    _auto_ground_object_tree(root)
    _attach_lying_collider(root)
    return root


def build_lying_survivor(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Lying Variation 2: asymmetric collapsed sprawl with head sideways, one arm extended ahead, one bent up."""
    root = bpy.data.objects.new("SurvivorLyingSprawlRoot", None)
    bpy.context.scene.collection.objects.link(root)
    pose_pivot = _build_lying_torso_and_helmet(root, mats, -6.0, (-6.0, 54.0, -14.0))

    _build_jointed_limb(
        "SurvivorLyingArmLeft", mats, (-0.275, 0.02, 1.34),
        (math.radians(-6), math.radians(56), 0.0),
        (math.radians(8), math.radians(18), 0.0),
        -1.0, False, pose_pivot,
    )
    _build_jointed_limb(
        "SurvivorLyingArmRight", mats, (0.275, 0.02, 1.34),
        (math.radians(-6), math.radians(-110), 0.0),
        (math.radians(8), math.radians(-42), 0.0),
        1.0, False, pose_pivot,
    )
    _build_jointed_limb(
        "SurvivorLyingLegLeft", mats, (-0.125, 0.01, 0.84),
        (math.radians(-2), math.radians(16), 0.0),
        (math.radians(-10), math.radians(-12), 0.0),
        -1.0, True, pose_pivot,
    )
    _build_jointed_limb(
        "SurvivorLyingLegRight", mats, (0.125, 0.01, 0.84),
        (math.radians(-4), math.radians(-26), 0.0),
        (math.radians(-14), math.radians(16), 0.0),
        1.0, True, pose_pivot,
    )
    _auto_ground_object_tree(root)
    _attach_lying_collider(root)
    return root


def export_glb(root: bpy.types.Object, filepath: str) -> None:
    bpy.ops.object.select_all(action="DESELECT")

    def select_recursive(o: bpy.types.Object) -> None:
        o.select_set(True)
        for c in o.children:
            select_recursive(c)

    select_recursive(root)
    bpy.context.view_layer.objects.active = root
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
    )


def main() -> None:
    os.makedirs(MODELS_DIR, exist_ok=True)
    clear_scene()
    tex = generate_scientist_textures()

    mats = [
        make_pbr_material("Mat_SurvivorFabric", tex["fabric"], metallic=0.05),
        make_pbr_material("Mat_SurvivorTeal", tex["teal_armor"], metallic=0.20),
        make_pbr_material("Mat_SurvivorDark", tex["dark"], metallic=0.30),
        make_emissive_material("Mat_SurvivorDimVisor", (0.90, 0.45, 0.14, 1.0), strength=0.45),
        make_emissive_material("Mat_SurvivorSOS", (1.0, 0.26, 0.10, 1.0), strength=2.2),
    ]

    survivor = build_downed_survivor(mats)
    glb_path = os.path.join(MODELS_DIR, "char_survivor_scientist.glb")
    export_glb(survivor, glb_path)
    print(f"Exported: {glb_path}")

    clear_scene()
    tex_lying1 = generate_scientist_textures()
    mats_lying1 = [
        make_pbr_material("Mat_SurvivorFabric", tex_lying1["fabric"], metallic=0.05),
        make_pbr_material("Mat_SurvivorTeal", tex_lying1["teal_armor"], metallic=0.20),
        make_pbr_material("Mat_SurvivorDark", tex_lying1["dark"], metallic=0.30),
        make_emissive_material("Mat_SurvivorDimVisor", (0.90, 0.45, 0.14, 1.0), strength=0.45),
        make_emissive_material("Mat_SurvivorSOS", (1.0, 0.26, 0.10, 1.0), strength=2.2),
    ]
    lying1 = build_lying_proned(mats_lying1)
    lying1_glb = os.path.join(MODELS_DIR, "char_survivor_lying.glb")
    export_glb(lying1, lying1_glb)
    print(f"Exported: {lying1_glb}")

    clear_scene()
    tex_lying2 = generate_scientist_textures()
    mats_lying2 = [
        make_pbr_material("Mat_SurvivorFabric", tex_lying2["fabric"], metallic=0.05),
        make_pbr_material("Mat_SurvivorTeal", tex_lying2["teal_armor"], metallic=0.20),
        make_pbr_material("Mat_SurvivorDark", tex_lying2["dark"], metallic=0.30),
        make_emissive_material("Mat_SurvivorDimVisor", (0.90, 0.45, 0.14, 1.0), strength=0.45),
        make_emissive_material("Mat_SurvivorSOS", (1.0, 0.26, 0.10, 1.0), strength=2.2),
    ]
    lying2 = build_lying_survivor(mats_lying2)
    lying2_glb = os.path.join(MODELS_DIR, "char_survivor_lying_2.glb")
    export_glb(lying2, lying2_glb)
    print(f"Exported: {lying2_glb}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
