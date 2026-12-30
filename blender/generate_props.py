"""Retro-gritty sci-fi prop generator for Ekspedisi Katai Merah.

Run headless:
    blender --background --python blender/generate_props.py

Generates:
    - Crunchy 128x128 industrial textures in assets/textures/
    - Editable Blender file: blender/props.blend
    - Game-ready GLB: assets/models/prop_black_box.glb
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "props.blend")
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


def heightmap_to_normal_rgba(height: list[float], size: int, strength: float = 3.2) -> list[float]:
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


def generate_black_box_textures() -> dict[str, dict[str, bpy.types.Image]]:
    sz = 128

    # 1. Safety-Orange Armored Core (scuffed industrial orange + hazard stripe + grime + panel groove)
    alb = [0.0] * (sz * sz * 4)
    rgh = [0.0] * (sz * sz * 4)
    met = [0.0] * (sz * sz * 4)
    hgt = [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            grime = tile_fbm(u, v, 8, 3, 701)
            scratch = 1.0 if tile_fbm(u * 3.0, v * 0.7, 16, 2, 719) > 0.74 else 0.0

            # Panel border groove + vent slits
            border = (u < 0.08 or u > 0.92 or v < 0.08 or v > 0.92)
            vent = (0.28 < u < 0.72) and (0.20 < v < 0.42) and (int(v * 36) % 2 == 0)
            # Diagonal hazard band along lower edge
            hazard_band = (0.10 <= v <= 0.20)
            stripe = ((int((u * 8.0 + v * 8.0)) % 2) == 0)

            h = 0.65 - (0.35 if border or vent else 0.0) + scratch * 0.12
            hgt[y * sz + x] = clamp01(h)

            if hazard_band:
                if stripe:
                    cr, cg, cb = 0.85, 0.58, 0.08
                else:
                    cr, cg, cb = 0.09, 0.08, 0.09
            else:
                # Weathered Aerospace Safety Orange
                cr, cg, cb = 0.82, 0.26, 0.06

            if scratch > 0.5:
                # Exposed scratched steel underneath paint
                cr, cg, cb = 0.48, 0.48, 0.52
            elif border or vent:
                cr *= 0.45
                cg *= 0.45
                cb *= 0.45

            # Apply grime darkening
            dirt = 0.68 + grime * 0.42
            i = (y * sz + x) * 4
            alb[i] = clamp01(cr * dirt)
            alb[i + 1] = clamp01(cg * dirt)
            alb[i + 2] = clamp01(cb * dirt)
            alb[i + 3] = 1.0

            rough_val = clamp01(0.72 - scratch * 0.4 + (1.0 - grime) * 0.15)
            rgh[i] = rgh[i + 1] = rgh[i + 2] = rough_val
            rgh[i + 3] = 1.0

            metal_val = 0.85 if scratch > 0.5 else 0.15
            met[i] = met[i + 1] = met[i + 2] = metal_val
            met[i + 3] = 1.0

    # 2. Dark Gunmetal Roll-Cage & Handle
    m_alb = [0.0] * (sz * sz * 4)
    m_rgh = [0.0] * (sz * sz * 4)
    m_hgt = [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            wear = tile_fbm(u, v, 10, 3, 809)
            m_hgt[y * sz + x] = wear
            i = (y * sz + x) * 4
            base = 0.11 + wear * 0.12
            m_alb[i] = base
            m_alb[i + 1] = base * 1.02
            m_alb[i + 2] = base * 1.08
            m_alb[i + 3] = 1.0
            rv = clamp01(0.55 - wear * 0.25)
            m_rgh[i] = m_rgh[i + 1] = m_rgh[i + 2] = rv
            m_rgh[i + 3] = 1.0

    return {
        "core": {
            "albedo": save_rgba_png("prop_blackbox_albedo", sz, alb, "sRGB"),
            "normal": save_rgba_png("prop_blackbox_normal", sz, heightmap_to_normal_rgba(hgt, sz, 3.0), "Non-Color"),
            "rough": save_rgba_png("prop_blackbox_rough", sz, rgh, "Non-Color"),
            "metal": save_rgba_png("prop_blackbox_metal", sz, met, "Non-Color"),
        },
        "metal": {
            "albedo": save_rgba_png("prop_gunmetal_albedo", sz, m_alb, "sRGB"),
            "normal": save_rgba_png("prop_gunmetal_normal", sz, heightmap_to_normal_rgba(m_hgt, sz, 2.2), "Non-Color"),
            "rough": save_rgba_png("prop_gunmetal_rough", sz, m_rgh, "Non-Color"),
        },
    }


def make_pbr_material(
    name: str,
    tex_set: dict[str, bpy.types.Image],
    metallic: float = 0.0,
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

    t_alb = add_tex(tex_set["albedo"], 300)
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    t_rgh = add_tex(tex_set["rough"], 20)
    nt.links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    if "metal" in tex_set:
        t_met = add_tex(tex_set["metal"], -240)
        nt.links.new(t_met.outputs["Color"], bsdf.inputs["Metallic"])
    else:
        bsdf.inputs["Metallic"].default_value = metallic

    t_nrm = add_tex(tex_set["normal"], -500)
    nrm_map = nt.nodes.new("ShaderNodeNormalMap")
    nrm_map.location = (-180, -500)
    nt.links.new(t_nrm.outputs["Color"], nrm_map.inputs["Color"])
    nt.links.new(nrm_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_beacon_material(name: str, color: tuple[float, float, float, float], strength: float) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = 0.2
        bsdf.inputs["Emission Color"].default_value = color
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def add_box_part(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    size: tuple[float, float, float],
    center: tuple[float, float, float],
    mat_index: int,
    bevel_width: float = 0.0,
) -> None:
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    mat_xform = Matrix.Translation(center) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    for v in verts:
        v.co = mat_xform @ v.co

    vset = set(verts)
    part_edges = [e for e in bm.edges if e.verts[0] in vset and e.verts[1] in vset]
    if bevel_width > 0.0:
        b_res = bmesh.ops.bevel(
            bm,
            geom=part_edges,
            offset=bevel_width,
            segments=2,
            affect="EDGES",
        )
        for v in b_res["verts"]:
            vset.add(v)

    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_index
            n = f.normal
            # Simple box projection UVs
            for lp in f.loops:
                p = lp.vert.co
                if abs(n.z) >= abs(n.x) and abs(n.z) >= abs(n.y):
                    lp[uv_layer].uv = (p.x * 1.8 + 0.5, p.y * 1.8 + 0.5)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 1.8 + 0.5, p.z * 1.8 + 0.1)
                else:
                    lp[uv_layer].uv = (p.x * 1.8 + 0.5, p.z * 1.8 + 0.1)


def add_cylinder_part(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    radius: float,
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
        radius1=radius,
        radius2=radius,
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


def build_black_box(mats: list[bpy.types.Material]) -> bpy.types.Object:
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Main armored safety-orange recorder housing (0.56 x 0.40 x 0.34 m, resting on Z=0)
    add_box_part(bm, uv_layer, (0.54, 0.38, 0.30), (0.0, 0.0, 0.18), mat_index=0, bevel_width=0.025)

    # 2. Heavy dark gunmetal bottom skid plates & corner bumper ribs
    add_box_part(bm, uv_layer, (0.58, 0.42, 0.05), (0.0, 0.0, 0.025), mat_index=1, bevel_width=0.01)
    for sx in (-0.25, 0.25):
        for sy in (-0.17, 0.17):
            add_box_part(bm, uv_layer, (0.08, 0.08, 0.32), (sx, sy, 0.18), mat_index=1, bevel_width=0.01)

    # 3. Top recessed utility collar & twin heavy carry handles
    add_box_part(bm, uv_layer, (0.38, 0.24, 0.04), (0.0, 0.0, 0.34), mat_index=1, bevel_width=0.008)
    # Handle uprights + crossbar
    for hx in (-0.12, 0.12):
        add_box_part(bm, uv_layer, (0.035, 0.04, 0.09), (hx, 0.0, 0.39), mat_index=1, bevel_width=0.004)
    add_box_part(bm, uv_layer, (0.28, 0.045, 0.035), (0.0, 0.0, 0.435), mat_index=1, bevel_width=0.006)

    # 4. Side telemetry connector port & recessed status plate
    add_box_part(bm, uv_layer, (0.04, 0.18, 0.14), (0.275, 0.0, 0.18), mat_index=1, bevel_width=0.005)
    add_cylinder_part(bm, uv_layer, 0.026, 0.035, (0.295, -0.04, 0.18), (0.0, math.pi * 0.5, 0.0), 10, mat_index=1)

    # 5. Stubby armored emergency ping antenna on back-left corner
    add_cylinder_part(bm, uv_layer, 0.022, 0.05, (-0.18, 0.10, 0.36), (0.0, 0.0, 0.0), 8, mat_index=1)
    add_cylinder_part(bm, uv_layer, 0.010, 0.22, (-0.18, 0.11, 0.48), (-0.12, 0.0, 0.0), 8, mat_index=1)

    # 6. Glowing amber/green distress beacon dome + front status LED bar
    add_cylinder_part(bm, uv_layer, 0.034, 0.045, (0.16, -0.08, 0.37), (0.0, 0.0, 0.0), 10, mat_index=2)
    add_box_part(bm, uv_layer, (0.16, 0.025, 0.025), (0.0, -0.195, 0.24), mat_index=3)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_black_box_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_black_box", mesh)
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
    )


def main() -> None:
    os.makedirs(MODELS_DIR, exist_ok=True)
    clear_scene()
    tex = generate_black_box_textures()

    mat_core = make_pbr_material("Mat_BlackBoxCore", tex["core"])
    mat_metal = make_pbr_material("Mat_Gunmetal", tex["metal"], metallic=0.78)
    mat_beacon = make_beacon_material("Mat_BeaconAmber", (1.0, 0.58, 0.10, 1.0), strength=2.4)
    mat_led = make_beacon_material("Mat_StatusCyan", (0.15, 0.95, 0.72, 1.0), strength=1.8)

    bb = build_black_box([mat_core, mat_metal, mat_beacon, mat_led])
    glb_path = os.path.join(MODELS_DIR, "prop_black_box.glb")
    export_glb(bb, glb_path)
    print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
