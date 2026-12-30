"""Giant Plains Sandworm asset generator for Ekspedisi Katai Merah.

Exports three modular .glb assets matching the game's retro-gritty PBR aesthetic:
  - assets/models/creature_sandworm_head.glb    (armored prow, glowing gullet & jagged mandibles)
  - assets/models/creature_sandworm_segment.glb (ribbed chitin body ring with dorsal ridge spines)
  - assets/models/creature_sandworm_mound.glb   (upturned crust slabs & heaving desert sand mound)

Blender orientation -> Godot glTF orientation:
  - +Y in Blender -> -Z in Godot (forward)
  - +Z in Blender -> +Y in Godot (up)

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_sandworm.py
"""

import math
import os
import random
import struct
import zlib
import bpy
import bmesh
from mathutils import Vector


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "sandworm.blend")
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
        total += tile_value_noise(u, v, p, seed + o * 97) * amp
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


def heightmap_to_normal_rgba(height: list[float], size: int, strength: float = 3.5) -> list[float]:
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


def generate_sandworm_textures() -> dict[str, dict[str, bpy.types.Image]]:
    sz = 128

    # 1. Desert-armored carapace (ribbed rust-tan & volcanic charcoal scales)
    a_alb, a_rgh, a_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # 2. Inner molten gullet & glowing seam veins (dark red-amber with ember fissures)
    f_alb, f_rgh, f_emi, f_hgt = (
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz),
    )
    # 3. Upturned desert crust soil for burrow mound waves
    s_alb, s_rgh, s_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            # Armored overlapping plates
            plate = abs(math.sin(v * math.pi * 8.0 + tile_fbm(u, v, 6, 2, 2201) * 0.85))
            scale = tile_fbm(u, v, 12, 3, 2219)
            ah = clamp01(plate * 0.62 + scale * 0.38)
            a_hgt[y * sz + x] = ah
            i = (y * sz + x) * 4
            a_alb[i] = clamp01(0.24 + plate * 0.28 + scale * 0.16)
            a_alb[i + 1] = clamp01(0.12 + plate * 0.14 + scale * 0.10)
            a_alb[i + 2] = clamp01(0.08 + plate * 0.08 + scale * 0.06)
            a_alb[i + 3] = 1.0
            ar = clamp01(0.84 - plate * 0.24 + (1.0 - scale) * 0.10)
            a_rgh[i] = a_rgh[i + 1] = a_rgh[i + 2] = ar
            a_rgh[i + 3] = 1.0

            # Fiery inner maw flesh & heat veins
            fn = tile_fbm(u, v, 8, 3, 2243)
            vein = clamp01(1.0 - abs(fn - 0.5) * 7.5)
            vein = vein * vein
            f_hgt[y * sz + x] = clamp01(fn * 0.65 + vein * 0.35)
            f_alb[i] = clamp01(0.32 + vein * 0.62)
            f_alb[i + 1] = clamp01(0.09 + vein * 0.24)
            f_alb[i + 2] = clamp01(0.04 + vein * 0.05)
            f_alb[i + 3] = 1.0
            f_emi[i] = clamp01(0.14 + vein * 0.85)
            f_emi[i + 1] = clamp01(0.03 + vein * 0.32)
            f_emi[i + 2] = clamp01(0.01 + vein * 0.04)
            f_emi[i + 3] = 1.0
            fr = clamp01(0.58 - vein * 0.28)
            f_rgh[i] = f_rgh[i + 1] = f_rgh[i + 2] = fr
            f_rgh[i + 3] = 1.0

            # Cracked red-brown desert soil matching Plains sand terrain
            sn = tile_fbm(u, v, 10, 4, 2287)
            crack = clamp01(abs(tile_fbm(u, v, 6, 2, 2299) - 0.5) * 5.0)
            sh = clamp01(sn * 0.68 + crack * 0.32)
            s_hgt[y * sz + x] = sh
            s_alb[i] = clamp01(0.22 + sh * 0.14)
            s_alb[i + 1] = clamp01(0.11 + sh * 0.08)
            s_alb[i + 2] = clamp01(0.08 + sh * 0.05)
            s_alb[i + 3] = 1.0
            s_rgh[i] = s_rgh[i + 1] = s_rgh[i + 2] = 0.96
            s_rgh[i + 3] = 1.0

    return {
        "armor": {
            "albedo": save_rgba_png("sandworm_armor_albedo", sz, a_alb, "sRGB"),
            "normal": save_rgba_png("sandworm_armor_normal", sz, heightmap_to_normal_rgba(a_hgt, sz, 3.8), "Non-Color"),
            "rough": save_rgba_png("sandworm_armor_rough", sz, a_rgh, "Non-Color"),
        },
        "flesh": {
            "albedo": save_rgba_png("sandworm_flesh_albedo", sz, f_alb, "sRGB"),
            "normal": save_rgba_png("sandworm_flesh_normal", sz, heightmap_to_normal_rgba(f_hgt, sz, 3.0), "Non-Color"),
            "rough": save_rgba_png("sandworm_flesh_rough", sz, f_rgh, "Non-Color"),
            "emissive": save_rgba_png("sandworm_flesh_emissive", sz, f_emi, "sRGB"),
        },
        "soil": {
            "albedo": save_rgba_png("sandworm_soil_albedo", sz, s_alb, "sRGB"),
            "normal": save_rgba_png("sandworm_soil_normal", sz, heightmap_to_normal_rgba(s_hgt, sz, 4.2), "Non-Color"),
            "rough": save_rgba_png("sandworm_soil_rough", sz, s_rgh, "Non-Color"),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image], emission_strength: float = 0.0) -> bpy.types.Material:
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

    if "emissive" in tex_set and emission_strength > 0.0:
        t_emi = add_tex(tex_set["emissive"], -560)
        nt.links.new(t_emi.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    bsdf.inputs["Specular IOR Level"].default_value = 0.35
    return mat


def make_solid_material(name: str, rgba: tuple[float, float, float, float], rough: float = 0.4, emit: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = rough
        if emit > 0.0:
            bsdf.inputs["Emission Color"].default_value = rgba
            bsdf.inputs["Emission Strength"].default_value = emit
    return mat


def add_lofted_tube(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    points: list[Vector],
    radii_xy: list[tuple[float, float]],
    sides: int,
    mat_index: int,
    rng: random.Random | None = None,
    wobble: float = 0.0,
    cap_front: bool = True,
    cap_back: bool = True,
) -> None:
    rings = []
    for i, pt in enumerate(points):
        if i < len(points) - 1:
            tangent = (points[i + 1] - pt).normalized()
        else:
            tangent = (pt - points[i - 1]).normalized()
        ref = Vector((1.0, 0.0, 0.0)) if abs(tangent.x) < 0.85 else Vector((0.0, 0.0, 1.0))
        binorm = tangent.cross(ref).normalized()
        norm = binorm.cross(tangent).normalized()

        rx, ry = radii_xy[i]
        ring = []
        for s in range(sides):
            ang = (2.0 * math.pi * s) / sides
            w = 1.0 + (rng.uniform(-wobble, wobble) if (rng and 0 < i < len(points) - 1) else 0.0)
            offset = (norm * (math.cos(ang) * rx) + binorm * (math.sin(ang) * ry)) * w
            ring.append(bm.verts.new(pt + offset))
        rings.append(ring)

    n_rings = len(rings)
    for i in range(n_rings - 1):
        r0, r1 = rings[i], rings[i + 1]
        v0, v1 = i / max(1, n_rings - 1), (i + 1) / max(1, n_rings - 1)
        for s in range(sides):
            ns = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))
            f.material_index = mat_index
            u0, u1 = s / sides, (s + 1) / sides
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u1, v0)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u0, v1)

    if rings and cap_back:
        fb = bm.faces.new(list(reversed(rings[0])))
        fb.material_index = mat_index
        for lp in fb.loops:
            lp[uv_layer].uv = (0.5, 0.0)
    if rings and cap_front:
        ft = bm.faces.new(rings[-1])
        ft.material_index = mat_index
        for lp in ft.loops:
            lp[uv_layer].uv = (0.5, 1.0)


