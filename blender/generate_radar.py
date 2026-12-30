"""Retro-gritty Handheld SAR Bio-Radar Tracker generator for Ekspedisi Katai Merah.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_radar.py

Generates:
    - 128x128 Closest-ready rugged casing & grip textures in assets/textures/
    - Editable Blender file: blender/radar.blend
    - Game-ready GLB: assets/models/prop_radar.glb
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "radar.blend")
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

    # 1. Rugged SAR Field Olive-Slate Polymer Body
    alb_b, rgh_b, hgt_b = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # 2. Dark Gunmetal Rubberized Grip & Antenna Trim
    alb_m, rgh_m, hgt_m = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4

            grime = tile_fbm(u, v, 8, 3, 641)
            scratch = 1.0 if tile_fbm(u * 2.2, v * 0.9, 16, 2, 653) > 0.75 else 0.0
            seam = (u < 0.06 or u > 0.94 or v < 0.06 or v > 0.94)
            vent = (0.20 < u < 0.80) and (0.14 < v < 0.24) and (int(u * 30) % 2 == 0)

            hb = clamp01(0.60 - (0.30 if (seam or vent) else 0.0) + scratch * 0.14)
            hgt_b[y * sz + x] = hb
            if scratch > 0.5:
                cr, cg, cb = 0.50, 0.52, 0.55
            else:
                cr, cg, cb = 0.26, 0.30, 0.24  # Olive-grey tactical field tracker

            shade = lerp(0.75, 1.08, grime) * (0.65 if (seam or vent) else 1.0)
            alb_b[idx] = clamp01(cr * shade)
            alb_b[idx + 1] = clamp01(cg * shade)
            alb_b[idx + 2] = clamp01(cb * shade)
            alb_b[idx + 3] = 1.0
            rb = clamp01(0.52 + (1.0 - grime) * 0.22 - scratch * 0.18)
            rgh_b[idx] = rgh_b[idx + 1] = rgh_b[idx + 2] = rb
            rgh_b[idx + 3] = 1.0

            knurl = 1.0 if ((int(u * 28) + int(v * 28)) % 2 == 0) else 0.62
            hm = clamp01(0.45 + 0.32 * knurl + scratch * 0.12)
            hgt_m[y * sz + x] = hm
            mv = lerp(0.10, 0.18, grime) * knurl + scratch * 0.10
            alb_m[idx] = clamp01(mv * 0.96)
            alb_m[idx + 1] = clamp01(mv * 0.99)
            alb_m[idx + 2] = clamp01(mv * 1.04)
            alb_m[idx + 3] = 1.0
            rm = clamp01(0.62 - scratch * 0.20)
            rgh_m[idx] = rgh_m[idx + 1] = rgh_m[idx + 2] = rm
            rgh_m[idx + 3] = 1.0

    return {
        "body": {
            "albedo": save_rgba_png("radar_body_albedo", sz, alb_b, "sRGB"),
            "rough": save_rgba_png("radar_body_rough", sz, rgh_b, "Non-Color"),
            "normal": save_rgba_png("radar_body_normal", sz, heightmap_to_normal_rgba(hgt_b, sz, 3.0), "Non-Color"),
        },
        "trim": {
            "albedo": save_rgba_png("radar_trim_albedo", sz, alb_m, "sRGB"),
            "rough": save_rgba_png("radar_trim_rough", sz, rgh_m, "Non-Color"),
            "normal": save_rgba_png("radar_trim_normal", sz, heightmap_to_normal_rgba(hgt_m, sz, 3.2), "Non-Color"),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image], metallic: float = 0.28) -> bpy.types.Material:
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
        bsdf.inputs["Roughness"].default_value = 0.16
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
                    lp[uv_layer].uv = (p.x * 4.0 + 0.5, p.y * 4.0 + 0.5)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 4.0 + 0.5, p.z * 4.0 + 0.5)
                else:
                    lp[uv_layer].uv = (p.x * 4.0 + 0.5, p.z * 4.0 + 0.5)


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
                lp[uv_layer].uv = (p.x * 4.0 + 0.5, p.z * 4.0 + 0.5)


def add_screen_quad(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    width: float,
    height: float,
    y_pos: float,
    z_center: float,
    mat_index: int,
) -> None:
    """Dedicated quad facing -Y Blender (+Z Godot toward player) with exact 0..1 screen UVs."""
    hw = width * 0.5
    hh = height * 0.5
    v_bl = bm.verts.new((-hw, y_pos, z_center - hh))
    v_br = bm.verts.new((hw, y_pos, z_center - hh))
    v_tr = bm.verts.new((hw, y_pos, z_center + hh))
    v_tl = bm.verts.new((-hw, y_pos, z_center + hh))
    # Winding facing -Y Blender (+Z Godot)
    f = bm.faces.new((v_bl, v_br, v_tr, v_tl))
    f.material_index = mat_index
    f.smooth = False
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for lp, uv in zip(f.loops, uvs):
        lp[uv_layer].uv = uv


def build_radar(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Build handheld SAR Bio-Radar (~0.16 x 0.055 x 0.22 m), screen facing -Y (Godot +Z).

    Material indices:
      0 = Rugged olive-slate body
      1 = Gunmetal grip, bumpers & antenna
      2 = Live radar CRT screen (assigned SubViewport ViewportTexture in Godot)
      3 = Amber/green signal LED + SAR accent
    """
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Main Upper Display Casing (Z = -0.025 .. +0.105)
    add_box(bm, uv_layer, (0.156, 0.044, 0.132), (0.0, 0.0, 0.040), mat_index=0, bevel_width=0.006)
    # Protective side rubber bumper guards
    for sx in (-0.080, 0.080):
        add_box(bm, uv_layer, (0.014, 0.052, 0.118), (sx, 0.0, 0.040), mat_index=1, bevel_width=0.003)

    # Raised Screen Hood / Bezel Perimeter framing the live CRT quad
    add_box(bm, uv_layer, (0.134, 0.014, 0.012), (0.0, -0.025, 0.098), mat_index=1)
    add_box(bm, uv_layer, (0.134, 0.014, 0.012), (0.0, -0.025, -0.014), mat_index=1)
    for bx in (-0.062, 0.062):
        add_box(bm, uv_layer, (0.012, 0.014, 0.108), (bx, -0.025, 0.042), mat_index=1)

    # 2. Ergonomic Lower Handle Grip & Control Buttons (Z = -0.108 .. -0.024)
    add_box(bm, uv_layer, (0.054, 0.036, 0.086), (0.0, 0.002, -0.066), mat_index=1, bevel_width=0.006)
    add_box(bm, uv_layer, (0.064, 0.042, 0.018), (0.0, 0.002, -0.104), mat_index=0, bevel_width=0.004)
    # Tactile range/scan buttons under bezel
    for bx in (-0.024, 0.024):
        add_box(bm, uv_layer, (0.018, 0.012, 0.012), (bx, -0.024, -0.020), mat_index=3)

    # 3. Top Telemetry Whip Antenna & Signal Dome (Z = +0.105 .. +0.205)
    add_cylinder(bm, uv_layer, 0.014, 0.012, 0.022, (0.052, 0.004, 0.116), (0.0, 0.0, 0.0), 8, mat_index=1)
    add_cylinder(bm, uv_layer, 0.006, 0.003, 0.088, (0.052, 0.004, 0.168), (0.0, 0.0, 0.0), 6, mat_index=1)
    # Active ping LED on antenna collar & top left accent bar
    add_cylinder(bm, uv_layer, 0.009, 0.009, 0.012, (-0.048, -0.004, 0.110), (0.0, 0.0, 0.0), 8, mat_index=3)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    # Add the upright CRT screen face AFTER recalc_face_normals so its normal strictly faces -Y (Godot +Z)
    add_screen_quad(bm, uv_layer, width=0.112, height=0.102, y_pos=-0.0235, z_center=0.042, mat_index=2)

    mesh = bpy.data.meshes.new("prop_radar_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_radar", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    return obj


def export_glb(obj: bpy.types.Object, filepath: str) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
    )


def main() -> None:
    os.makedirs(MODELS_DIR, exist_ok=True)
    clear_scene()
    tex = generate_textures()

    mat_body = make_pbr_material("Mat_RadarBody", tex["body"], metallic=0.22)
    mat_trim = make_pbr_material("Mat_RadarTrim", tex["trim"], metallic=0.48)
    mat_screen = make_emissive_material("Mat_RadarScreen", (0.08, 0.42, 0.24, 1.0), strength=1.4)
    mat_led = make_emissive_material("Mat_RadarLED", (0.95, 0.62, 0.14, 1.0), strength=2.2)

    radar = build_radar([mat_body, mat_trim, mat_screen, mat_led])
    glb_path = os.path.join(MODELS_DIR, "prop_radar.glb")
    export_glb(radar, glb_path)
    print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
