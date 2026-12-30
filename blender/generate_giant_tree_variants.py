"""Colossal Alien Giant Tree Variants (02 Parasol Canopy + 03 Towering Spire Conifer) for Ekspedisi Katai Merah.

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_giant_tree_variants.py

Generates:
    - 128x128 Closest-filtered bark & canopy textures in assets/textures/
    - Editable Blender file: blender/giant_tree_variants.blend
    - Game-ready GLBs with trunk & root colliders in assets/models/:
        * flora_giant_tree_02.glb  (~18.5 m Tiered Parasol Umbrella Giant, crimson-indigo caps & amber bio-glands)
        * flora_giant_tree_03.glb  (~21.2 m Towering Alien Conifer Spire, multi-tier sweeping whorls & cyan pods)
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
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "giant_tree_variants.blend")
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

    # V2 Bark: Warm red-mahogany desert ironwood bark with pale ochre mineral streaks
    alb_b2, rgh_b2, hgt_b2 = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # V2 Canopy: Fluted crimson-plum parasol cap ribs with subtle copper sheen
    alb_c2, rgh_c2, hgt_c2 = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)

    # V3 Bark: Deep charcoal-violet cedar spire bark with cool silver fissures
    alb_b3, rgh_b3, hgt_b3 = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    # V3 Canopy: Rich dark emerald-cyan conifer needles with mottled rim sheen
    alb_c3, rgh_c3, hgt_c3 = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            idx = (y * sz + x) * 4

            # V2 Bark
            w2 = tile_fbm(u, v, 5, 2, 701) * 0.12
            fur2 = abs(math.sin((u + w2) * math.pi * 8.0))
            pl2 = tile_fbm(u, v * 0.4, 8, 3, 719)
            hb2 = clamp01(fur2 * 0.58 + pl2 * 0.42)
            hgt_b2[y * sz + x] = hb2
            alb_b2[idx] = clamp01(lerp(0.11, 0.28, hb2))
            alb_b2[idx + 1] = clamp01(lerp(0.06, 0.15, hb2))
            alb_b2[idx + 2] = clamp01(lerp(0.06, 0.14, hb2))
            alb_b2[idx + 3] = 1.0
            r2 = clamp01(0.86 - hb2 * 0.22)
            rgh_b2[idx] = rgh_b2[idx + 1] = rgh_b2[idx + 2] = r2
            rgh_b2[idx + 3] = 1.0

            # V2 Parasol Cap
            gill = abs(math.sin(u * math.pi * 16.0)) * 0.6 + tile_fbm(u, v, 6, 3, 743) * 0.4
            ring = math.sin(v * math.pi * 6.0) * 0.18 + 0.5
            hc2 = clamp01(gill * 0.72 + ring * 0.28)
            hgt_c2[y * sz + x] = hc2
            alb_c2[idx] = clamp01(0.08 + hc2 * 0.16)
            alb_c2[idx + 1] = clamp01(0.03 + hc2 * 0.06)
            alb_c2[idx + 2] = clamp01(0.07 + hc2 * 0.12)
            alb_c2[idx + 3] = 1.0
            rc2 = clamp01(0.76 - hc2 * 0.24)
            rgh_c2[idx] = rgh_c2[idx + 1] = rgh_c2[idx + 2] = rc2
            rgh_c2[idx + 3] = 1.0

            # V3 Bark
            w3 = tile_fbm(u, v, 6, 2, 809) * 0.10
            fur3 = abs(math.sin((u * 1.4 + w3) * math.pi * 11.0))
            pl3 = tile_fbm(u, v * 0.6, 12, 2, 829)
            hb3 = clamp01(fur3 * 0.66 + pl3 * 0.34)
            hgt_b3[y * sz + x] = hb3
            alb_b3[idx] = clamp01(lerp(0.06, 0.16, hb3))
            alb_b3[idx + 1] = clamp01(lerp(0.06, 0.15, hb3))
            alb_b3[idx + 2] = clamp01(lerp(0.09, 0.21, hb3))
            alb_b3[idx + 3] = 1.0
            r3 = clamp01(0.88 - hb3 * 0.20)
            rgh_b3[idx] = rgh_b3[idx + 1] = rgh_b3[idx + 2] = r3
            rgh_b3[idx + 3] = 1.0

            # V3 Conifer Needles
            needle = abs(math.sin((u + v * 0.35) * math.pi * 18.0))
            mot3 = tile_fbm(u, v, 10, 3, 863)
            hc3 = clamp01(needle * 0.52 + mot3 * 0.48)
            hgt_c3[y * sz + x] = hc3
            alb_c3[idx] = clamp01(0.03 + hc3 * 0.06)
            alb_c3[idx + 1] = clamp01(0.07 + hc3 * 0.13)
            alb_c3[idx + 2] = clamp01(0.08 + hc3 * 0.11)
            alb_c3[idx + 3] = 1.0
            rc3 = clamp01(0.72 - needle * 0.20)
            rgh_c3[idx] = rgh_c3[idx + 1] = rgh_c3[idx + 2] = rc3
            rgh_c3[idx + 3] = 1.0

    return {
        "v2_bark": {
            "albedo": save_rgba_png("giant_v2_bark_albedo", sz, alb_b2, "sRGB"),
            "rough": save_rgba_png("giant_v2_bark_rough", sz, rgh_b2, "Non-Color"),
            "normal": save_rgba_png("giant_v2_bark_normal", sz, heightmap_to_normal_rgba(hgt_b2, sz, 4.0), "Non-Color"),
        },
        "v2_canopy": {
            "albedo": save_rgba_png("giant_v2_canopy_albedo", sz, alb_c2, "sRGB"),
            "rough": save_rgba_png("giant_v2_canopy_rough", sz, rgh_c2, "Non-Color"),
            "normal": save_rgba_png("giant_v2_canopy_normal", sz, heightmap_to_normal_rgba(hgt_c2, sz, 3.2), "Non-Color"),
        },
        "v3_bark": {
            "albedo": save_rgba_png("giant_v3_bark_albedo", sz, alb_b3, "sRGB"),
            "rough": save_rgba_png("giant_v3_bark_rough", sz, rgh_b3, "Non-Color"),
            "normal": save_rgba_png("giant_v3_bark_normal", sz, heightmap_to_normal_rgba(hgt_b3, sz, 4.0), "Non-Color"),
        },
        "v3_canopy": {
            "albedo": save_rgba_png("giant_v3_canopy_albedo", sz, alb_c3, "sRGB"),
            "rough": save_rgba_png("giant_v3_canopy_rough", sz, rgh_c3, "Non-Color"),
            "normal": save_rgba_png("giant_v3_canopy_normal", sz, heightmap_to_normal_rgba(hgt_c3, sz, 3.2), "Non-Color"),
        },
    }


def make_pbr_material(name: str, tex_set: dict[str, bpy.types.Image]) -> bpy.types.Material:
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
    bsdf.inputs["Metallic"].default_value = 0.0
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
                u0, u1 = s / sides, (s + 1) / sides
                for lp, uv in zip(f.loops, [(u0, v_prev), (u1, v_prev), (u1, v_coord), (u0, v_coord)]):
                    lp[uv_layer].uv = uv

    if cap_end and rings:
        f_end = bm.faces.new(rings[-1])
        f_end.material_index = mat_index
        f_end.smooth = True


def add_umbrella_cap(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    center: Vector,
    radius: float,
    dome_h: float,
    thickness: float,
    mat_index: int,
    seed: int,
) -> None:
    """Fluted sculptural alien parasol umbrella cap with thick double-sided rim."""
    rng = random.Random(seed)
    n_ang = 16
    n_rad = 5
    top_rings: list[list[bmesh.types.BMVert]] = []
    bot_rings: list[list[bmesh.types.BMVert]] = []

    top_center = bm.verts.new(center + Vector((0.0, 0.0, dome_h)))
    bot_center = bm.verts.new(center + Vector((0.0, 0.0, dome_h - thickness * 1.45)))

    for ir in range(1, n_rad + 1):
        t = ir / n_rad
        r_ring_t: list[bmesh.types.BMVert] = []
        r_ring_b: list[bmesh.types.BMVert] = []
        z_arch = dome_h * math.cos(t * math.pi * 0.56) - (t * t) * (dome_h * 0.35)
        for ia in range(n_ang):
            ang = (ia / n_ang) * math.tau
            flute = 1.0 + 0.07 * math.sin(ang * 8.0) + (rng.uniform(-0.04, 0.04) if ir == n_rad else 0.0)
            rad = radius * t * flute
            rim_wave = math.sin(ang * 8.0) * 0.14 * t
            pos_t = center + Vector((math.cos(ang) * rad, math.sin(ang) * rad, z_arch + rim_wave))
            drop = thickness * (1.2 - 0.8 * t)
            pos_b = pos_t - Vector((0.0, 0.0, drop))
            r_ring_t.append(bm.verts.new(pos_t))
            r_ring_b.append(bm.verts.new(pos_b))
        top_rings.append(r_ring_t)
        bot_rings.append(r_ring_b)

    # Cap apex + underside hub
    for ia in range(n_ang):
        ia_n = (ia + 1) % n_ang
        ft = bm.faces.new((top_center, top_rings[0][ia], top_rings[0][ia_n]))
        ft.material_index = mat_index
        ft.smooth = True
        fb = bm.faces.new((bot_center, bot_rings[0][ia_n], bot_rings[0][ia]))
        fb.material_index = mat_index
        fb.smooth = True
        for lp in ft.loops:
            lp[uv_layer].uv = (ia / n_ang, 0.08)
        for lp in fb.loops:
            lp[uv_layer].uv = (ia / n_ang, 0.08)

    for ir in range(n_rad - 1):
        v0 = (ir + 1) / n_rad
        v1 = (ir + 2) / n_rad
        for ia in range(n_ang):
            ia_n = (ia + 1) % n_ang
            u0, u1 = ia / n_ang, (ia + 1) / n_ang
            ft = bm.faces.new((top_rings[ir][ia], top_rings[ir + 1][ia], top_rings[ir + 1][ia_n], top_rings[ir][ia_n]))
            ft.material_index = mat_index
            ft.smooth = True
            for lp, uv in zip(ft.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                lp[uv_layer].uv = uv
            fb = bm.faces.new((bot_rings[ir][ia], bot_rings[ir][ia_n], bot_rings[ir + 1][ia_n], bot_rings[ir + 1][ia]))
            fb.material_index = mat_index
            fb.smooth = True
            for lp, uv in zip(fb.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                lp[uv_layer].uv = uv

    # Outer skirt edge sealing top & bottom
    t_out, b_out = top_rings[-1], bot_rings[-1]
    for ia in range(n_ang):
        ia_n = (ia + 1) % n_ang
        fs = bm.faces.new((t_out[ia], b_out[ia], b_out[ia_n], t_out[ia_n]))
        fs.material_index = mat_index
        fs.smooth = False
        for lp in fs.loops:
            lp[uv_layer].uv = (ia / n_ang, 1.0)


def add_conifer_whorl_frond(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    anchor: Vector,
    fwd: Vector,
    length: float,
    width: float,
    droop: float,
    mat_index: int,
    seed: int,
) -> None:
    """Thick swept conifer bough-needle fan with curved tip and solid underside."""
    rng = random.Random(seed)
    fdir = Vector((fwd.x, fwd.y, 0.0)).normalized()
    sdir = Vector((-fdir.y, fdir.x, 0.0)).normalized()
    segs_u, segs_v = 5, 5
    top_grid: list[list[bmesh.types.BMVert]] = []
    bot_grid: list[list[bmesh.types.BMVert]] = []

    for iv in range(segs_v + 1):
        v = iv / segs_v
        span = width * (0.24 + 0.78 * (1.0 - v * 0.55) * math.sin(max(0.12, v * math.pi * 0.75)))
        row_t: list[bmesh.types.BMVert] = []
        row_b: list[bmesh.types.BMVert] = []
        for iu in range(segs_u + 1):
            u = (iu / segs_u) * 2.0 - 1.0
            jag = 1.0 + (rng.uniform(-0.10, 0.12) if iv == segs_v else 0.0)
            dist = v * length * jag
            lat = u * span
            z_off = -v * droop + math.sin(v * math.pi) * 0.42 + (u * u) * 0.18 * v
            pos = anchor + fdir * dist + sdir * lat + Vector((0.0, 0.0, z_off + fwd.z * dist * 0.25))
            drop = 0.06 if (iv == segs_v or iu == 0 or iu == segs_u) else 0.16
            row_t.append(bm.verts.new(pos))
            row_b.append(bm.verts.new(pos - Vector((0.0, 0.0, drop))))
        top_grid.append(row_t)
        bot_grid.append(row_b)

    for iv in range(segs_v):
        for iu in range(segs_u):
            ft = bm.faces.new((top_grid[iv][iu], top_grid[iv][iu + 1], top_grid[iv + 1][iu + 1], top_grid[iv + 1][iu]))
            ft.material_index = mat_index
            ft.smooth = True
            fb = bm.faces.new((bot_grid[iv][iu], bot_grid[iv + 1][iu], bot_grid[iv + 1][iu + 1], bot_grid[iv][iu + 1]))
            fb.material_index = mat_index
            fb.smooth = True
            uvs = [
                (iu / segs_u, iv / segs_v),
                ((iu + 1) / segs_u, iv / segs_v),
                ((iu + 1) / segs_u, (iv + 1) / segs_v),
                (iu / segs_u, (iv + 1) / segs_v),
            ]
            for lp, uv in zip(ft.loops, uvs):
                lp[uv_layer].uv = uv
            for lp, uv in zip(fb.loops, uvs):
                lp[uv_layer].uv = uv


def add_glow_bulb(bm: bmesh.types.BMesh, uv_layer: bmesh.types.BMLayerItem, pos: Vector, radius: float, mat_index: int) -> None:
    res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius)
    vset = set(res["verts"])
    xform = Matrix.Translation(pos) @ Matrix.Diagonal((0.85, 0.85, 1.35, 1.0))
    for v in vset:
        v.co = xform @ v.co
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_index
            f.smooth = True
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.5)


def add_box_collider(name: str, size: tuple[float, float, float], center: tuple[float, float, float], parent: bpy.types.Object) -> None:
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


def build_parasol_giant(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Variant 02: ~18.5 m Tiered Parasol Umbrella Giant with twisted split limbs, crimson caps, & amber bio-glands."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Sculpted curved lower trunk rising to fork (Z = -0.35 .. 10.2 m)
    trunk_pts = [
        Vector((0.0, 0.0, -0.35)),
        Vector((-0.14, 0.10, 2.2)),
        Vector((0.18, 0.22, 5.2)),
        Vector((0.05, -0.05, 8.2)),
        Vector((-0.10, 0.0, 10.4)),
    ]
    sweep_tube(bm, uv_layer, trunk_pts, [1.26, 0.94, 0.78, 0.66, 0.54], sides=12, mat_index=0, twist_rate=0.16, rib_amp=0.11, rib_freq=6)

    # 6 sweeping root buttresses
    for i in range(6):
        ang = i * (math.tau / 6.0) + 0.35
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        r_pts = [
            d * 0.58 + Vector((0.0, 0.0, 2.8 - (i % 2) * 0.45)),
            d * 1.48 + Vector((0.0, 0.0, 1.45)),
            d * 2.65 + Vector((0.0, 0.0, -0.42)),
        ]
        sweep_tube(bm, uv_layer, r_pts, [0.54, 0.36, 0.19], sides=8, mat_index=0, rib_amp=0.05, rib_freq=3)

    # Three towering offset Umbrella Parasol Boughs at different heights!
    # (cap_center, radius, dome_h, stem_start_z, amber_pod_count)
    tier_specs = [
        (Vector((2.85, -1.65, 13.4)), 4.65, 1.45, 9.2, 4),
        (Vector((-2.95, 1.80, 15.6)), 4.10, 1.35, 9.8, 3),
        (Vector((0.25, 0.20, 18.2)), 5.35, 1.75, 10.2, 5),
    ]
    for tidx, (cap_c, rad, dome_h, st_z, n_pods) in enumerate(tier_specs):
        # Sweeping bough limb into cap center
        mid = Vector((cap_c.x * 0.48, cap_c.y * 0.48, lerp(st_z, cap_c.z, 0.56)))
        limb_pts = [Vector((-0.08, 0.0, st_z)), mid, cap_c + Vector((0.0, 0.0, 0.25))]
        sweep_tube(bm, uv_layer, limb_pts, [0.44, 0.33, 0.24], sides=8, mat_index=0, twist_rate=0.08)

        # Umbrella parasol cap
        add_umbrella_cap(bm, uv_layer, cap_c, rad, dome_h, thickness=0.38, mat_index=1, seed=1100 + tidx * 29)

        # Radial underside support ribs + hanging glowing amber spore-pods
        for r_idx in range(6):
            r_ang = r_idx * (math.tau / 6.0) + tidx * 0.42
            rd = Vector((math.cos(r_ang), math.sin(r_ang), 0.0))
            rib_pts = [
                cap_c - Vector((0.0, 0.0, 0.95)),
                cap_c + rd * (rad * 0.48) - Vector((0.0, 0.0, 0.15)),
                cap_c + rd * (rad * 0.82) - Vector((0.0, 0.0, 0.08)),
            ]
            sweep_tube(bm, uv_layer, rib_pts, [0.16, 0.11, 0.06], sides=6, mat_index=0, cap_end=False)
            if r_idx < n_pods:
                pod_anchor = cap_c + rd * (rad * 0.62) - Vector((0.0, 0.0, 0.18))
                drop = 0.85 + (r_idx % 2) * 0.45
                sweep_tube(bm, uv_layer, [pod_anchor, pod_anchor - Vector((0.0, 0.0, drop))], [0.04, 0.025], sides=5, mat_index=0, cap_end=False)
                add_glow_bulb(bm, uv_layer, pod_anchor - Vector((0.0, 0.0, drop + 0.16)), 0.22, mat_index=2)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("flora_giant_tree_02_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("flora_giant_tree_02", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    add_box_collider("GiantV2TrunkCol", (1.72, 1.72, 10.6), (0.04, 0.08, 5.2), obj)
    for i in range(6):
        ang = i * (math.tau / 6.0) + 0.35
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        add_box_collider(f"GiantV2RootCol_{i}", (0.85, 0.85, 2.0), (d.x * 1.45, d.y * 1.45, 0.9), obj)
    return obj


def build_conifer_spire_giant(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Variant 03: ~21.2 m Towering Alien Conifer / Redwood Spire with fluted trunk and 5 cascading frond whorls."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Tall tapered redwood-like trunk up to Z = 21.0 m
    trunk_pts = [
        Vector((0.0, 0.0, -0.35)),
        Vector((0.06, -0.04, 3.5)),
        Vector((-0.08, 0.08, 8.2)),
        Vector((-0.04, 0.02, 13.0)),
        Vector((0.04, -0.03, 17.5)),
        Vector((0.0, 0.0, 21.0)),
    ]
    sweep_tube(bm, uv_layer, trunk_pts, [1.08, 0.82, 0.64, 0.48, 0.30, 0.12], sides=12, mat_index=0, twist_rate=0.10, rib_amp=0.09, rib_freq=6)

    # Prop roots gripping base
    for i in range(5):
        ang = i * (math.tau / 5.0) + 0.22
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        r_pts = [
            d * 0.50 + Vector((0.0, 0.0, 2.6)),
            d * 1.35 + Vector((0.0, 0.0, 1.1)),
            d * 2.30 + Vector((0.0, 0.0, -0.40)),
        ]
        sweep_tube(bm, uv_layer, r_pts, [0.46, 0.30, 0.16], sides=7, mat_index=0)

    # 5 spiraling conifer whorls from Z = 7.4 m up to Z = 18.8 m
    whorl_tiers = [
        # (z_base, n_boughs, bough_len, bough_w, droop, yaw_off)
        (7.4, 7, 4.8, 2.7, 1.45, 0.15),
        (10.3, 6, 4.3, 2.4, 1.25, 0.68),
        (13.1, 6, 3.6, 2.1, 1.05, 0.28),
        (15.8, 5, 2.8, 1.7, 0.85, 0.85),
        (18.3, 4, 2.0, 1.3, 0.60, 0.40),
    ]
    for tidx, (wz, count, blen, bw, droop, y_off) in enumerate(whorl_tiers):
        for k in range(count):
            ang = y_off + (k / count) * math.tau
            d = Vector((math.cos(ang), math.sin(ang), 0.0))
            b_start = Vector((0.0, 0.0, wz)) + d * 0.25
            b_mid = b_start + d * (blen * 0.45) + Vector((0.0, 0.0, -droop * 0.25))
            b_tip = b_start + d * (blen * 0.88) + Vector((0.0, 0.0, -droop * 0.55))
            sweep_tube(bm, uv_layer, [b_start, b_mid, b_tip], [0.24 - tidx * 0.03, 0.16 - tidx * 0.02, 0.08], sides=6, mat_index=0)
            add_conifer_whorl_frond(
                bm, uv_layer,
                b_start + d * 0.35, Vector((d.x, d.y, -0.10)),
                length=blen, width=bw, droop=droop, mat_index=1, seed=1400 + tidx * 31 + k,
            )
            if tidx in (0, 2) and (k % 2 == 0):
                add_glow_bulb(bm, uv_layer, b_tip - Vector((0.0, 0.0, 0.32)), 0.19, mat_index=2)

    # Top spire plume cap at Z = 20.6..21.5 m
    for k in range(3):
        ang = k * (math.tau / 3.0) + 0.2
        add_conifer_whorl_frond(
            bm, uv_layer,
            Vector((0.0, 0.0, 20.4)), Vector((math.cos(ang), math.sin(ang), 0.35)),
            length=1.45, width=0.95, droop=0.35, mat_index=1, seed=1700 + k,
        )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("flora_giant_tree_03_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("flora_giant_tree_03", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    add_box_collider("GiantV3TrunkCol", (1.60, 1.60, 11.5), (0.0, 0.0, 5.7), obj)
    for i in range(5):
        ang = i * (math.tau / 5.0) + 0.22
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        add_box_collider(f"GiantV3RootCol_{i}", (0.80, 0.80, 1.9), (d.x * 1.35, d.y * 1.35, 0.85), obj)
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

    m_v2_bark = make_pbr_material("mat_giant_v2_bark", tex["v2_bark"])
    m_v2_canopy = make_pbr_material("mat_giant_v2_canopy", tex["v2_canopy"])
    m_v2_glow = make_emissive_material("mat_giant_v2_amber", (1.0, 0.64, 0.16, 1.0), 2.8)

    m_v3_bark = make_pbr_material("mat_giant_v3_bark", tex["v3_bark"])
    m_v3_canopy = make_pbr_material("mat_giant_v3_canopy", tex["v3_canopy"])
    m_v3_glow = make_emissive_material("mat_giant_v3_cyan", (0.18, 0.92, 0.98, 1.0), 2.6)

    t2 = build_parasol_giant([m_v2_bark, m_v2_canopy, m_v2_glow])
    t2.location = (0.0, 0.0, 0.0)
    export_glb(t2, os.path.join(MODELS_DIR, "flora_giant_tree_02.glb"))

    t3 = build_conifer_spire_giant([m_v3_bark, m_v3_canopy, m_v3_glow])
    t3.location = (18.0, 0.0, 0.0)
    t3_loc = t3.location.copy()
    t3.location = (0.0, 0.0, 0.0)
    export_glb(t3, os.path.join(MODELS_DIR, "flora_giant_tree_03.glb"))
    t3.location = t3_loc

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print("Exported Giant Tree Variants 02 & 03 successfully!")


if __name__ == "__main__":
    main()
