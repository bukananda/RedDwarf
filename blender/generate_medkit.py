"""Retro-gritty SAR Emergency Medkit Case generator for Ekspedisi Katai Merah.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_medkit.py

Generates:
    - 128x128 Closest-ready case & trim textures in assets/textures/
    - Editable Blender file: blender/medkit.blend
    - Game-ready GLB: assets/models/prop_medkit.glb
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "medkit.blend")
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
        total += tile_value_noise(u, v, p, seed + o * 71) * amp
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

    # 1. Scuffed Clinical White-Grey Polymer Shell (with panel seams & grime)
    alb_c, rgh_c, hgt_c = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # 2. Dark Rubberized Bumpers & Latches
    alb_t, rgh_t, hgt_t = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4

            grime = tile_fbm(u, v, 8, 3, 811)
            scratch = 1.0 if tile_fbm(u * 2.0, v * 0.9, 16, 2, 827) > 0.76 else 0.0
            seam = (u < 0.06 or u > 0.94 or v < 0.06 or v > 0.94)
            rib = 1.0 if (0.14 < u < 0.86 and (int(v * 20) % 2 == 0)) else 0.82

            hc = clamp01(0.62 - (0.28 if seam else 0.0) + scratch * 0.10)
            hgt_c[y * sz + x] = hc
            shade = lerp(0.74, 0.94, grime) * (0.72 if seam else 1.0)
            cr = lerp(0.78, 0.86, shade) - scratch * 0.18
            cg = lerp(0.79, 0.88, shade) - scratch * 0.18
            cb = lerp(0.77, 0.85, shade) - scratch * 0.16
            alb_c[idx] = clamp01(cr)
            alb_c[idx + 1] = clamp01(cg)
            alb_c[idx + 2] = clamp01(cb)
            alb_c[idx + 3] = 1.0
            rc = clamp01(0.46 + (1.0 - grime) * 0.24 - scratch * 0.14)
            rgh_c[idx] = rgh_c[idx + 1] = rgh_c[idx + 2] = rc
            rgh_c[idx + 3] = 1.0

            ht = clamp01(0.48 + 0.25 * rib + grime * 0.15)
            hgt_t[y * sz + x] = ht
            tval = lerp(0.11, 0.20, grime) * rib + scratch * 0.08
            alb_t[idx] = clamp01(tval * 0.96)
            alb_t[idx + 1] = clamp01(tval * 0.98)
            alb_t[idx + 2] = clamp01(tval * 1.04)
            alb_t[idx + 3] = 1.0
            rt = clamp01(0.66 - scratch * 0.16)
            rgh_t[idx] = rgh_t[idx + 1] = rgh_t[idx + 2] = rt
            rgh_t[idx + 3] = 1.0

    return {
        "case": {
            "albedo": save_rgba_png("medkit_case_albedo", sz, alb_c, "sRGB"),
            "rough": save_rgba_png("medkit_case_rough", sz, rgh_c, "Non-Color"),
            "normal": save_rgba_png("medkit_case_normal", sz, heightmap_to_normal_rgba(hgt_c, sz, 2.8), "Non-Color"),
        },
        "trim": {
            "albedo": save_rgba_png("medkit_trim_albedo", sz, alb_t, "sRGB"),
            "rough": save_rgba_png("medkit_trim_rough", sz, rgh_t, "Non-Color"),
            "normal": save_rgba_png("medkit_trim_normal", sz, heightmap_to_normal_rgba(hgt_t, sz, 3.0), "Non-Color"),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image], metallic: float = 0.05) -> bpy.types.Material:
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


def make_flat_material(name: str, color: tuple[float, float, float, float], roughness: float = 0.42, emission_strength: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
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
                    lp[uv_layer].uv = (p.x * 2.5 + 0.5, p.y * 2.5 + 0.5)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 2.5 + 0.5, p.z * 2.5 + 0.5)
                else:
                    lp[uv_layer].uv = (p.x * 2.5 + 0.5, p.z * 2.5 + 0.5)


def build_medkit(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Build 0.36 x 0.27 x 0.14 m SAR Medkit hardcase resting on Z = 0.

    Front (-Y Blender -> +Z Godot) holds twin latches and glowing ready LED.

    Material indices:
      0 = Clinical off-white shell
      1 = Dark gunmetal rubber trim & latches
      2 = Medical crimson-red cross & accent stripe
      3 = Ready status emerald LED
    """
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Lower & Upper Clamshell Halves + Center Gasket Seam (resting flat at Z = 0 .. 0.14)
    add_box(bm, uv_layer, (0.35, 0.26, 0.068), (0.0, 0.0, 0.036), mat_index=0, bevel_width=0.012)
    add_box(bm, uv_layer, (0.35, 0.26, 0.064), (0.0, 0.0, 0.106), mat_index=0, bevel_width=0.012)
    # Dark rubber clamshell seal gasket band
    add_box(bm, uv_layer, (0.358, 0.268, 0.016), (0.0, 0.0, 0.070), mat_index=1, bevel_width=0.002)

    # 2. Four Protective Dark Rubber Corner Bumpers
    for cx in (-0.16, 0.16):
        for cy in (-0.115, 0.115):
            add_box(bm, uv_layer, (0.048, 0.048, 0.132), (cx, cy, 0.070), mat_index=1, bevel_width=0.006)

    # 3. Raised Medical Red Cross Plate & Bars on Lid Top (Z = 0.141)
    add_box(bm, uv_layer, (0.14, 0.14, 0.008), (0.0, 0.0, 0.140), mat_index=1, bevel_width=0.002)
    add_box(bm, uv_layer, (0.098, 0.032, 0.010), (0.0, 0.0, 0.144), mat_index=2, bevel_width=0.002)
    add_box(bm, uv_layer, (0.032, 0.098, 0.010), (0.0, 0.0, 0.144), mat_index=2, bevel_width=0.002)

    # Front Crimson Rescue Stripe & Mini Cross Facing +Z Godot (-Y Blender)
    add_box(bm, uv_layer, (0.18, 0.012, 0.022), (0.0, -0.132, 0.104), mat_index=2, bevel_width=0.002)
    add_box(bm, uv_layer, (0.042, 0.014, 0.014), (0.0, -0.134, 0.036), mat_index=2)
    add_box(bm, uv_layer, (0.014, 0.014, 0.042), (0.0, -0.134, 0.036), mat_index=2)

    # 4. Twin Front Heavy Snap Latches & Ready Status LED
    for lx in (-0.095, 0.095):
        add_box(bm, uv_layer, (0.042, 0.022, 0.052), (lx, -0.134, 0.072), mat_index=1, bevel_width=0.004)
    add_box(bm, uv_layer, (0.036, 0.014, 0.010), (0.0, -0.134, 0.072), mat_index=3)

    # 5. Front Carry Handle Grip (-Y Blender -> +Z Godot)
    for hx in (-0.065, 0.065):
        add_box(bm, uv_layer, (0.024, 0.036, 0.026), (hx, -0.145, 0.070), mat_index=1, bevel_width=0.003)
    add_box(bm, uv_layer, (0.155, 0.024, 0.028), (0.0, -0.165, 0.070), mat_index=1, bevel_width=0.005)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_medkit_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_medkit", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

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
        export_yup=True,
    )


def main() -> None:
    os.makedirs(MODELS_DIR, exist_ok=True)
    clear_scene()
    tex = generate_textures()

    mat_case = make_pbr_material("Mat_MedkitCase", tex["case"], metallic=0.04)
    mat_trim = make_pbr_material("Mat_MedkitTrim", tex["trim"], metallic=0.25)
    mat_cross = make_flat_material("Mat_MedkitCross", (0.82, 0.09, 0.08, 1.0), roughness=0.38)
    mat_led = make_flat_material("Mat_MedkitLED", (0.18, 0.96, 0.45, 1.0), roughness=0.18, emission_strength=2.2)

    medkit = build_medkit([mat_case, mat_trim, mat_cross, mat_led])
    glb_path = os.path.join(MODELS_DIR, "prop_medkit.glb")
    export_glb(medkit, glb_path)
    print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
