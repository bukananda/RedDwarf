"""Retro-gritty SAR Equipment & Flashlight Storage Rack generator for Dropship SAR.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_equipment_rack.py

Generates:
    - 128x128 Closest-ready industrial steel & gear textures in assets/textures/
    - Editable Blender file: blender/equipment_rack.blend
    - Game-ready GLB with multi-shelf `-convcolonly` colliders: assets/models/prop_equipment_rack.glb
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "equipment_rack.blend")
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

    # 1. Scuffed Industrial Dark Slate Frame & Shelves (grating ribs + bolts + wear)
    alb_f, rgh_f, hgt_f = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # 2. SAR Rescue-Orange & Gear Accents (painted lockers, medkit, hazard trim)
    alb_o, rgh_o, hgt_o = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4

            grime = tile_fbm(u, v, 8, 3, 733)
            scratch = 1.0 if tile_fbm(u * 2.2, v * 0.9, 16, 2, 751) > 0.75 else 0.0
            rib = 1.0 if (int(u * 24) % 2 == 0) else 0.65
            seam = (u < 0.06 or u > 0.94 or v < 0.06 or v > 0.94)

            hf = clamp01(0.48 + 0.28 * rib - (0.25 if seam else 0.0) + scratch * 0.14)
            hgt_f[y * sz + x] = hf
            shade_f = lerp(0.14, 0.25, grime) * lerp(0.84, 1.05, rib) + scratch * 0.16
            alb_f[idx] = clamp01(shade_f * 0.95)
            alb_f[idx + 1] = clamp01(shade_f * 0.98)
            alb_f[idx + 2] = clamp01(shade_f * 1.05)
            alb_f[idx + 3] = 1.0
            rf = clamp01(0.54 + (1.0 - grime) * 0.24 - scratch * 0.25)
            rgh_f[idx] = rgh_f[idx + 1] = rgh_f[idx + 2] = rf
            rgh_f[idx + 3] = 1.0

            # Rescue orange / amber gear casing
            stripe = (0.08 <= v <= 0.18) and ((int((u + v) * 8.0) % 2) == 0)
            ho = clamp01(0.58 - (0.25 if seam else 0.0) + scratch * 0.14)
            hgt_o[y * sz + x] = ho
            if stripe:
                cr, cg, cb = 0.10, 0.10, 0.11
            elif scratch > 0.5:
                cr, cg, cb = 0.48, 0.50, 0.54
            else:
                cr, cg, cb = 0.84, 0.34, 0.07
            mod = lerp(0.76, 1.06, grime) * (0.70 if seam else 1.0)
            alb_o[idx] = clamp01(cr * mod)
            alb_o[idx + 1] = clamp01(cg * mod)
            alb_o[idx + 2] = clamp01(cb * mod)
            alb_o[idx + 3] = 1.0
            ro = clamp01(0.44 + (1.0 - grime) * 0.25 - scratch * 0.20)
            rgh_o[idx] = rgh_o[idx + 1] = rgh_o[idx + 2] = ro
            rgh_o[idx + 3] = 1.0

    return {
        "frame": {
            "albedo": save_rgba_png("rack_frame_albedo", sz, alb_f, "sRGB"),
            "rough": save_rgba_png("rack_frame_rough", sz, rgh_f, "Non-Color"),
            "normal": save_rgba_png("rack_frame_normal", sz, heightmap_to_normal_rgba(hgt_f, sz, 3.2), "Non-Color"),
        },
        "gear": {
            "albedo": save_rgba_png("rack_gear_albedo", sz, alb_o, "sRGB"),
            "rough": save_rgba_png("rack_gear_rough", sz, rgh_o, "Non-Color"),
            "normal": save_rgba_png("rack_gear_normal", sz, heightmap_to_normal_rgba(hgt_o, sz, 3.0), "Non-Color"),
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
                    lp[uv_layer].uv = (p.x * 1.4 + 0.5, p.y * 1.4 + 0.5)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 1.4 + 0.5, p.z * 1.4 + 0.5)
                else:
                    lp[uv_layer].uv = (p.x * 1.4 + 0.5, p.z * 1.4 + 0.5)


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


def add_collider_box(parent: bpy.types.Object, name: str, size: tuple[float, float, float], center: tuple[float, float, float]) -> None:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    xform = Matrix.Translation(center) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    for v in bm.verts:
        v.co = xform @ v.co
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(f"{name}-convcolonly", mesh)
    obj.parent = parent
    bpy.context.scene.collection.objects.link(obj)


def build_equipment_rack(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Build 1.76m wide x 0.54m deep x 2.05m tall SAR Equipment Rack facing -Y (Godot +Z).

    Origin at bottom center (Z = 0 rests flush on cabin deck).
    Middle shelf top surface is at Z = 0.96 m for easy flashlight placement/grabbing.

    Material indices:
      0 = Industrial dark slate frame & shelves
      1 = Rescue orange equipment cases & trim
      2 = Cyan telemetry / charging strip glow
      3 = Emerald charging slot LED glow
    """
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Four Heavy Corner Uprights + Floor Skid Feet
    for ux in (-0.84, 0.84):
        for uy in (-0.23, 0.23):
            add_box(bm, uv_layer, (0.075, 0.075, 2.04), (ux, uy, 1.02), mat_index=0, bevel_width=0.008)
            add_box(bm, uv_layer, (0.11, 0.11, 0.045), (ux, uy, 0.0225), mat_index=1, bevel_width=0.006)

    # 2. Back Utility Panel & Vertical Reinforcement Ribs (+Y rear side)
    add_box(bm, uv_layer, (1.68, 0.04, 1.88), (0.0, 0.24, 1.04), mat_index=0, bevel_width=0.005)
    for rx in (-0.42, 0.0, 0.42):
        add_box(bm, uv_layer, (0.05, 0.06, 1.86), (rx, 0.22, 1.04), mat_index=0)

    # Side retaining guard bars so dropped equipment doesn't slide off ends
    for sx in (-0.84, 0.84):
        for gz in (0.34, 1.06, 1.66):
            add_box(bm, uv_layer, (0.04, 0.46, 0.04), (sx, 0.0, gz), mat_index=1, bevel_width=0.004)

    # 3. Three Heavy Shelf Decks (Bottom Z=0.22 top, Middle Z=0.96 top, Upper Z=1.54 top, Roof Cap Z=2.02)
    # Bottom shelf deck (Z = 0.16..0.22)
    add_box(bm, uv_layer, (1.72, 0.52, 0.06), (0.0, 0.0, 0.19), mat_index=0, bevel_width=0.008)
    # Middle Flashlight & Quick-Draw Dock Shelf (Z = 0.90..0.96)
    add_box(bm, uv_layer, (1.72, 0.54, 0.06), (0.0, 0.0, 0.93), mat_index=0, bevel_width=0.008)
    # Front lip & glowing charging dock bar along middle shelf
    add_box(bm, uv_layer, (1.64, 0.035, 0.035), (0.0, -0.255, 0.965), mat_index=1, bevel_width=0.004)
    # Two dedicated recessed magnetic flashlight charging cradles on right-center of middle shelf
    for cx in (-0.28, 0.14):
        add_box(bm, uv_layer, (0.28, 0.16, 0.018), (cx, -0.02, 0.969), mat_index=0, bevel_width=0.003)
        add_box(bm, uv_layer, (0.07, 0.025, 0.012), (cx, -0.105, 0.972), mat_index=3)

    # Upper shelf deck (Z = 1.48..1.54)
    add_box(bm, uv_layer, (1.72, 0.52, 0.06), (0.0, 0.0, 1.51), mat_index=0, bevel_width=0.008)
    # Top canopy header & subtle under-shelf warm/cyan work light bar (Z = 1.98..2.05)
    add_box(bm, uv_layer, (1.76, 0.54, 0.09), (0.0, 0.0, 2.005), mat_index=0, bevel_width=0.012)
    add_box(bm, uv_layer, (1.58, 0.04, 0.05), (0.0, -0.26, 2.005), mat_index=1, bevel_width=0.004)
    # Overhead & mid-bay LED light strips illuminating stored gear
    add_box(bm, uv_layer, (1.36, 0.06, 0.025), (0.0, -0.08, 1.468), mat_index=2)
    add_box(bm, uv_layer, (1.36, 0.06, 0.025), (0.0, -0.08, 1.948), mat_index=2)

    # 4. Pre-Stocked SAR Equipment Props (Medkit, O2 Canisters, Tether Reel, Telemetry Battery Pack)
    # Bottom Shelf: Heavy SAR Tether Spool & Rugged Orange Hardcase + Spare Battery Cell
    add_box(bm, uv_layer, (0.56, 0.36, 0.28), (-0.44, 0.02, 0.36), mat_index=1, bevel_width=0.018)
    add_box(bm, uv_layer, (0.24, 0.04, 0.06), (-0.44, -0.165, 0.40), mat_index=0, bevel_width=0.004)
    # Battery pack crate on bottom right
    add_box(bm, uv_layer, (0.42, 0.32, 0.26), (0.46, 0.02, 0.35), mat_index=0, bevel_width=0.012)
    add_box(bm, uv_layer, (0.14, 0.02, 0.08), (0.46, -0.145, 0.37), mat_index=2)
    # Middle Left: Empty utility pad ready for standalone prop_medkit.glb!
    # Middle Right: Open utility bay ready for standalone interactive Radar Tracker!

    # Upper Shelf: Open left bay for standalone interactive Oxygen Canisters + Spare Tool Crate
    add_box(bm, uv_layer, (0.58, 0.34, 0.24), (0.38, 0.02, 1.66), mat_index=1, bevel_width=0.015)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("prop_equipment_rack_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("prop_equipment_rack", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    # Individual `-convcolonly` shelf & frame colliders so dropped flashlights land on shelves!
    add_collider_box(obj, "Col_RackBottomShelf", (1.72, 0.52, 0.06), (0.0, 0.0, 0.19))
    add_collider_box(obj, "Col_RackMiddleShelf", (1.72, 0.54, 0.06), (0.0, 0.0, 0.93))
    add_collider_box(obj, "Col_RackUpperShelf", (1.72, 0.52, 0.06), (0.0, 0.0, 1.51))
    add_collider_box(obj, "Col_RackTopCap", (1.76, 0.54, 0.10), (0.0, 0.0, 2.00))
    add_collider_box(obj, "Col_RackBackWall", (1.72, 0.06, 2.02), (0.0, 0.24, 1.02))
    add_collider_box(obj, "Col_RackSideLeft", (0.10, 0.52, 2.02), (-0.84, 0.0, 1.02))
    add_collider_box(obj, "Col_RackSideRight", (0.10, 0.52, 2.02), (0.84, 0.0, 1.02))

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

    mat_frame = make_pbr_material("Mat_RackFrame", tex["frame"], metallic=0.65)
    mat_gear = make_pbr_material("Mat_RackGear", tex["gear"], metallic=0.28)
    mat_cyan = make_emissive_material("Mat_RackLightCyan", (0.55, 0.92, 1.0, 1.0), strength=2.4)
    mat_led = make_emissive_material("Mat_RackDockGreen", (0.20, 0.96, 0.45, 1.0), strength=2.2)

    rack = build_equipment_rack([mat_frame, mat_gear, mat_cyan, mat_led])
    glb_path = os.path.join(MODELS_DIR, "prop_equipment_rack.glb")
    export_glb(rack, glb_path)
    print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
