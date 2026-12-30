"""Retro-gritty SAR Pressurized Oxygen Canister generator for Ekspedisi Katai Merah.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_oxygen_canister.py

Generates:
    - 128x128 Closest-ready tank & valve textures in assets/textures/
    - Editable Blender file: blender/oxygen_canister.blend
    - Game-ready GLB: assets/models/prop_oxygen_canister.glb (centered at Z = 0, total height 0.42 m)
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "oxygen_canister.blend")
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

    # 1. Pressurized O2 Cylinder Paint (scuffed SAR cyan-teal + crisp white band + grime)
    alb_t, rgh_t, hgt_t = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # 2. Dark Gunmetal Collar, Base & Valve Hardware
    alb_m, rgh_m, hgt_m = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4

            grime = tile_fbm(u, v, 8, 3, 953)
            scratch = 1.0 if tile_fbm(u * 2.4, v * 0.8, 16, 2, 977) > 0.75 else 0.0
            white_band = (0.44 <= v <= 0.62)
            hazard = (0.20 <= v <= 0.28) and ((int((u + v) * 10.0) % 2) == 0)
            seam = (abs(v - 0.44) < 0.02 or abs(v - 0.62) < 0.02)

            ht = clamp01(0.60 - (0.25 if seam else 0.0) + scratch * 0.14)
            hgt_t[y * sz + x] = ht

            if scratch > 0.5:
                cr, cg, cb = 0.52, 0.55, 0.58
            elif hazard:
                cr, cg, cb = 0.10, 0.12, 0.14
            elif white_band:
                cr, cg, cb = 0.82, 0.86, 0.88
            else:
                cr, cg, cb = 0.10, 0.56, 0.74  # Pressurized Oxygen Teal-Cyan

            shade = lerp(0.76, 1.06, grime) * (0.72 if seam else 1.0)
            alb_t[idx] = clamp01(cr * shade)
            alb_t[idx + 1] = clamp01(cg * shade)
            alb_t[idx + 2] = clamp01(cb * shade)
            alb_t[idx + 3] = 1.0
            rt = clamp01(0.38 + (1.0 - grime) * 0.24 - scratch * 0.16)
            rgh_t[idx] = rgh_t[idx + 1] = rgh_t[idx + 2] = rt
            rgh_t[idx + 3] = 1.0

            rib = 1.0 if (int(u * 24) % 2 == 0) else 0.68
            hm = clamp01(0.46 + 0.28 * rib + scratch * 0.12)
            hgt_m[y * sz + x] = hm
            mv = lerp(0.12, 0.22, grime) * rib + scratch * 0.12
            alb_m[idx] = clamp01(mv * 0.96)
            alb_m[idx + 1] = clamp01(mv * 0.99)
            alb_m[idx + 2] = clamp01(mv * 1.05)
            alb_m[idx + 3] = 1.0
            rm = clamp01(0.56 - scratch * 0.22)
            rgh_m[idx] = rgh_m[idx + 1] = rgh_m[idx + 2] = rm
            rgh_m[idx + 3] = 1.0

    return {
        "tank": {
            "albedo": save_rgba_png("o2_tank_albedo", sz, alb_t, "sRGB"),
            "rough": save_rgba_png("o2_tank_rough", sz, rgh_t, "Non-Color"),
            "normal": save_rgba_png("o2_tank_normal", sz, heightmap_to_normal_rgba(hgt_t, sz, 2.8), "Non-Color"),
        },
        "metal": {
            "albedo": save_rgba_png("o2_metal_albedo", sz, alb_m, "sRGB"),
            "rough": save_rgba_png("o2_metal_rough", sz, rgh_m, "Non-Color"),
            "normal": save_rgba_png("o2_metal_normal", sz, heightmap_to_normal_rgba(hgt_m, sz, 3.2), "Non-Color"),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image], metallic: float = 0.45) -> bpy.types.Material:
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
        bsdf.inputs["Roughness"].default_value = 0.2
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
                    lp[uv_layer].uv = (p.x * 3.0 + 0.5, p.y * 3.0 + 0.5)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 3.0 + 0.5, p.z * 3.0 + 0.5)
                else:
                    lp[uv_layer].uv = (p.x * 3.0 + 0.5, p.z * 3.0 + 0.5)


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
                lp[uv_layer].uv = (math.atan2(p.y, p.x) / math.tau + 0.5, p.z * 2.4 + 0.5)


def build_oxygen_canister(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Build 0.16m diameter x 0.42m tall pressurized SAR O2 Canister centered at (0,0,0) -> bottom at Z=-0.21.

    Material indices:
      0 = Teal-cyan pressurized tank body
      1 = Gunmetal base ring, protective collar & valve
      2 = Glowing cyan pressure gauge / full charge indicator
      3 = Brass / amber release handwheel accent
    """
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Heavy Dark Rubberized Foot Boot (Z = -0.21 .. -0.17)
    add_cylinder(bm, uv_layer, 0.084, 0.082, 0.042, (0.0, 0.0, -0.189), (0.0, 0.0, 0.0), 12, mat_index=1)

    # 2. Main Pressurized Cylinder Body (Z = -0.17 .. +0.08) + Tapered Shoulder Dome (+0.08 .. +0.13)
    add_cylinder(bm, uv_layer, 0.078, 0.078, 0.252, (0.0, 0.0, -0.044), (0.0, 0.0, 0.0), 12, mat_index=0)
    add_cylinder(bm, uv_layer, 0.078, 0.046, 0.052, (0.0, 0.0, 0.106), (0.0, 0.0, 0.0), 12, mat_index=0)
    # Protective rubber bumper rings around tank waist
    for rz in (-0.11, 0.05):
        add_cylinder(bm, uv_layer, 0.081, 0.081, 0.014, (0.0, 0.0, rz), (0.0, 0.0, 0.0), 12, mat_index=1)

    # 3. Brass/Steel Valve Neck, Nozzle & Handwheel (Z = +0.13 .. +0.20)
    add_cylinder(bm, uv_layer, 0.024, 0.022, 0.055, (0.0, 0.0, 0.155), (0.0, 0.0, 0.0), 8, mat_index=1)
    # Top release handwheel
    add_cylinder(bm, uv_layer, 0.042, 0.042, 0.014, (0.0, 0.0, 0.194), (0.0, 0.0, 0.0), 8, mat_index=3)
    # Front hose/coupler port (-Y Blender -> +Z Godot)
    add_cylinder(bm, uv_layer, 0.016, 0.014, 0.036, (0.0, -0.032, 0.156), (math.pi * 0.5, 0.0, 0.0), 8, mat_index=1)

    # 4. Protective Carry Shroud / Collar Guard & Glowing O2 Pressure Gauge
    for gx in (-0.056, 0.056):
        add_box(bm, uv_layer, (0.016, 0.022, 0.088), (gx, 0.0, 0.156), mat_index=1, bevel_width=0.003)
    add_box(bm, uv_layer, (0.128, 0.024, 0.018), (0.0, 0.034, 0.195), mat_index=1, bevel_width=0.003)
    # Circular pressure gauge facing front (-Y Blender -> +Z Godot)
    add_cylinder(bm, uv_layer, 0.024, 0.024, 0.016, (0.028, -0.032, 0.168), (math.pi * 0.5, 0.0, 0.0), 10, mat_index=1)
    add_cylinder(bm, uv_layer, 0.017, 0.017, 0.006, (0.028, -0.040, 0.168), (math.pi * 0.5, 0.0, 0.0), 10, mat_index=2)
    # Vertical glowing pressure level bar on front tank body
    add_box(bm, uv_layer, (0.018, 0.012, 0.085), (0.0, -0.077, 0.015), mat_index=2)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_oxygen_canister_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_oxygen_canister", mesh)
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

    mat_tank = make_pbr_material("Mat_O2Tank", tex["tank"], metallic=0.35)
    mat_metal = make_pbr_material("Mat_O2Metal", tex["metal"], metallic=0.65)
    mat_gauge = make_emissive_material("Mat_O2GaugeGlow", (0.18, 0.92, 1.0, 1.0), strength=2.6)
    mat_wheel = make_emissive_material("Mat_O2ValveAccent", (0.90, 0.56, 0.12, 1.0), strength=0.0)

    canister = build_oxygen_canister([mat_tank, mat_metal, mat_gauge, mat_wheel])
    glb_path = os.path.join(MODELS_DIR, "prop_oxygen_canister.glb")
    export_glb(canister, glb_path)
    print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
