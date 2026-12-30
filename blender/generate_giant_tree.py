"""Colossal Alien Titan-Fan Tree generator for Ekspedisi Katai Merah.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_giant_tree.py

Generates:
    - 128x128 Closest-ready bark, canopy, and hanging pod textures in assets/textures/
    - Editable Blender file: blender/giant_tree.blend
    - Game-ready GLB (~16.5 m tall) with trunk & buttress colliders: assets/models/flora_giant_tree_01.glb
"""

import math
import os
import random
import struct
import zlib
import bpy
import bmesh
from mathutils import Matrix, Vector


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "giant_tree.blend")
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


def generate_textures() -> dict[str, dict[str, bpy.types.Image]]:
    sz = 128

    # 1. Ancient Alien Chitin-Bark (deep plum-obsidian furrowed bark with ashen-grey crust ridges)
    alb_b, rgh_b, hgt_b = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # 2. Dark Obsidian-Teal Canopy Fronds (striated ribs + subtle mineral sheen)
    alb_c, rgh_c, hgt_c = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4

            # Bark vertical fissures + crusty plates
            warp = tile_fbm(u, v, 4, 2, 501) * 0.14
            furrow = abs(math.sin((u + warp) * math.pi * 10.0))
            plate = tile_fbm(u, v * 0.5, 10, 3, 523)
            lichen = 1.0 if tile_fbm(u, v, 12, 2, 547) > 0.72 else 0.0
            hb = clamp01(furrow * 0.62 + plate * 0.28 + lichen * 0.15)
            hgt_b[y * sz + x] = hb

            cr = lerp(0.08, 0.22, hb) + lichen * 0.10
            cg = lerp(0.05, 0.14, hb) + lichen * 0.09
            cb = lerp(0.09, 0.20, hb) + lichen * 0.11
            alb_b[idx] = clamp01(cr)
            alb_b[idx + 1] = clamp01(cg)
            alb_b[idx + 2] = clamp01(cb)
            alb_b[idx + 3] = 1.0
            rb = clamp01(0.88 - hb * 0.25)
            rgh_b[idx] = rgh_b[idx + 1] = rgh_b[idx + 2] = rb
            rgh_b[idx + 3] = 1.0

            # Canopy veined fronds
            vein = abs(math.sin(u * math.pi * 12.0 + math.sin(v * math.pi * 4.0) * 0.6))
            mottle = tile_fbm(u, v, 8, 3, 607)
            hc = clamp01(vein * 0.55 + mottle * 0.45)
            hgt_c[y * sz + x] = hc

            alb_c[idx] = clamp01(0.045 + hc * 0.06)
            alb_c[idx + 1] = clamp01(0.055 + hc * 0.11)
            alb_c[idx + 2] = clamp01(0.085 + hc * 0.12)
            alb_c[idx + 3] = 1.0
            rc = clamp01(0.74 - vein * 0.18)
            rgh_c[idx] = rgh_c[idx + 1] = rgh_c[idx + 2] = rc
            rgh_c[idx + 3] = 1.0

    return {
        "bark": {
            "albedo": save_rgba_png("giant_bark_albedo", sz, alb_b, "sRGB"),
            "rough": save_rgba_png("giant_bark_rough", sz, rgh_b, "Non-Color"),
            "normal": save_rgba_png("giant_bark_normal", sz, heightmap_to_normal_rgba(hgt_b, sz, 4.0), "Non-Color"),
        },
        "canopy": {
            "albedo": save_rgba_png("giant_canopy_albedo", sz, alb_c, "sRGB"),
            "rough": save_rgba_png("giant_canopy_rough", sz, rgh_c, "Non-Color"),
            "normal": save_rgba_png("giant_canopy_normal", sz, heightmap_to_normal_rgba(hgt_c, sz, 3.2), "Non-Color"),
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
        bsdf.inputs["Roughness"].default_value = 0.28
        bsdf.inputs["Emission Color"].default_value = color
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def sweep_tube(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    points: list[Vector],
    radii: list[float],
    sides: int,
    mat_index: int,
    twist_rate: float = 0.0,
    rib_amp: float = 0.0,
    rib_freq: int = 5,
    cap_end: bool = True,
) -> None:
    rings: list[list[bmesh.types.BMVert]] = []
    n_pts = len(points)

    for i, pt in enumerate(points):
        if i == 0:
            tangent = (points[1] - points[0]).normalized()
        elif i == n_pts - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            tangent = (points[i + 1] - points[i - 1]).normalized()

        ref = Vector((0.0, 1.0, 0.0)) if abs(tangent.y) < 0.9 else Vector((1.0, 0.0, 0.0))
        binorm = tangent.cross(ref).normalized()
        norm = binorm.cross(tangent).normalized()

        r = radii[i]
        ring: list[bmesh.types.BMVert] = []
        v_coord = (i / max(1, n_pts - 1)) * 3.0
        for s in range(sides):
            ang = (s / sides) * math.tau + i * twist_rate
            rib = 1.0 + rib_amp * math.cos(ang * rib_freq)
            offset = (norm * math.cos(ang) + binorm * math.sin(ang)) * (r * rib)
            ring.append(bm.verts.new(pt + offset))
        rings.append(ring)

        if i > 0:
            prev_ring = rings[i - 1]
            v_prev = ((i - 1) / max(1, n_pts - 1)) * 3.0
            for s in range(sides):
                s_next = (s + 1) % sides
                f = bm.faces.new((prev_ring[s], prev_ring[s_next], ring[s_next], ring[s]))
                f.material_index = mat_index
                f.smooth = True
                u0 = s / sides
                u1 = (s + 1) / sides
                uvs = [(u0, v_prev), (u1, v_prev), (u1, v_coord), (u0, v_coord)]
                for lp, uv in zip(f.loops, uvs):
                    lp[uv_layer].uv = uv

    if cap_end and rings:
        f_end = bm.faces.new(rings[-1])
        f_end.material_index = mat_index
        f_end.smooth = True


def add_fan_canopy_plate(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    center: Vector,
    forward_dir: Vector,
    length: float,
    width: float,
    arch: float,
    droop: float,
    mat_index: int,
    seed: int,
) -> None:
    """Create a large cupped, jagged alien frond canopy shelf."""
    rng = random.Random(seed)
    fwd = Vector((forward_dir.x, forward_dir.y, 0.0)).normalized()
    side = Vector((-fwd.y, fwd.x, 0.0)).normalized()

    segs_u = 6
    segs_v = 6
    grid: list[list[bmesh.types.BMVert]] = []
    for iv in range(segs_v + 1):
        v = iv / segs_v  # 0 at branch anchor, 1 at outer rim
        row: list[bmesh.types.BMVert] = []
        # Broad flared palm/fan profile
        span = width * (0.28 + 0.85 * math.sin(v * math.pi * 0.72))
        for iu in range(segs_u + 1):
            u = (iu / segs_u) * 2.0 - 1.0  # -1 .. +1 across width
            jag = 1.0 + (rng.uniform(-0.14, 0.14) if iv == segs_v else 0.0)
            dist = v * length * jag
            lat = u * span
            # Gentle upward arch then outer downward droop + subtle cupping
            z_off = math.sin(v * math.pi * 0.8) * arch - (v * v) * droop + (u * u) * 0.25 * v
            pos = center + fwd * dist + side * lat + Vector((0.0, 0.0, z_off + forward_dir.z * dist * 0.35))
            row.append(bm.verts.new(pos))
        grid.append(row)

    for iv in range(segs_v):
        for iu in range(segs_u):
            f = bm.faces.new((grid[iv][iu], grid[iv][iu + 1], grid[iv + 1][iu + 1], grid[iv + 1][iu]))
            f.material_index = mat_index
            f.smooth = True
            uvs = [
                (iu / segs_u, iv / segs_v),
                ((iu + 1) / segs_u, iv / segs_v),
                ((iu + 1) / segs_u, (iv + 1) / segs_v),
                (iu / segs_u, (iv + 1) / segs_v),
            ]
            for lp, uv in zip(f.loops, uvs):
                lp[uv_layer].uv = uv

    # Give thin structural thickness so undersides catch flashlight beams from below!
    # We'll solidify slightly via extruded bottom vertices or double faces; simplest clean way is solidify bmesh?
    # Actually keeping faces + backface-friendly slight downward skirt rim? Wait: let's mirror bottom face shell cleanly!
    bot_grid: list[list[bmesh.types.BMVert]] = []
    thickness = 0.14
    for iv in range(segs_v + 1):
        row_b: list[bmesh.types.BMVert] = []
        for iu in range(segs_u + 1):
            t_edge = (iv == segs_v or iu == 0 or iu == segs_u)
            drop = 0.05 if t_edge else thickness * (1.0 - (iv / segs_v) * 0.65)
            row_b.append(bm.verts.new(grid[iv][iu].co - Vector((0.0, 0.0, drop))))
        bot_grid.append(row_b)

    for iv in range(segs_v):
        for iu in range(segs_u):
            f = bm.faces.new((bot_grid[iv][iu], bot_grid[iv + 1][iu], bot_grid[iv + 1][iu + 1], bot_grid[iv][iu + 1]))
            f.material_index = mat_index
            f.smooth = True
            uvs = [
                (iu / segs_u, iv / segs_v),
                (iu / segs_u, (iv + 1) / segs_v),
                ((iu + 1) / segs_u, (iv + 1) / segs_v),
                ((iu + 1) / segs_u, iv / segs_v),
            ]
            for lp, uv in zip(f.loops, uvs):
                lp[uv_layer].uv = uv


def add_hanging_pod(bm: bmesh.types.BMesh, uv_layer: bmesh.types.BMLayerItem, anchor: Vector, drop_len: float, seed: int) -> None:
    """Thin hanging tendril ending in a glowing alien lantern pod."""
    rng = random.Random(seed)
    sway_x = rng.uniform(-0.18, 0.18)
    sway_y = rng.uniform(-0.18, 0.18)
    stem_pts = [
        anchor,
        anchor + Vector((sway_x * 0.4, sway_y * 0.4, -drop_len * 0.45)),
        anchor + Vector((sway_x, sway_y, -drop_len)),
    ]
    sweep_tube(bm, uv_layer, stem_pts, [0.055, 0.035, 0.028], sides=6, mat_index=0, cap_end=False)

    pod_center = stem_pts[-1] + Vector((0.0, 0.0, -0.22))
    res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.22)
    vset = set(res["verts"])
    xform = Matrix.Translation(pod_center) @ Matrix.Diagonal((0.78, 0.78, 1.35, 1.0))
    for v in vset:
        v.co = xform @ v.co
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = 2
            f.smooth = True
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.5)


