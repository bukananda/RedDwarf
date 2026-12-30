"""Retro-gritty SAR Astronaut character generator for Ekspedisi Katai Merah.

Builds a multi-part astronaut (Torso+Backpack, Helmet+Visor, ArmLeft, ArmRight, LegLeft, LegRight)
with pivot origins at the neck, shoulders, and hips so Godot can animate helmet pitch and
procedural walking/sprinting limb swing cleanly without complex skeletal rigging.

Orientation:
  - +Y in Blender -> -Z in Godot (player forward direction: visor, chest, toes face +Y)
  - -Y in Blender -> +Z in Godot (backpack sits on -Y)
  - +Z in Blender -> +Y in Godot (height = ~1.78m, matching 1.8m CharacterBody3D capsule)

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_astronaut.py
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "astronaut.blend")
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


def generate_suit_textures() -> dict[str, dict[str, bpy.types.Image]]:
    sz = 128

    # 1. Quilted dirty off-white spacesuit fabric
    f_alb, f_rgh, f_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            quilt = abs(math.sin(v * math.pi * 8.0)) * 0.4 + abs(math.sin(u * math.pi * 4.0)) * 0.15
            grime = tile_fbm(u, v, 8, 3, 1103)
            h = clamp01(0.45 + quilt * 0.4 + grime * 0.15)
            f_hgt[y * sz + x] = h
            tone = (0.58 + quilt * 0.18) * (0.72 + grime * 0.34)
            i = (y * sz + x) * 4
            f_alb[i] = clamp01(tone * 0.96)
            f_alb[i + 1] = clamp01(tone * 0.93)
            f_alb[i + 2] = clamp01(tone * 0.88)
            f_alb[i + 3] = 1.0
            rv = clamp01(0.92 - quilt * 0.18)
            f_rgh[i] = f_rgh[i + 1] = f_rgh[i + 2] = rv
            f_rgh[i + 3] = 1.0

    # 2. Scuffed SAR Rescue-Orange Armor Plates
    a_alb, a_rgh, a_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            wear = tile_fbm(u, v, 8, 3, 1129)
            scratch = 1.0 if tile_fbm(u * 2.0, v, 14, 2, 1151) > 0.77 else 0.0
            a_hgt[y * sz + x] = clamp01(0.6 + scratch * 0.15 + wear * 0.2)
            if scratch > 0.5:
                cr, cg, cb = 0.45, 0.46, 0.48
            else:
                cr, cg, cb = 0.86, 0.31, 0.07
            dirt = 0.72 + wear * 0.36
            i = (y * sz + x) * 4
            a_alb[i] = clamp01(cr * dirt)
            a_alb[i + 1] = clamp01(cg * dirt)
            a_alb[i + 2] = clamp01(cb * dirt)
            a_alb[i + 3] = 1.0
            rv = clamp01(0.65 - scratch * 0.35)
            a_rgh[i] = a_rgh[i + 1] = a_rgh[i + 2] = rv
            a_rgh[i + 3] = 1.0

    # 3. Dark Charcoal Rubber/Joints/Boots
    d_alb, d_rgh, d_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            rib = 1.0 if (int(v * 20) % 2 == 0) else 0.0
            grit = tile_fbm(u, v, 10, 3, 1181)
            d_hgt[y * sz + x] = clamp01(0.4 + rib * 0.3 + grit * 0.2)
            base = (0.10 + rib * 0.04) * (0.75 + grit * 0.35)
            i = (y * sz + x) * 4
            d_alb[i] = base
            d_alb[i + 1] = base * 1.02
            d_alb[i + 2] = base * 1.08
            d_alb[i + 3] = 1.0
            rv = clamp01(0.84 - rib * 0.15)
            d_rgh[i] = d_rgh[i + 1] = d_rgh[i + 2] = rv
            d_rgh[i + 3] = 1.0

    return {
        "fabric": {
            "albedo": save_rgba_png("suit_fabric_albedo", sz, f_alb, "sRGB"),
            "normal": save_rgba_png("suit_fabric_normal", sz, heightmap_to_normal_rgba(f_hgt, sz, 2.5), "Non-Color"),
            "rough": save_rgba_png("suit_fabric_rough", sz, f_rgh, "Non-Color"),
        },
        "armor": {
            "albedo": save_rgba_png("suit_armor_albedo", sz, a_alb, "sRGB"),
            "normal": save_rgba_png("suit_armor_normal", sz, heightmap_to_normal_rgba(a_hgt, sz, 2.6), "Non-Color"),
            "rough": save_rgba_png("suit_armor_rough", sz, a_rgh, "Non-Color"),
        },
        "dark": {
            "albedo": save_rgba_png("suit_dark_albedo", sz, d_alb, "sRGB"),
            "normal": save_rgba_png("suit_dark_normal", sz, heightmap_to_normal_rgba(d_hgt, sz, 2.8), "Non-Color"),
            "rough": save_rgba_png("suit_dark_rough", sz, d_rgh, "Non-Color"),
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
        bsdf.inputs["Roughness"].default_value = 0.12
        bsdf.inputs["Metallic"].default_value = 0.3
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


def finalize_part(
    name: str,
    bm: bmesh.types.BMesh,
    mats: list[bpy.types.Material],
    location: tuple[float, float, float],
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
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    return obj


def build_astronaut(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Material indices: 0=fabric, 1=armor(orange), 2=dark, 3=visor(cyan), 4=status_green."""
    root = bpy.data.objects.new("AstronautRoot", None)
    bpy.context.scene.collection.objects.link(root)

    # 1. Torso + Waist Harness (origin at ground Z = 0; back left clean for equippable backpacks)
    bm_t = bmesh.new()
    uv_t = bm_t.loops.layers.uv.new("UVMap")
    add_box(bm_t, uv_t, (0.38, 0.26, 0.18), (0.0, 0.0, 0.90), mat_index=2, bevel_width=0.025)
    add_box(bm_t, uv_t, (0.40, 0.28, 0.07), (0.0, 0.0, 0.93), mat_index=1, bevel_width=0.01)
    add_box(bm_t, uv_t, (0.44, 0.30, 0.44), (0.0, 0.0, 1.20), mat_index=0, bevel_width=0.04)
    add_box(bm_t, uv_t, (0.36, 0.33, 0.28), (0.0, 0.02, 1.24), mat_index=1, bevel_width=0.025)
    add_box(bm_t, uv_t, (0.18, 0.05, 0.12), (0.0, 0.18, 1.26), mat_index=2, bevel_width=0.008)
    add_box(bm_t, uv_t, (0.10, 0.02, 0.03), (0.0, 0.205, 1.28), mat_index=3)
    add_cylinder(bm_t, uv_t, 0.16, 0.14, 0.08, (0.0, 0.0, 1.44), (0.0, 0.0, 0.0), 12, mat_index=2)
    # Subtle rear spine seam plate without built-in PLSS pack
    add_box(bm_t, uv_t, (0.22, 0.03, 0.30), (0.0, -0.155, 1.20), mat_index=2, bevel_width=0.008)
    finalize_part("Torso", bm_t, mats, (0.0, 0.0, 0.0), root)

    # 2. Helmet + Visor (pivot at neck base Z = 1.46, facing +Y forward)
    bm_h = bmesh.new()
    uv_h = bm_h.loops.layers.uv.new("UVMap")
    add_sphere(bm_h, uv_h, 0.185, (0.96, 1.04, 0.98), (0.0, 0.0, 0.14), mat_index=0, subdivisions=2)
    add_box(bm_h, uv_h, (0.09, 0.24, 0.08), (0.0, -0.02, 0.30), mat_index=1, bevel_width=0.015)
    for ex in (-0.17, 0.17):
        add_cylinder(bm_h, uv_h, 0.06, 0.06, 0.05, (ex, 0.0, 0.14), (0.0, math.pi * 0.5, 0.0), 10, mat_index=1)
    add_box(bm_h, uv_h, (0.26, 0.10, 0.16), (0.0, 0.13, 0.14), mat_index=2, bevel_width=0.015)
    add_sphere(bm_h, uv_h, 0.14, (0.92, 0.72, 0.58), (0.0, 0.10, 0.14), mat_index=3, subdivisions=2)
    add_box(bm_h, uv_h, (0.14, 0.08, 0.07), (0.0, 0.16, 0.04), mat_index=2, bevel_width=0.01)
    finalize_part("Helmet", bm_h, mats, (0.0, 0.0, 1.46), root)

    # 3. Left & Right Arms (pivot at shoulder joints (±0.275, 0.0, 1.35))
    for side_name, sx in (("ArmLeft", -1.0), ("ArmRight", 1.0)):
        bm_a = bmesh.new()
        uv_a = bm_a.loops.layers.uv.new("UVMap")
        add_sphere(bm_a, uv_a, 0.095, (1.0, 1.0, 0.9), (0.0, 0.0, -0.01), mat_index=1, subdivisions=1)
        add_cylinder(bm_a, uv_a, 0.072, 0.064, 0.28, (sx * 0.02, 0.0, -0.15), (0.0, 0.0, 0.0), 8, mat_index=0)
        add_cylinder(bm_a, uv_a, 0.068, 0.068, 0.06, (sx * 0.02, 0.0, -0.28), (0.0, 0.0, 0.0), 8, mat_index=2)
        add_cylinder(bm_a, uv_a, 0.062, 0.052, 0.24, (sx * 0.02, 0.02, -0.41), (math.radians(-8), 0.0, 0.0), 8, mat_index=0)
        add_box(bm_a, uv_a, (0.085, 0.095, 0.12), (sx * 0.02, 0.04, -0.56), mat_index=2, bevel_width=0.015)
        finalize_part(side_name, bm_a, mats, (sx * 0.275, 0.0, 1.35), root)

    # 4. Left & Right Legs + Heavy Boots (pivot at hips (±0.115, 0.0, 0.84))
    for side_name, sx in (("LegLeft", -1.0), ("LegRight", 1.0)):
        bm_l = bmesh.new()
        uv_l = bm_l.loops.layers.uv.new("UVMap")
        add_cylinder(bm_l, uv_l, 0.095, 0.082, 0.36, (0.0, 0.0, -0.18), (0.0, 0.0, 0.0), 8, mat_index=0)
        add_box(bm_l, uv_l, (0.11, 0.11, 0.10), (0.0, 0.04, -0.37), mat_index=1, bevel_width=0.015)
        add_cylinder(bm_l, uv_l, 0.080, 0.070, 0.34, (0.0, 0.0, -0.55), (0.0, 0.0, 0.0), 8, mat_index=0)
        add_box(bm_l, uv_l, (0.14, 0.24, 0.14), (0.0, 0.04, -0.77), mat_index=2, bevel_width=0.02)
        finalize_part(side_name, bm_l, mats, (sx * 0.115, 0.0, 0.84), root)

    return root


def export_glb(root: bpy.types.Object, filepath: str) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    for child in root.children:
        child.select_set(True)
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
    tex = generate_suit_textures()

    mats = [
        make_pbr_material("Mat_SuitFabric", tex["fabric"], metallic=0.05),
        make_pbr_material("Mat_SuitOrange", tex["armor"], metallic=0.20),
        make_pbr_material("Mat_SuitDark", tex["dark"], metallic=0.30),
        make_emissive_material("Mat_AstronautVisor", (0.14, 0.88, 0.96, 1.0), strength=1.4),
        make_emissive_material("Mat_BackpackStatus", (0.18, 0.95, 0.45, 1.0), strength=1.8),
    ]

    astronaut = build_astronaut(mats)
    glb_path = os.path.join(MODELS_DIR, "char_astronaut.glb")
    export_glb(astronaut, glb_path)
    print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
