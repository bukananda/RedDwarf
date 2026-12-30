"""Retro-gritty SAR Insulated Field Canteen / Water Bottle generator.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_water_bottle.py

Generates:
    - 128x128 Closest-ready bottle textures in assets/textures/
    - Editable Blender file: blender/water_bottle.blend
    - Game-ready GLB: assets/models/prop_water_bottle.glb (centered at Z = 0, height 0.28 m)
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "water_bottle.blend")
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
        total += tile_value_noise(u, v, p, seed + o * 83) * amp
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


def generate_textures() -> dict[str, dict[str, bpy.types.Image]]:
    size = 128

    # 1. Insulated Brushed-Steel / Expedition Blue-Slate Canteen Body
    body_alb = [0.0] * (size * size * 4)
    body_rgh = [0.0] * (size * size * 4)
    body_hgt = [0.0] * (size * size)

    # 2. Dark Gunmetal Rubber Boot & Cap Trim
    trim_alb = [0.0] * (size * size * 4)
    trim_rgh = [0.0] * (size * size * 4)
    trim_hgt = [0.0] * (size * size)

    for y in range(size):
        v = y / size
        band_stripe = abs(v - 0.54) < 0.075
        seam_ring = abs(v - 0.25) < 0.015 or abs(v - 0.72) < 0.015
        for x in range(size):
            u = x / size
            idx = (y * size + x) * 4
            brush = tile_fbm(u * 2.0, v * 0.5, 8, 3, 211)
            scuff = tile_fbm(u, v, 6, 3, 509)

            if band_stripe:
                # White/pale-blue SAR H2O identification band
                r = clamp01(0.74 - scuff * 0.14)
                g = clamp01(0.84 - scuff * 0.12)
                b = clamp01(0.90 - scuff * 0.10)
                rough = clamp01(0.46 + scuff * 0.18)
                h = 0.52
            else:
                # Tactical expedition cobalt-slate enamel
                r = clamp01(0.11 + brush * 0.06 + (0.14 if scuff > 0.76 else 0.0))
                g = clamp01(0.28 + brush * 0.09 + (0.14 if scuff > 0.76 else 0.0))
                b = clamp01(0.42 + brush * 0.11 + (0.14 if scuff > 0.76 else 0.0))
                rough = clamp01(0.38 + scuff * 0.20)
                h = 0.44 if seam_ring else (0.50 + brush * 0.08)

            body_alb[idx : idx + 4] = [r, g, b, 1.0]
            body_rgh[idx : idx + 4] = [rough, rough, rough, 1.0]
            body_hgt[y * size + x] = h

            # Trim / rubber knurling texture
            knurl = 0.12 if ((x // 4) % 2 == 0 and 0.2 < v < 0.8) else 0.0
            mr = clamp01(0.11 + brush * 0.06)
            trim_alb[idx : idx + 4] = [mr, mr * 1.04, mr * 1.08, 1.0]
            trim_rgh[idx : idx + 4] = [0.62, 0.62, 0.62, 1.0]
            trim_hgt[y * size + x] = 0.50 + knurl + scuff * 0.06

    return {
        "body": {
            "albedo": save_rgba_png("prop_water_bottle_body_albedo", size, body_alb, "sRGB"),
            "rough": save_rgba_png("prop_water_bottle_body_rough", size, body_rgh, "Non-Color"),
            "normal": save_rgba_png("prop_water_bottle_body_normal", size, heightmap_to_normal_rgba(body_hgt, size), "Non-Color"),
        },
        "trim": {
            "albedo": save_rgba_png("prop_water_bottle_trim_albedo", size, trim_alb, "sRGB"),
            "rough": save_rgba_png("prop_water_bottle_trim_rough", size, trim_rgh, "Non-Color"),
            "normal": save_rgba_png("prop_water_bottle_trim_normal", size, heightmap_to_normal_rgba(trim_hgt, size), "Non-Color"),
        },
    }


def make_pbr_material(name: str, tex_dict: dict[str, bpy.types.Image], metallic: float = 0.25) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def add_img(img: bpy.types.Image) -> bpy.types.ShaderNodeTexImage:
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        node.interpolation = "Closest"
        return node

    t_alb = add_img(tex_dict["albedo"])
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    t_rgh = add_img(tex_dict["rough"])
    nt.links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    t_nrm_img = add_img(tex_dict["normal"])
    nrm_node = nt.nodes.new("ShaderNodeNormalMap")
    nrm_node.inputs["Strength"].default_value = 0.7
    nt.links.new(t_nrm_img.outputs["Color"], nrm_node.inputs["Color"])
    nt.links.new(nrm_node.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_window_material(name: str, rgba: tuple[float, float, float, float], emission_strength: float = 0.6) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = 0.16
    bsdf.inputs["Metallic"].default_value = 0.08
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = rgba
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_cylinder(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    r_bottom: float,
    r_top: float,
    depth: float,
    loc: tuple[float, float, float],
    rot: tuple[float, float, float],
    segments: int = 12,
    mat_index: int = 0,
) -> None:
    xform = Matrix.Translation(loc) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=r_bottom,
        radius2=r_top,
        depth=depth,
        matrix=xform,
    )
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_index
            for lp in f.loops:
                p = lp.vert.co
                lp[uv_layer].uv = (math.atan2(p.y, p.x) / math.tau + 0.5, p.z * 3.4 + 0.5)


def add_box(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    size_xyz: tuple[float, float, float],
    loc: tuple[float, float, float],
    mat_index: int = 0,
) -> None:
    sx, sy, sz = size_xyz
    scale_m = Matrix.Diagonal((sx, sy, sz, 1.0))
    xform = Matrix.Translation(loc) @ scale_m
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=xform)
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_index
            for lp in f.loops:
                p = lp.vert.co
                lp[uv_layer].uv = (p.x * 4.0 + 0.5, p.z * 4.0 + 0.5)


def build_water_bottle(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Build 0.092m diameter x 0.28m tall SAR Insulated Canteen centered at Z = 0.

    Material indices:
      0 = Matte cobalt-slate canteen body + H2O stripe
      1 = Dark rubberized grip rings, boot & screw cap
      2 = Clear/cyan sight-gauge fluid strip
      3 = Brass carabiner loop accent
    """
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Protective Rubber Foot Boot (Z = -0.14 .. -0.105)
    add_cylinder(bm, uv_layer, 0.047, 0.046, 0.036, (0.0, 0.0, -0.122), (0.0, 0.0, 0.0), 12, mat_index=1)

    # 2. Main Canteen Body (Z = -0.105 .. +0.055) + Tapered Shoulder (+0.055 .. +0.088)
    add_cylinder(bm, uv_layer, 0.044, 0.044, 0.160, (0.0, 0.0, -0.025), (0.0, 0.0, 0.0), 12, mat_index=0)
    add_cylinder(bm, uv_layer, 0.044, 0.024, 0.034, (0.0, 0.0, 0.072), (0.0, 0.0, 0.0), 12, mat_index=0)

    # 3. Tactile Grip Ribs around Waist
    for rz in (-0.068, -0.028, 0.012):
        add_cylinder(bm, uv_layer, 0.0465, 0.0465, 0.011, (0.0, 0.0, rz), (0.0, 0.0, 0.0), 12, mat_index=1)

    # 4. Bottle Neck, Threaded Screw Cap & Carry Loop (Z = +0.088 .. +0.140)
    add_cylinder(bm, uv_layer, 0.023, 0.023, 0.018, (0.0, 0.0, 0.098), (0.0, 0.0, 0.0), 10, mat_index=1)
    add_cylinder(bm, uv_layer, 0.027, 0.026, 0.028, (0.0, 0.0, 0.120), (0.0, 0.0, 0.0), 10, mat_index=1)
    # Flip-top drink spout cap + carabiner carry bail
    add_cylinder(bm, uv_layer, 0.011, 0.009, 0.018, (0.0, -0.010, 0.136), (0.0, 0.0, 0.0), 8, mat_index=3)
    add_box(bm, uv_layer, (0.036, 0.010, 0.012), (0.0, 0.022, 0.126), mat_index=3)

    # 5. Front Water-Level Sight Window Strip (-Y Blender -> +Z Godot)
    add_box(bm, uv_layer, (0.012, 0.008, 0.096), (0.0, -0.044, -0.015), mat_index=2)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_water_bottle_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_water_bottle", mesh)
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

    mat_body = make_pbr_material("Mat_BottleBody", tex["body"], metallic=0.22)
    mat_trim = make_pbr_material("Mat_BottleTrim", tex["trim"], metallic=0.18)
    mat_window = make_window_material("Mat_BottleWindow", (0.22, 0.82, 0.96, 1.0), emission_strength=0.45)
    mat_accent = make_window_material("Mat_BottleAccent", (0.86, 0.62, 0.16, 1.0), emission_strength=0.0)

    bottle = build_water_bottle([mat_body, mat_trim, mat_window, mat_accent])
    glb_path = os.path.join(MODELS_DIR, "prop_water_bottle.glb")
    export_glb(bottle, glb_path)
    print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