def build_sandworm_head(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """mats: 0=armor, 1=flesh_glow, 2=tooth_bone, 3=gullet_core"""
    rng = random.Random(4101)
    root = bpy.data.objects.new("SandwormHeadRoot", None)
    bpy.context.scene.collection.objects.link(root)

    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Stepped armored collar & jaw hood facing +Y (which maps to -Z in Godot)
    hood_pts = [
        Vector((0.0, -0.95, 0.0)),
        Vector((0.0, -0.45, 0.0)),
        Vector((0.0, 0.10, 0.0)),
        Vector((0.0, 0.65, 0.0)),
        Vector((0.0, 1.08, 0.0)),
    ]
    hood_radii = [
        (1.58, 1.54),
        (1.76, 1.72),
        (1.88, 1.82),
        (1.72, 1.66),
        (1.38, 1.32),
    ]
    add_lofted_tube(bm, uv, hood_pts, hood_radii, sides=16, mat_index=0, rng=rng, wobble=0.05)

    # Flared overlapping armor lip & glowing inner throat ring
    lip_pts = [
        Vector((0.0, 0.85, 0.0)),
        Vector((0.0, 1.18, 0.0)),
        Vector((0.0, 1.02, 0.0)),
    ]
    lip_radii = [(1.12, 1.08), (1.35, 1.28), (0.88, 0.84)]
    add_lofted_tube(bm, uv, lip_pts, lip_radii, sides=14, mat_index=1, cap_back=False, cap_front=True)

    # Molten gullet sphere recessed deeper inside the open maw so inner fangs silhouette clearly
    gullet = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.82)
    for v in gullet["verts"]:
        v.co += Vector((0.0, 0.42, 0.0))
        for f in v.link_faces:
            f.material_index = 3

    # 4 massive curved outer armored mandibles
    for fi in range(4):
        ang = fi * (math.pi * 0.5) + math.pi * 0.25
        cx, cz = math.cos(ang), math.sin(ang)
        jaw_pts = [
            Vector((cx * 1.18, 0.72, cz * 1.14)),
            Vector((cx * 1.48, 1.24, cz * 1.44)),
            Vector((cx * 1.12, 1.82, cz * 1.08)),
            Vector((cx * 0.52, 2.22, cz * 0.50)),
        ]
        jaw_rad = [(0.34, 0.28), (0.28, 0.22), (0.17, 0.14), (0.04, 0.04)]
        add_lofted_tube(bm, uv, jaw_pts, jaw_rad, sides=7, mat_index=2)

    # 8 inner jagged bone fangs
    for ti in range(8):
        ang = ti * (2.0 * math.pi / 8.0)
        cx, cz = math.cos(ang), math.sin(ang)
        t_pts = [
            Vector((cx * 0.98, 0.92, cz * 0.95)),
            Vector((cx * 0.82, 1.32, cz * 0.80)),
            Vector((cx * 0.52, 1.56, cz * 0.50)),
        ]
        add_lofted_tube(bm, uv, t_pts, [(0.13, 0.11), (0.08, 0.07), (0.015, 0.015)], sides=5, mat_index=2)

    # Dorsal armor crest spines along top (+Z)
    for si in range(3):
        sy = -0.55 + si * 0.55
        sp_pts = [
            Vector((0.0, sy, 1.48)),
            Vector((0.0, sy - 0.18, 2.15)),
            Vector((0.0, sy - 0.42, 2.55)),
        ]
        add_lofted_tube(bm, uv, sp_pts, [(0.26, 0.18), (0.15, 0.10), (0.03, 0.03)], sides=6, mat_index=0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("SandwormHead_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("SandwormHead", mesh)
    obj.parent = root
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    return root


def build_sandworm_segment(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """mats: 0=armor, 1=flesh_glow"""
    rng = random.Random(4207)
    root = bpy.data.objects.new("SandwormSegmentRoot", None)
    bpy.context.scene.collection.objects.link(root)

    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Articulated outer chitin ring + slightly recessed glowing inter-segment membrane
    ring_pts = [
        Vector((0.0, -0.78, 0.0)),
        Vector((0.0, -0.45, 0.0)),
        Vector((0.0, 0.0, 0.0)),
        Vector((0.0, 0.45, 0.0)),
        Vector((0.0, 0.78, 0.0)),
    ]
    ring_radii = [
        (1.38, 1.34),
        (1.62, 1.56),
        (1.74, 1.68),
        (1.64, 1.58),
        (1.36, 1.32),
    ]
    add_lofted_tube(bm, uv, ring_pts, ring_radii, sides=14, mat_index=0, rng=rng, wobble=0.05)

    # Ventral & dorsal glowing membrane seam bands
    seam_pts = [Vector((0.0, -0.84, 0.0)), Vector((0.0, -0.68, 0.0))]
    add_lofted_tube(bm, uv, seam_pts, [(1.28, 1.24), (1.35, 1.30)], sides=12, mat_index=1)

    # Twin dorsal jagged armor spines
    for sx in (-0.36, 0.36):
        sp_pts = [
            Vector((sx, 0.05, 1.45)),
            Vector((sx * 1.15, -0.18, 2.02)),
            Vector((sx * 1.25, -0.40, 2.38)),
        ]
        add_lofted_tube(bm, uv, sp_pts, [(0.22, 0.16), (0.12, 0.09), (0.025, 0.025)], sides=6, mat_index=0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    mesh = bpy.data.meshes.new("SandwormSegment_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("SandwormSegment", mesh)
    obj.parent = root
    bpy.context.scene.collection.objects.link(obj)
    for m in mats[:2]:
        obj.data.materials.append(m)
    return root


def build_sandworm_mound(soil_mat: bpy.types.Material) -> bpy.types.Object:
    """Builds jagged upturned desert crust slabs + central pushed-up soil ridge."""
    rng = random.Random(4319)
    root = bpy.data.objects.new("SandwormMoundRoot", None)
    bpy.context.scene.collection.objects.link(root)

    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Central domed earth bulge (low wide sand wave that blends naturally with ground)
    dome = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.75)
    for v in dome["verts"]:
        v.co.z = max(-0.22, v.co.z * 0.36 + rng.uniform(-0.08, 0.10))
        v.co.x *= rng.uniform(0.92, 1.12)
        v.co.y *= rng.uniform(0.95, 1.18)
        for f in v.link_faces:
            f.material_index = 0

    # Upturned fractured crust slabs pushed outward along the burrow wave
    for i in range(6):
        ang = i * (2.0 * math.pi / 6.0) + rng.uniform(-0.2, 0.2)
        r = rng.uniform(1.15, 1.68)
        cx, cy = math.cos(ang) * r, math.sin(ang) * r
        slab = bmesh.ops.create_cube(bm, size=1.0)
        sx = rng.uniform(0.65, 1.05)
        sy = rng.uniform(0.50, 0.85)
        sz = rng.uniform(0.16, 0.26)
        tilt = rng.uniform(0.32, 0.62)
        for v in slab["verts"]:
            vx, vy, vz = v.co.x * sx, v.co.y * sy, v.co.z * sz
            rx = vx * math.cos(tilt) - vz * math.sin(tilt)
            rz = vx * math.sin(tilt) + vz * math.cos(tilt)
            wx = rx * math.cos(ang) - vy * math.sin(ang) + cx
            wy = rx * math.sin(ang) + vy * math.cos(ang) + cy
            v.co = Vector((wx, wy, rz + 0.14))
            for f in v.link_faces:
                f.material_index = 0

    # Generate simple planar UVs so rocky crust texture maps cleanly
    for f in bm.faces:
        f.smooth = False
        for lp in f.loops:
            c = lp.vert.co
            lp[uv].uv = (c.x * 0.25 + 0.5, c.y * 0.25 + 0.5)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("SandwormMound_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("SandwormMound", mesh)
    obj.parent = root
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(soil_mat)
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
    tex = generate_sandworm_textures()

    mat_armor = make_pbr_material("Mat_SandwormArmor", tex["armor"])
    mat_flesh = make_pbr_material("Mat_SandwormFlesh", tex["flesh"], emission_strength=0.9)
    mat_tooth = make_solid_material("Mat_SandwormTooth", (0.88, 0.80, 0.64, 1.0), rough=0.35)
    mat_gullet = make_solid_material("Mat_SandwormGullet", (1.0, 0.28, 0.06, 1.0), rough=0.3, emit=1.55)
    mat_soil = make_pbr_material("Mat_SandwormSoil", tex["soil"])

    head = build_sandworm_head([mat_armor, mat_flesh, mat_tooth, mat_gullet])
    seg = build_sandworm_segment([mat_armor, mat_flesh])
    mound = build_sandworm_mound(mat_soil)

    export_glb(head, os.path.join(MODELS_DIR, "creature_sandworm_head.glb"))
    export_glb(seg, os.path.join(MODELS_DIR, "creature_sandworm_segment.glb"))
    export_glb(mound, os.path.join(MODELS_DIR, "creature_sandworm_mound.glb"))
    print("Exported Sandworm .glb assets successfully.")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)


if __name__ == "__main__":
    main()
