"""Retro-gritty SAR Heavy-Duty Tactical Flashlight generator for Ekspedisi Katai Merah.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_flashlight.py

Generates:
    - 128x128 Closest-ready textures in assets/textures/
    - Editable Blender file: blender/flashlight.blend
    - Game-ready GLB: assets/models/prop_flashlight.glb
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "flashlight.blend")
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


def generate_flashlight_textures() -> dict[str, dict[str, bpy.types.Image]]:
    sz = 128

    # 1. SAR Safety Yellow-Amber Painted Casing (scratches, grip knurl, hazard band)
    alb_b = [0.0] * (sz * sz * 4)
    rgh_b = [0.0] * (sz * sz * 4)
    hgt_b = [0.0] * (sz * sz)

    # 2. Dark Gunmetal / Rubberized Grip & Bezel
    alb_m = [0.0] * (sz * sz * 4)
    rgh_m = [0.0] * (sz * sz * 4)
    hgt_m = [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4

            grime = tile_fbm(u, v, 8, 3, 911)
            scratch = 1.0 if tile_fbm(u * 2.5, v * 0.8, 16, 2, 929) > 0.74 else 0.0
            seam = (abs(u - 0.5) < 0.035) or (0.14 < v < 0.18) or (0.82 < v < 0.86)
            hazard = (0.70 < v < 0.80) and ((int((u + v) * 10.0) % 2) == 0)

            h = 0.62 - (0.30 if seam else 0.0) + scratch * 0.14
            hgt_b[y * sz + x] = clamp01(h)

            if hazard:
                cr, cg, cb = 0.10, 0.10, 0.11
            else:
                cr, cg, cb = 0.88, 0.54, 0.08  # Weathered SAR amber-yellow

            if scratch > 0.5:
                cr, cg, cb = 0.52, 0.53, 0.56  # Bare metal scratch

            shade = lerp(0.76, 1.06, grime) * (0.65 if seam else 1.0)
            alb_b[idx] = clamp01(cr * shade)
            alb_b[idx + 1] = clamp01(cg * shade)
            alb_b[idx + 2] = clamp01(cb * shade)
            alb_b[idx + 3] = 1.0

            rb = clamp01(0.42 + (1.0 - grime) * 0.25 - scratch * 0.20)
            rgh_b[idx] = rb
            rgh_b[idx + 1] = rb
            rgh_b[idx + 2] = rb
            rgh_b[idx + 3] = 1.0

            # Rubber / gunmetal knurling
            knurl = 1.0 if ((int(u * 32) + int(v * 32)) % 2 == 0) else 0.55
            rib = 0.75 if (int(v * 20) % 2 == 0) else 0.45
            hm = clamp01(0.45 + 0.35 * knurl * rib + grime * 0.15)
            hgt_m[y * sz + x] = hm

            base_m = lerp(0.11, 0.21, grime) * lerp(0.80, 1.08, knurl) + scratch * 0.10
            alb_m[idx] = clamp01(base_m * 0.96)
            alb_m[idx + 1] = clamp01(base_m * 0.99)
            alb_m[idx + 2] = clamp01(base_m * 1.05)
            alb_m[idx + 3] = 1.0

            rm = clamp01(0.55 + (1.0 - knurl) * 0.20 - scratch * 0.22)
            rgh_m[idx] = rm
            rgh_m[idx + 1] = rm
            rgh_m[idx + 2] = rm
            rgh_m[idx + 3] = 1.0

    return {
        "body": {
            "albedo": save_rgba_png("flashlight_body_albedo", sz, alb_b, "sRGB"),
            "rough": save_rgba_png("flashlight_body_rough", sz, rgh_b, "Non-Color"),
            "normal": save_rgba_png("flashlight_body_normal", sz, heightmap_to_normal_rgba(hgt_b, sz, 3.0), "Non-Color"),
        },
        "metal": {
            "albedo": save_rgba_png("flashlight_metal_albedo", sz, alb_m, "sRGB"),
            "rough": save_rgba_png("flashlight_metal_rough", sz, rgh_m, "Non-Color"),
            "normal": save_rgba_png("flashlight_metal_normal", sz, heightmap_to_normal_rgba(hgt_m, sz, 3.4), "Non-Color"),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image], metallic: float = 0.25) -> bpy.types.Material:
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


def make_emissive_material(name: str, color: tuple[float, float, float, float], strength: float, metallic: float = 0.1) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = 0.14
        bsdf.inputs["Metallic"].default_value = metallic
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
                lp[uv_layer].uv = (p.x * 4.5 + 0.5, p.y * 4.5 + 0.5)


def build_flashlight(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Build SAR heavy-duty flashlight oriented forward along +Y (Godot -Z), origin at grip center.

    Material indices:
        0 = SAR yellow-amber painted casing
        1 = Gunmetal / dark rubber grip & bezel
        2 = Emitter Lens (warm-white glowing)
        3 = Status LED (bright emerald-green power indicator)
    """
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Cylinder local axis is Z; rotating -90 deg around X points top (+Z) forward along +Y (Godot -Z).
    fwd_rot = (-math.pi * 0.5, 0.0, 0.0)

    # 1. Rear battery tail-cap & knurled end plug (Y = -0.115 .. -0.080)
    add_cylinder(bm, uv_layer, 0.025, 0.027, 0.028, (0.0, -0.104, 0.0), fwd_rot, 10, mat_index=1)
    # Lanyard / belt clip loop at tail
    add_box(bm, uv_layer, (0.018, 0.018, 0.008), (0.0, -0.123, -0.004), mat_index=1, bevel_width=0.002)

    # 2. Main grip handle barrel (Y = -0.088 .. +0.028) - ribbed rubber grip + yellow chassis spine
    add_cylinder(bm, uv_layer, 0.023, 0.023, 0.116, (0.0, -0.030, 0.0), fwd_rot, 10, mat_index=1)
    # Ribbed grip rings along barrel
    for gy in (-0.072, -0.052, -0.032, -0.012, 0.008):
        add_cylinder(bm, uv_layer, 0.0255, 0.0255, 0.010, (0.0, gy, 0.0), fwd_rot, 10, mat_index=1)

    # Top painted spine & tactical switch housing
    add_box(bm, uv_layer, (0.030, 0.112, 0.022), (0.0, -0.028, 0.020), mat_index=0, bevel_width=0.004)
    # Tactical thumb slide switch + green indicator LED facing player
    add_box(bm, uv_layer, (0.016, 0.024, 0.012), (0.0, -0.008, 0.033), mat_index=1, bevel_width=0.002)
    add_box(bm, uv_layer, (0.012, 0.008, 0.006), (0.0, -0.042, 0.031), mat_index=3)

    # 3. Collar & Cooling Fin Neck (Y = +0.028 .. +0.058)
    add_cylinder(bm, uv_layer, 0.026, 0.034, 0.028, (0.0, 0.040, 0.0), fwd_rot, 8, mat_index=0)
    for fy in (0.034, 0.044):
        add_cylinder(bm, uv_layer, 0.035, 0.035, 0.005, (0.0, fy, 0.0), fwd_rot, 8, mat_index=1)

    # 4. Flared Octagonal Head Housing (Y = +0.054 .. +0.102)
    add_cylinder(bm, uv_layer, 0.034, 0.043, 0.048, (0.0, 0.078, 0.0), fwd_rot, 8, mat_index=0)

    # Protective side bumper rails on head (industrial SAR look)
    for sx in (-0.040, 0.040):
        add_box(bm, uv_layer, (0.010, 0.058, 0.020), (sx, 0.078, 0.0), mat_index=1, bevel_width=0.003)

    # 5. Front Gunmetal Bezel Crown / Protective Rim (Y = +0.098 .. +0.120)
    add_cylinder(bm, uv_layer, 0.044, 0.042, 0.022, (0.0, 0.109, 0.0), fwd_rot, 8, mat_index=1)

    # 6. Recessed Reflector Dish & Warm-White Glowing Emitter Lens (Y = +0.112)
    add_cylinder(bm, uv_layer, 0.034, 0.034, 0.006, (0.0, 0.112, 0.0), fwd_rot, 12, mat_index=2)
    # Central LED emitter diode bump
    add_cylinder(bm, uv_layer, 0.013, 0.011, 0.008, (0.0, 0.115, 0.0), fwd_rot, 8, mat_index=2)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_flashlight_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_flashlight", mesh)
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
    tex = generate_flashlight_textures()

    mat_body = make_pbr_material("Mat_FlashlightBody", tex["body"], metallic=0.22)
    mat_metal = make_pbr_material("Mat_FlashlightMetal", tex["metal"], metallic=0.58)
    mat_lens = make_emissive_material("Mat_FlashlightLens", (1.0, 0.94, 0.80, 1.0), strength=4.0, metallic=0.0)
    mat_led = make_emissive_material("Mat_FlashlightLED", (0.20, 0.96, 0.45, 1.0), strength=2.6, metallic=0.0)

    flashlight = build_flashlight([mat_body, mat_metal, mat_lens, mat_led])
    glb_path = os.path.join(MODELS_DIR, "prop_flashlight.glb")
    export_glb(flashlight, glb_path)
    print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
