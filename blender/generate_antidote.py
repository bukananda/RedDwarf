"""Retro-gritty SAR Anti-Toxin / Antidote Injector Vial generator.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_antidote.py

Outputs:
    - Textures in assets/textures/antidote_*.png
    - Editable Blender file: blender/antidote.blend
    - Game-ready GLB: assets/models/prop_antidote.glb
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "antidote.blend")
MODELS_DIR = os.path.join(PROJECT_DIR, "assets", "models")
TEXTURES_DIR = os.path.join(PROJECT_DIR, "assets", "textures")


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def clamp01(v: float) -> float:
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def hash2d(ix: int, iy: int, seed: int) -> float:
    n = ix * 374761393 + iy * 668265263 + seed * 1442695041
    n = (n ^ (n >> 13)) * 1274126177
    n = n ^ (n >> 16)
    return (n & 0x7FFFFFFF) / 2147483647.0


def tile_value_noise(u: float, v: float, period: int, seed: int) -> float:
    x = (u % 1.0) * period
    y = (v % 1.0) * period
    x0, y0 = int(math.floor(x)) % period, int(math.floor(y)) % period
    x1, y1 = (x0 + 1) % period, (y0 + 1) % period
    fx, fy = x - math.floor(x), y - math.floor(y)
    sx, sy = fx * fx * (3.0 - 2.0 * fx), fy * fy * (3.0 - 2.0 * fy)
    v00, v10 = hash2d(x0, y0, seed), hash2d(x1, y0, seed)
    v01, v11 = hash2d(x0, y1, seed), hash2d(x1, y1, seed)
    return (v00 + (v10 - v00) * sx) + ((v01 + (v11 - v01) * sx) - (v00 + (v10 - v00) * sx)) * sy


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


def heightmap_to_normal_rgba(height: list[float], size: int, strength: float = 2.8) -> list[float]:
    out = [0.0] * (size * size * 4)
    for y in range(size):
        ym, yp = (y - 1) % size, (y + 1) % size
        for x in range(size):
            xm, xp = (x - 1) % size, (x + 1) % size
            dx = (height[y * size + xp] - height[y * size + xm]) * strength
            dy = (height[yp * size + x] - height[ym * size + x]) * strength
            nx, ny, nz = -dx, -dy, 1.0
            inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            i = (y * size + x) * 4
            out[i] = (nx * inv) * 0.5 + 0.5
            out[i + 1] = (ny * inv) * 0.5 + 0.5
            out[i + 2] = (nz * inv) * 0.5 + 0.5
            out[i + 3] = 1.0
    return out


def generate_textures() -> dict[str, dict[str, bpy.types.Image]]:
    sz = 128
    # Clinical steel-teal housing
    alb_c, rgh_c, hgt_c = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            grit = tile_fbm(u, v, 14, 3, 509)
            scuff = 1.0 if tile_value_noise(u, v, 24, 521) > 0.78 else 0.0
            h = clamp01(grit * 0.65 + scuff * 0.25)
            hgt_c[y * sz + x] = h
            i = (y * sz + x) * 4
            alb_c[i] = clamp01(0.74 - grit * 0.08 - scuff * 0.14)
            alb_c[i + 1] = clamp01(0.84 - grit * 0.06 - scuff * 0.12)
            alb_c[i + 2] = clamp01(0.82 - grit * 0.06 - scuff * 0.12)
            alb_c[i + 3] = 1.0
            rv = clamp01(0.42 + grit * 0.24 + scuff * 0.15)
            rgh_c[i] = rgh_c[i + 1] = rgh_c[i + 2] = rv
            rgh_c[i + 3] = 1.0
    # Bio-serum glowing texture
    alb_s, emis_s = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            swirl = tile_fbm(u, v, 6, 3, 601)
            tick = 1.0 if (y % 16 < 3 and 0.35 < u < 0.65) else 0.0
            i = (y * sz + x) * 4
            alb_s[i] = clamp01(0.10 + swirl * 0.22 + tick * 0.6)
            alb_s[i + 1] = clamp01(0.72 + swirl * 0.26)
            alb_s[i + 2] = clamp01(0.46 + swirl * 0.22 + tick * 0.35)
            alb_s[i + 3] = 1.0
            emis_s[i] = clamp01(0.08 + swirl * 0.24)
            emis_s[i + 1] = clamp01(0.68 + swirl * 0.30)
            emis_s[i + 2] = clamp01(0.42 + swirl * 0.22)
            emis_s[i + 3] = 1.0
    return {
        "shell": {
            "albedo": save_rgba_png("antidote_shell_albedo", sz, alb_c, "sRGB"),
            "rough": save_rgba_png("antidote_shell_rough", sz, rgh_c, "Non-Color"),
            "normal": save_rgba_png("antidote_shell_normal", sz, heightmap_to_normal_rgba(hgt_c, sz, 2.6), "Non-Color"),
        },
        "serum": {
            "albedo": save_rgba_png("antidote_serum_albedo", sz, alb_s, "sRGB"),
            "emissive": save_rgba_png("antidote_serum_emissive", sz, emis_s, "sRGB"),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image], metallic: float = 0.0, emission_strength: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tc = nt.nodes.new("ShaderNodeTexCoord")

    def tex_node(img: bpy.types.Image, y_off: float) -> bpy.types.ShaderNodeTexImage:
        nd = nt.nodes.new("ShaderNodeTexImage")
        nd.image = img
        nd.interpolation = "Closest"
        nd.location = (-420, y_off)
        nt.links.new(tc.outputs["UV"], nd.inputs["Vector"])
        return nd

    if "albedo" in tex_set:
        nt.links.new(tex_node(tex_set["albedo"], 260).outputs["Color"], bsdf.inputs["Base Color"])
    if "rough" in tex_set:
        nt.links.new(tex_node(tex_set["rough"], 0).outputs["Color"], bsdf.inputs["Roughness"])
    if "normal" in tex_set:
        nrm = nt.nodes.new("ShaderNodeNormalMap")
        nrm.location = (-180, -240)
        nt.links.new(tex_node(tex_set["normal"], -240).outputs["Color"], nrm.inputs["Color"])
        nt.links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])
    if "emissive" in tex_set and emission_strength > 0.0:
        nt.links.new(tex_node(tex_set["emissive"], -480).outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def make_flat_material(name: str, color: tuple[float, float, float, float], roughness: float = 0.45, metallic: float = 0.25) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def add_cyl(bm: bmesh.types.BMesh, uv_layer, r1: float, r2: float, depth: float, z_center: float, segs: int, mat_idx: int) -> None:
    res = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth,
        matrix=Matrix.Translation((0.0, 0.0, z_center)),
    )
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx
            for lp in f.loops:
                p = lp.vert.co
                u = 0.5 + math.atan2(p.y, p.x) / (2.0 * math.pi)
                lp[uv_layer].uv = (u, p.z * 3.0)


def add_box(bm: bmesh.types.BMesh, uv_layer, size: tuple[float, float, float], center: tuple[float, float, float], mat_idx: int) -> None:
    m = Matrix.Translation(center) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx
            for lp in f.loops:
                p = lp.vert.co
                lp[uv_layer].uv = (p.x * 3.0 + 0.5, p.z * 3.0)


def build_antidote(mats: list[bpy.types.Material]) -> bpy.types.Object:
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Base protective foot collar (mat 2 dark trim)
    add_cyl(bm, uv_layer, 0.072, 0.068, 0.036, 0.018, 12, 2)
    # 2. Inner clinical shell collar (mat 0 shell)
    add_cyl(bm, uv_layer, 0.064, 0.064, 0.032, 0.050, 12, 0)
    # 3. Glowing emerald bio-antitoxin serum cylinder core (mat 1 serum)
    add_cyl(bm, uv_layer, 0.054, 0.054, 0.145, 0.138, 12, 1)
    # 4. Protective twin vertical cage ribs bridging bottom & top collars
    for sx in (-0.058, 0.058):
        add_box(bm, uv_layer, (0.018, 0.022, 0.165), (sx, 0.0, 0.138), 2)
    # 5. Upper mechanical injector cap & flange (mat 0 shell + mat 2 trim + mat 3 teal accent)
    add_cyl(bm, uv_layer, 0.066, 0.060, 0.042, 0.225, 12, 0)
    add_cyl(bm, uv_layer, 0.048, 0.042, 0.030, 0.258, 10, 3)
    # Auto-injector needle cap tip
    add_cyl(bm, uv_layer, 0.022, 0.014, 0.038, 0.288, 8, 2)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_antidote_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_antidote", mesh)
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

    mat_shell = make_pbr_material("Mat_AntidoteShell", tex["shell"], metallic=0.12)
    mat_serum = make_pbr_material("Mat_AntidoteSerum", tex["serum"], metallic=0.0, emission_strength=2.1)
    mat_trim = make_flat_material("Mat_AntidoteTrim", (0.12, 0.15, 0.18, 1.0), roughness=0.52, metallic=0.38)
    mat_cap = make_flat_material("Mat_AntidoteCap", (0.08, 0.62, 0.44, 1.0), roughness=0.35, metallic=0.15)

    antidote = build_antidote([mat_shell, mat_serum, mat_trim, mat_cap])
    glb_path = os.path.join(MODELS_DIR, "prop_antidote.glb")
    export_glb(antidote, glb_path)
    print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