def add_capsule_box_collider(name: str, size: tuple[float, float, float], center: tuple[float, float, float], parent: bpy.types.Object) -> None:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    xform = Matrix.Translation(center) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    for v in bm.verts:
        v.co = xform @ v.co
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name + "-convcolonly", mesh)
    obj.parent = parent
    bpy.context.scene.collection.objects.link(obj)


def build_giant_tree(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Build ~16.5m colossal alien tree with 5 buttress roots, gnarled boughs, layered canopy fans, and hanging pods."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Massive Gnarled Main Trunk (Z = -0.35 .. 11.4 m)
    trunk_pts = [
        Vector((0.0, 0.0, -0.35)),
        Vector((0.12, -0.08, 2.0)),
        Vector((0.28, 0.14, 4.6)),
        Vector((-0.08, 0.25, 7.3)),
        Vector((-0.24, 0.06, 9.6)),
        Vector((-0.12, -0.08, 11.6)),
    ]
    trunk_radii = [1.18, 0.96, 0.80, 0.68, 0.55, 0.40]
    sweep_tube(bm, uv_layer, trunk_pts, trunk_radii, sides=12, mat_index=0, twist_rate=0.14, rib_amp=0.10, rib_freq=5)

    # 2. Five Massive Arching Buttress Roots gripping the terrain
    root_angles = [0.15, 1.40, 2.68, 3.92, 5.15]
    for idx_r, ang in enumerate(root_angles):
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        side = Vector((-d.y, d.x, 0.0))
        r_pts = [
            Vector((0.0, 0.0, 3.2 - (idx_r % 2) * 0.4)) + d * 0.55,
            d * 1.35 + side * (0.18 if idx_r % 2 == 0 else -0.18) + Vector((0.0, 0.0, 1.9)),
            d * 2.35 + Vector((0.0, 0.0, 0.65)),
            d * 3.15 + Vector((0.0, 0.0, -0.45)),
        ]
        sweep_tube(bm, uv_layer, r_pts, [0.58, 0.46, 0.34, 0.22], sides=8, mat_index=0, rib_amp=0.06, rib_freq=3)

    # 3. Five Sweeping Titan Boughs + Two Canopy Crown Tiers + Hanging Pods
    bough_specs = [
        # (yaw_rad, start_z, reach, top_z, canopy_len, canopy_w)
        (0.25, 8.8, 5.4, 13.8, 5.8, 4.4),
        (1.52, 9.4, 5.9, 14.9, 6.2, 4.8),
        (2.85, 8.5, 5.1, 13.2, 5.4, 4.2),
        (4.10, 9.8, 5.6, 15.2, 6.0, 4.5),
        (5.28, 9.0, 4.9, 14.0, 5.3, 4.0),
    ]
    for b_idx, (yaw, sz_pt, reach, top_z, c_len, c_w) in enumerate(bough_specs):
        d = Vector((math.cos(yaw), math.sin(yaw), 0.0))
        side = Vector((-d.y, d.x, 0.0))
        b_pts = [
            Vector((-0.14, 0.08, sz_pt)),
            d * (reach * 0.36) + side * (0.35 if b_idx % 2 == 0 else -0.35) + Vector((0.0, 0.0, sz_pt + 1.6)),
            d * (reach * 0.74) + Vector((0.0, 0.0, lerp(sz_pt, top_z, 0.65))),
            d * reach + Vector((0.0, 0.0, top_z)),
        ]
        sweep_tube(bm, uv_layer, b_pts, [0.44, 0.34, 0.24, 0.16], sides=8, mat_index=0, twist_rate=0.08)

        # Primary outer canopy fan on bough tip
        tip = b_pts[-1]
        add_fan_canopy_plate(
            bm, uv_layer, tip - d * 0.8, Vector((d.x, d.y, 0.18)),
            length=c_len, width=c_w, arch=1.15, droop=1.45, mat_index=1, seed=700 + b_idx * 17,
        )
        # Hanging lantern pods underneath each major bough
        add_hanging_pod(bm, uv_layer, b_pts[2] + Vector((0.0, 0.0, -0.15)), drop_len=2.1 + (b_idx % 2) * 0.6, seed=810 + b_idx)
        add_hanging_pod(bm, uv_layer, tip + Vector((0.0, 0.0, -0.2)), drop_len=1.6 + (b_idx % 3) * 0.45, seed=840 + b_idx)

    # 4. Upper Apex Crown Canopy Plates (Z = 14.8 .. 16.8 m)
    crown_top = Vector((-0.12, -0.06, 11.4))
    apex_pts = [
        crown_top,
        Vector((0.05, 0.10, 13.6)),
        Vector((0.0, 0.0, 15.8)),
    ]
    sweep_tube(bm, uv_layer, apex_pts, [0.40, 0.28, 0.14], sides=8, mat_index=0)
    for c_idx in range(4):
        c_ang = c_idx * (math.tau / 4.0) + 0.55
        cd = Vector((math.cos(c_ang), math.sin(c_ang), 0.22))
        add_fan_canopy_plate(
            bm, uv_layer, apex_pts[-1] - Vector((0.0, 0.0, 0.4)), cd,
            length=5.0, width=3.9, arch=1.25, droop=1.2, mat_index=1, seed=900 + c_idx * 13,
        )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("flora_giant_tree_01_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("flora_giant_tree_01", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    # 5. Walkable-gap trunk & buttress colliders
    add_capsule_box_collider("GiantTrunkCol", (1.75, 1.75, 10.5), (0.08, 0.05, 5.2), obj)
    for idx_r, ang in enumerate(root_angles):
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        add_capsule_box_collider(
            f"GiantRootCol_{idx_r}",
            (0.95, 0.95, 2.2),
            (d.x * 1.45, d.y * 1.45, 0.95),
            obj,
        )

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

    mat_bark = make_pbr_material("Mat_GiantBark", tex["bark"], metallic=0.05)
    mat_canopy = make_pbr_material("Mat_GiantCanopy", tex["canopy"], metallic=0.08)
    mat_pod = make_emissive_material("Mat_GiantPodGlow", (0.14, 0.92, 0.78, 1.0), strength=1.9)

    tree = build_giant_tree([mat_bark, mat_canopy, mat_pod])
    glb_path = os.path.join(MODELS_DIR, "flora_giant_tree_01.glb")
    export_glb(tree, glb_path)
    print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
