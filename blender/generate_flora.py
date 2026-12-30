"""Retro-gritty (PS1/PS2 / Lethal Company-inspired) alien flora & texture generator.

Run headless:
    blender --background --python blender/generate_flora.py

Generates:
    - Low-res crunchy PNG textures (128x128 / 256x256) in assets/textures/
    - Editable Blender scene: blender/alien_flora.blend
    - Smooth-shaded, UV-mapped, normal-mapped GLBs in assets/models/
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
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "alien_flora.blend")
MODELS_DIR = os.path.join(PROJECT_DIR, "assets", "models")
TEXTURES_DIR = os.path.join(PROJECT_DIR, "assets", "textures")


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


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

    v00 = hash2d(x0, y0, seed)
    v10 = hash2d(x1, y0, seed)
    v01 = hash2d(x0, y1, seed)
    v11 = hash2d(x1, y1, seed)
    return lerp(lerp(v00, v10, sx), lerp(v01, v11, sx), sy)


def tile_fbm(u: float, v: float, base_period: int, octaves: int, seed: int) -> float:
    total = 0.0
    amp = 0.5
    norm = 0.0
    p = base_period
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

    # Write 8-bit RGBA PNG directly from top row to bottom row (flip Y for PNG scanlines).
    rows = bytearray()
    row_stride = size * 4
    for y in range(size - 1, -1, -1):
        rows.append(0)  # PNG filter type 0 (None)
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


def generate_texture_pack() -> dict[str, dict[str, bpy.types.Image]]:
    """Generates low-res crunchy organic & soil textures (albedo, normal, roughness, emissive)."""
    pack: dict[str, dict[str, bpy.types.Image]] = {}

    # 1. Alien Bark (128x128): dark fibrous vertical striations + scarred pores
    sz = 128
    albedo, rough, height = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            streak = tile_fbm(u * 2.5, v * 0.4, 8, 3, 11)
            grain = tile_fbm(u, v, 16, 3, 23)
            h = clamp01(streak * 0.65 + grain * 0.35)
            height[y * sz + x] = h
            i = (y * sz + x) * 4
            # Dark maroon-charcoal fibrous bark with rusty ridge highlights
            albedo[i] = clamp01(0.05 + h * 0.12)
            albedo[i + 1] = clamp01(0.02 + h * 0.045)
            albedo[i + 2] = clamp01(0.035 + h * 0.06)
            albedo[i + 3] = 1.0
            r_val = clamp01(0.95 - h * 0.28)
            rough[i] = rough[i + 1] = rough[i + 2] = r_val
            rough[i + 3] = 1.0
    pack["bark"] = {
        "albedo": save_rgba_png("alien_bark_albedo", sz, albedo, "sRGB"),
        "normal": save_rgba_png("alien_bark_normal", sz, heightmap_to_normal_rgba(height, sz, 4.0), "Non-Color"),
        "rough": save_rgba_png("alien_bark_rough", sz, rough, "Non-Color"),
    }

    # 2. Fan Membrane (128x128): ribbed leathery dark-crimson tissue with mottling
    albedo, rough, height = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            rib = abs(math.sin(u * math.pi * 10.0 + tile_fbm(u, v, 4, 2, 41) * 1.6))
            mottle = tile_fbm(u, v, 8, 3, 57)
            h = clamp01(rib * 0.5 + mottle * 0.5)
            height[y * sz + x] = h
            i = (y * sz + x) * 4
            albedo[i] = clamp01(0.09 + rib * 0.14 + mottle * 0.08)
            albedo[i + 1] = clamp01(0.02 + rib * 0.03 + mottle * 0.025)
            albedo[i + 2] = clamp01(0.04 + mottle * 0.06)
            albedo[i + 3] = 1.0
            r_val = clamp01(0.85 - rib * 0.25)
            rough[i] = rough[i + 1] = rough[i + 2] = r_val
            rough[i + 3] = 1.0
    pack["fan"] = {
        "albedo": save_rgba_png("alien_fan_albedo", sz, albedo, "sRGB"),
        "normal": save_rgba_png("alien_fan_normal", sz, heightmap_to_normal_rgba(height, sz, 3.8), "Non-Color"),
        "rough": save_rgba_png("alien_fan_rough", sz, rough, "Non-Color"),
    }

    # 3. Bioluminescent Veined Bulb (128x128): dark membrane crust with glowing cyan veins
    albedo, rough, emis, height = (
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz),
    )
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            n1 = tile_fbm(u, v, 6, 3, 71)
            vein = 1.0 - clamp01(abs(n1 - 0.5) * 9.0)
            vein = vein * vein
            h = clamp01(n1 * 0.7 + (1.0 - vein) * 0.3)
            height[y * sz + x] = h
            i = (y * sz + x) * 4
            albedo[i] = clamp01(0.05 + vein * 0.14)
            albedo[i + 1] = clamp01(0.18 + vein * 0.72)
            albedo[i + 2] = clamp01(0.20 + vein * 0.68)
            albedo[i + 3] = 1.0
            emis[i] = clamp01(0.02 + vein * 0.16)
            emis[i + 1] = clamp01(0.25 + vein * 0.75)
            emis[i + 2] = clamp01(0.24 + vein * 0.72)
            emis[i + 3] = 1.0
            r_val = clamp01(0.55 - vein * 0.3)
            rough[i] = rough[i + 1] = rough[i + 2] = r_val
            rough[i + 3] = 1.0
    pack["bio_bulb"] = {
        "albedo": save_rgba_png("alien_biobulb_albedo", sz, albedo, "sRGB"),
        "normal": save_rgba_png("alien_biobulb_normal", sz, heightmap_to_normal_rgba(height, sz, 3.2), "Non-Color"),
        "rough": save_rgba_png("alien_biobulb_rough", sz, rough, "Non-Color"),
        "emissive": save_rgba_png("alien_biobulb_emissive", sz, emis, "sRGB"),
    }

    # 4. Tremor Spore Sac (128x128): mottled dark-amber membrane with hot glowing fissures
    albedo, rough, emis, height = (
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz),
    )
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            cell = tile_fbm(u, v, 8, 3, 103)
            glow = clamp01((0.55 - abs(cell - 0.52) * 5.0))
            h = clamp01(cell)
            height[y * sz + x] = h
            i = (y * sz + x) * 4
            albedo[i] = clamp01(0.25 + glow * 0.72)
            albedo[i + 1] = clamp01(0.09 + glow * 0.34)
            albedo[i + 2] = clamp01(0.03 + glow * 0.05)
            albedo[i + 3] = 1.0
            emis[i] = clamp01(0.18 + glow * 0.82)
            emis[i + 1] = clamp01(0.06 + glow * 0.38)
            emis[i + 2] = 0.02
            emis[i + 3] = 1.0
            r_val = clamp01(0.6 - glow * 0.25)
            rough[i] = rough[i + 1] = rough[i + 2] = r_val
            rough[i + 3] = 1.0
    pack["spore_sac"] = {
        "albedo": save_rgba_png("alien_sporesac_albedo", sz, albedo, "sRGB"),
        "normal": save_rgba_png("alien_sporesac_normal", sz, heightmap_to_normal_rgba(height, sz, 3.6), "Non-Color"),
        "rough": save_rgba_png("alien_sporesac_rough", sz, rough, "Non-Color"),
        "emissive": save_rgba_png("alien_sporesac_emissive", sz, emis, "sRGB"),
    }

    # 5. Alien Volcanic/Ash Soil (256x256) for Godot ground plane
    gsz = 256
    albedo, rough, height = [0.0] * (gsz * gsz * 4), [0.0] * (gsz * gsz * 4), [0.0] * (gsz * gsz)
    for y in range(gsz):
        v = y / gsz
        for x in range(gsz):
            u = x / gsz
            macro = tile_fbm(u, v, 6, 3, 211)
            grit = tile_fbm(u, v, 24, 2, 229)
            pebble = 1.0 if tile_value_noise(u, v, 32, 251) > 0.82 else 0.0
            h = clamp01(macro * 0.6 + grit * 0.3 + pebble * 0.25)
            height[y * gsz + x] = h
            i = (y * gsz + x) * 4
            albedo[i] = clamp01(0.11 + h * 0.14)
            albedo[i + 1] = clamp01(0.065 + h * 0.085)
            albedo[i + 2] = clamp01(0.085 + h * 0.095)
            albedo[i + 3] = 1.0
            r_val = clamp01(0.96 - pebble * 0.2 - grit * 0.12)
            rough[i] = rough[i + 1] = rough[i + 2] = r_val
            rough[i + 3] = 1.0
    save_rgba_png("alien_soil_albedo", gsz, albedo, "sRGB")
    save_rgba_png("alien_soil_normal", gsz, heightmap_to_normal_rgba(height, gsz, 3.0), "Non-Color")
    save_rgba_png("alien_soil_rough", gsz, rough, "Non-Color")

    # 6. Fungal Cap / Gill Membrane (128x128): dark plum mottled cap + faint rose-violet gill glow
    albedo, rough, emis, height = (
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz),
    )
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            gill = abs(math.sin(u * math.pi * 16.0))
            spot = tile_fbm(u, v, 10, 3, 313)
            rim = clamp01((v - 0.72) * 3.5)
            h = clamp01(gill * 0.45 + spot * 0.55)
            height[y * sz + x] = h
            i = (y * sz + x) * 4
            albedo[i] = clamp01(0.11 + spot * 0.14 + rim * 0.18)
            albedo[i + 1] = clamp01(0.035 + spot * 0.04 + rim * 0.05)
            albedo[i + 2] = clamp01(0.08 + spot * 0.11 + rim * 0.14)
            albedo[i + 3] = 1.0
            glow_mask = clamp01(rim * 0.8 + gill * rim * 0.4)
            emis[i] = clamp01(glow_mask * 0.55)
            emis[i + 1] = clamp01(glow_mask * 0.14)
            emis[i + 2] = clamp01(glow_mask * 0.38)
            emis[i + 3] = 1.0
            r_val = clamp01(0.88 - gill * 0.2)
            rough[i] = rough[i + 1] = rough[i + 2] = r_val
            rough[i + 3] = 1.0
    pack["fungal_cap"] = {
        "albedo": save_rgba_png("alien_fungalcap_albedo", sz, albedo, "sRGB"),
        "normal": save_rgba_png("alien_fungalcap_normal", sz, heightmap_to_normal_rgba(height, sz, 3.4), "Non-Color"),
        "rough": save_rgba_png("alien_fungalcap_rough", sz, rough, "Non-Color"),
        "emissive": save_rgba_png("alien_fungalcap_emissive", sz, emis, "sRGB"),
    }

    # 7. Hanging Lantern Seed Pod (128x128): dark husk with muted crimson-magenta bioluminescent seams
    albedo, rough, emis, height = (
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz),
    )
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            n = tile_fbm(u, v, 7, 3, 401)
            seam = clamp01(1.0 - abs(n - 0.48) * 8.0)
            seam = seam * seam
            h = clamp01(n)
            height[y * sz + x] = h
            i = (y * sz + x) * 4
            albedo[i] = clamp01(0.08 + seam * 0.65)
            albedo[i + 1] = clamp01(0.02 + seam * 0.14)
            albedo[i + 2] = clamp01(0.05 + seam * 0.34)
            albedo[i + 3] = 1.0
            emis[i] = clamp01(0.04 + seam * 0.85)
            emis[i + 1] = clamp01(0.01 + seam * 0.16)
            emis[i + 2] = clamp01(0.02 + seam * 0.42)
            emis[i + 3] = 1.0
            r_val = clamp01(0.75 - seam * 0.3)
            rough[i] = rough[i + 1] = rough[i + 2] = r_val
            rough[i + 3] = 1.0
    pack["lantern_pod"] = {
        "albedo": save_rgba_png("alien_lantern_albedo", sz, albedo, "sRGB"),
        "normal": save_rgba_png("alien_lantern_normal", sz, heightmap_to_normal_rgba(height, sz, 3.2), "Non-Color"),
        "rough": save_rgba_png("alien_lantern_rough", sz, rough, "Non-Color"),
        "emissive": save_rgba_png("alien_lantern_emissive", sz, emis, "sRGB"),
    }

    return pack


def make_textured_material(
    name: str,
    tex_set: dict[str, bpy.types.Image],
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        return mat

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")

    def add_tex_node(img: bpy.types.Image, y_offset: float) -> bpy.types.ShaderNodeTexImage:
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        node.interpolation = "Closest"  # Exports NEAREST filter in glTF for retro crunchy pixels
        node.location = (-450, y_offset)
        nt.links.new(tex_coord.outputs["UV"], node.inputs["Vector"])
        return node

    if "albedo" in tex_set:
        t_alb = add_tex_node(tex_set["albedo"], 300)
        nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    if "rough" in tex_set:
        t_rgh = add_tex_node(tex_set["rough"], 0)
        nt.links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    if "normal" in tex_set:
        t_nrm = add_tex_node(tex_set["normal"], -300)
        nrm_map = nt.nodes.new("ShaderNodeNormalMap")
        nrm_map.location = (-180, -300)
        nt.links.new(t_nrm.outputs["Color"], nrm_map.inputs["Color"])
        nt.links.new(nrm_map.outputs["Normal"], bsdf.inputs["Normal"])

    if "emissive" in tex_set and emission_strength > 0.0:
        t_emi = add_tex_node(tex_set["emissive"], -600)
        nt.links.new(t_emi.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    bsdf.inputs["Specular IOR Level"].default_value = 0.28
    return mat


def add_uv_tapered_tube(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    points: list[Vector],
    radii: list[float],
    sides: int,
    mat_index: int,
    rng: random.Random,
    organic_wobble: float = 0.0,
    v_scale: float = 1.0,
) -> None:
    """Builds a smooth-shaded organic tube with clean cylindrical UVs."""
    rings = []
    for i, pt in enumerate(points):
        if i < len(points) - 1:
            tangent = (points[i + 1] - pt).normalized()
        else:
            tangent = (pt - points[i - 1]).normalized()

        ref = Vector((0.0, 1.0, 0.0)) if abs(tangent.y) < 0.9 else Vector((1.0, 0.0, 0.0))
        binorm = tangent.cross(ref).normalized()
        norm = binorm.cross(tangent).normalized()

        r = radii[i]
        ring = []
        for s in range(sides):
            ang = (2.0 * math.pi * s) / sides
            wob = 1.0 + (rng.uniform(-organic_wobble, organic_wobble) if 0 < i < len(points) - 1 else 0.0)
            offset = (norm * math.cos(ang) + binorm * math.sin(ang)) * (r * wob)
            ring.append(bm.verts.new(pt + offset))
        rings.append(ring)

    num_rings = len(rings)
    for i in range(num_rings - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        v0 = (i / max(1, num_rings - 1)) * v_scale
        v1 = ((i + 1) / max(1, num_rings - 1)) * v_scale
        for s in range(sides):
            ns = (s + 1) % sides
            u0 = s / sides
            u1 = (s + 1) / sides
            f = bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))
            f.material_index = mat_index
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u1, v0)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u0, v1)

    if rings:
        f_start = bm.faces.new(list(reversed(rings[0])))
        f_start.material_index = mat_index
        for lp in f_start.loops:
            lp[uv_layer].uv = (0.5, 0.0)
        f_end = bm.faces.new(rings[-1])
        f_end.material_index = mat_index
        for lp in f_end.loops:
            lp[uv_layer].uv = (0.5, 1.0)


def add_uv_organic_fan(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    origin: Vector,
    normal: Vector,
    up_hint: Vector,
    radius: float,
    thickness: float,
    arc_deg: float,
    arc_segments: int,
    radial_rings: int,
    mat_blade: int,
    rng: random.Random,
) -> None:
    """Builds a curved, organic ribbed alien fan membrane with radial UVs."""
    n = normal.normalized()
    right = up_hint.cross(n)
    if right.length < 1e-4:
        right = Vector((1.0, 0.0, 0.0)).cross(n)
    right.normalize()
    up = n.cross(right).normalized()

    half_arc = math.radians(arc_deg * 0.5)
    grid_top = []
    grid_bot = []

    for r_i in range(radial_rings + 1):
        rf = r_i / radial_rings
        row_t = []
        row_b = []
        for a_i in range(arc_segments + 1):
            af = a_i / arc_segments
            ang = -half_arc + af * (2.0 * half_arc)
            edge_lobe = 1.0 + (0.12 * math.sin(af * math.pi * 6.0) if rf > 0.5 else 0.0)
            rad = (0.12 + rf * (radius - 0.12)) * edge_lobe + (rng.uniform(-0.04, 0.04) * rf)
            dir_2d = up * math.cos(ang) + right * math.sin(ang)
            # Dish curvature + rib ripples
            rib_ripple = math.sin(af * math.pi * 10.0) * 0.04 * rf
            cup = n * ((rad * rad) * 0.07 + rib_ripple)
            th = thickness * (1.0 - 0.65 * rf)
            p_mid = origin + dir_2d * rad + cup
            row_t.append(bm.verts.new(p_mid + n * (th * 0.5)))
            row_b.append(bm.verts.new(p_mid - n * (th * 0.5)))
        grid_top.append(row_t)
        grid_bot.append(row_b)

    for r_i in range(radial_rings):
        v0 = r_i / radial_rings
        v1 = (r_i + 1) / radial_rings
        for a_i in range(arc_segments):
            u0 = a_i / arc_segments
            u1 = (a_i + 1) / arc_segments

            ft = bm.faces.new((
                grid_top[r_i][a_i],
                grid_top[r_i][a_i + 1],
                grid_top[r_i + 1][a_i + 1],
                grid_top[r_i + 1][a_i],
            ))
            ft.material_index = mat_blade
            ft.loops[0][uv_layer].uv = (u0, v0)
            ft.loops[1][uv_layer].uv = (u1, v0)
            ft.loops[2][uv_layer].uv = (u1, v1)
            ft.loops[3][uv_layer].uv = (u0, v1)

            fb = bm.faces.new((
                grid_bot[r_i][a_i + 1],
                grid_bot[r_i][a_i],
                grid_bot[r_i + 1][a_i],
                grid_bot[r_i + 1][a_i + 1],
            ))
            fb.material_index = mat_blade
            fb.loops[0][uv_layer].uv = (u1, v0)
            fb.loops[1][uv_layer].uv = (u0, v0)
            fb.loops[2][uv_layer].uv = (u0, v1)
            fb.loops[3][uv_layer].uv = (u1, v1)

    # Outer rim stitch
    last_r = radial_rings
    for a_i in range(arc_segments):
        fr = bm.faces.new((
            grid_top[last_r][a_i],
            grid_top[last_r][a_i + 1],
            grid_bot[last_r][a_i + 1],
            grid_bot[last_r][a_i],
        ))
        fr.material_index = mat_blade
        for lp in fr.loops:
            lp[uv_layer].uv = (a_i / arc_segments, 1.0)


def add_uv_organic_bulb(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    center: Vector,
    radius: float,
    z_stretch: float,
    mat_index: int,
    rng: random.Random,
    subdivisions: int = 2,
) -> None:
    res = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius)
    verts = res["verts"]
    for v in verts:
        n_dir = v.co.normalized()
        bump = 1.0 + rng.uniform(-0.10, 0.12)
        v.co = center + Vector((v.co.x * bump, v.co.y * bump, v.co.z * z_stretch * bump))
        v.tag = True

    vert_set = set(verts)
    for f in bm.faces:
        if all(v in vert_set for v in f.verts):
            f.material_index = mat_index
            for lp in f.loops:
                d = (lp.vert.co - center).normalized()
                u = 0.5 + math.atan2(d.y, d.x) / (2.0 * math.pi)
                v_coord = 0.5 - math.asin(clamp_range(d.z, -1.0, 1.0)) / math.pi
                lp[uv_layer].uv = (u, v_coord)


def build_flora_kipas_hitam(variant: int, mats: dict[str, bpy.types.Material]) -> bpy.types.Object:
    rng = random.Random(100 + variant * 37)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    height = rng.uniform(4.8, 6.4)
    lean_y = -rng.uniform(1.0, 1.65)
    lean_x = rng.uniform(-0.45, 0.45)

    # Organic twisted 10-sided trunk with swollen nodes
    spine_pts = []
    spine_r = []
    steps = 10
    for i in range(steps):
        t = i / (steps - 1)
        curve = math.pow(t, 1.3)
        px = lean_x * curve + math.sin(t * math.pi * 1.5) * rng.uniform(-0.22, 0.22)
        py = lean_y * curve + math.cos(t * math.pi) * 0.12
        pz = height * t
        spine_pts.append(Vector((px, py, pz)))
        knuckle = 1.0 + (0.14 if i in (3, 6) else 0.0)
        spine_r.append(lerp(0.46, 0.12, t) * knuckle)
    add_uv_tapered_tube(bm, uv_layer, spine_pts, spine_r, sides=10, mat_index=0, rng=rng, organic_wobble=0.10, v_scale=2.5)

    # Gnarled buttress roots
    num_roots = 4 + (variant % 2)
    for r_idx in range(num_roots):
        ang = (2.0 * math.pi * r_idx) / num_roots + rng.uniform(-0.25, 0.25)
        reach = rng.uniform(1.0, 1.55)
        root_pts = [
            Vector((0.0, 0.0, rng.uniform(0.7, 1.15))),
            Vector((math.cos(ang) * reach * 0.42, math.sin(ang) * reach * 0.42, 0.42)),
            Vector((math.cos(ang) * reach * 0.78, math.sin(ang) * reach * 0.78, 0.14)),
            Vector((math.cos(ang) * reach, math.sin(ang) * reach, -0.06)),
        ]
        add_uv_tapered_tube(bm, uv_layer, root_pts, [0.24, 0.16, 0.10, 0.04], sides=8, mat_index=0, rng=rng, organic_wobble=0.12)

    # 3-4 cupped, ribbed fan membranes sprouting cleanly outward from short branch petioles
    num_fans = 3 + (variant % 2)
    for f_idx in range(num_fans):
        t = 0.58 + 0.38 * (f_idx / max(1, num_fans - 1))
        idx_f = min(steps - 1, int(t * (steps - 1)))
        anchor = spine_pts[idx_f]
        trunk_r = spine_r[idx_f]

        # Alternate left / right / top-center without crossing back over the main trunk
        if f_idx == num_fans - 1:
            side_sign = 0.0
            petiole_dir = Vector((0.0, -0.45, 0.9)).normalized()
        else:
            side_sign = -1.0 if (f_idx % 2 == 0) else 1.0
            petiole_dir = Vector((side_sign * 0.85, -0.35, 0.45)).normalized()

        petiole_len = rng.uniform(0.35, 0.65) + trunk_r
        fan_origin = anchor + petiole_dir * petiole_len
        add_uv_tapered_tube(
            bm,
            uv_layer,
            [anchor, anchor + petiole_dir * (petiole_len * 0.55), fan_origin],
            [trunk_r * 0.65, 0.11, 0.07],
            sides=6,
            mat_index=0,
            rng=rng,
        )

        # Orient fan normal toward the Red Dwarf light (-Y, +Z), and fan growth outward from trunk
        normal = Vector((side_sign * 0.22, -0.86, 0.45)).normalized()
        up_hint = (petiole_dir * 1.4 + Vector((0.0, -0.1, 0.45))).normalized()
        add_uv_organic_fan(
            bm=bm,
            uv_layer=uv_layer,
            origin=fan_origin,
            normal=normal,
            up_hint=up_hint,
            radius=rng.uniform(1.15, 1.75) * (1.05 - 0.14 * (f_idx / num_fans)),
            thickness=0.10,
            arc_deg=rng.uniform(115.0, 138.0),
            arc_segments=12,
            radial_rings=3,
            mat_blade=1,
            rng=rng,
        )

    obj = finalize_bmesh_object(f"flora_kipas_hitam_{variant:02d}", bm, [mats["bark"], mats["fan"]])
    attach_convex_collider(obj, radius=0.52, height=height * 0.85)
    return obj


def build_flora_fluoresen(variant: int, mats: dict[str, bpy.types.Material]) -> bpy.types.Object:
    rng = random.Random(200 + variant * 53)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Central bulbous mossy crown base
    add_uv_organic_bulb(bm, uv_layer, Vector((0.0, 0.0, 0.12)), 0.38, 0.65, mat_index=0, rng=rng, subdivisions=2)

    num_stalks = 4 + variant
    for i in range(num_stalks):
        ang = (2.0 * math.pi * i) / num_stalks + rng.uniform(-0.22, 0.22)
        h = rng.uniform(1.1, 1.85)
        spread = rng.uniform(0.45, 0.9)
        dx, dy = math.cos(ang), math.sin(ang)

        pts = [
            Vector((dx * 0.14, dy * 0.14, 0.02)),
            Vector((dx * spread * 0.35, dy * spread * 0.35, h * 0.42)),
            Vector((dx * spread * 0.78, dy * spread * 0.78, h * 0.78)),
            Vector((dx * spread, dy * spread, h)),
        ]
        add_uv_tapered_tube(bm, uv_layer, pts, [0.12, 0.085, 0.065, 0.05], sides=8, mat_index=0, rng=rng, organic_wobble=0.08)

        tip = pts[-1]
        bulb_rad = rng.uniform(0.18, 0.25)
        add_uv_organic_bulb(bm, uv_layer, tip + Vector((0.0, 0.0, bulb_rad * 0.65)), bulb_rad, 1.3, mat_index=1, rng=rng, subdivisions=2)

        # 3 curved organic protective claw tendrils
        for c in range(3):
            c_ang = ang + (2.0 * math.pi * c) / 3.0
            cd = Vector((math.cos(c_ang), math.sin(c_ang), 0.0))
            claw_pts = [
                tip - Vector((0.0, 0.0, 0.03)),
                tip + cd * (bulb_rad * 1.15) + Vector((0.0, 0.0, bulb_rad * 0.5)),
                tip + cd * (bulb_rad * 0.95) + Vector((0.0, 0.0, bulb_rad * 1.25)),
                tip + cd * (bulb_rad * 0.45) + Vector((0.0, 0.0, bulb_rad * 1.7)),
            ]
            add_uv_tapered_tube(bm, uv_layer, claw_pts, [0.055, 0.042, 0.025, 0.008], sides=6, mat_index=0, rng=rng)

    obj = finalize_bmesh_object(f"flora_fluoresen_{variant:02d}", bm, [mats["bark"], mats["bio_bulb"]])
    attach_convex_collider(obj, radius=0.68, height=1.55)
    return obj


def build_flora_spora_getar(variant: int, mats: dict[str, bpy.types.Material]) -> bpy.types.Object:
    rng = random.Random(300 + variant * 61)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Organic cratered outer pod base
    base_pts = [
        Vector((0.0, 0.0, -0.05)),
        Vector((0.0, 0.0, 0.16)),
        Vector((0.0, 0.0, 0.36)),
        Vector((0.0, 0.0, 0.52)),
    ]
    add_uv_tapered_tube(bm, uv_layer, base_pts, [0.76, 0.72, 0.58, 0.36], sides=12, mat_index=0, rng=rng, organic_wobble=0.14)

    # Curved organic chitinous thorns curving outward & up
    num_spikes = 6 + (variant % 2)
    for i in range(num_spikes):
        ang = (2.0 * math.pi * i) / num_spikes + rng.uniform(-0.15, 0.15)
        dx, dy = math.cos(ang), math.sin(ang)
        spike_pts = [
            Vector((dx * 0.45, dy * 0.45, 0.22)),
            Vector((dx * 0.82, dy * 0.82, 0.42)),
            Vector((dx * 1.05, dy * 1.05, 0.72)),
            Vector((dx * 1.12, dy * 1.12, rng.uniform(0.92, 1.15))),
        ]
        add_uv_tapered_tube(bm, uv_layer, spike_pts, [0.16, 0.11, 0.06, 0.015], sides=6, mat_index=0, rng=rng)

    # Swollen veined amber spore sacs nestled inside
    num_sacs = 3 + (variant % 2)
    for s in range(num_sacs):
        ang = (2.0 * math.pi * s) / num_sacs + 0.3
        offset = Vector((math.cos(ang) * 0.24, math.sin(ang) * 0.24, rng.uniform(0.54, 0.72)))
        add_uv_organic_bulb(bm, uv_layer, offset, rng.uniform(0.24, 0.32), 1.2, mat_index=1, rng=rng, subdivisions=2)

    obj = finalize_bmesh_object(f"flora_spora_getar_{variant:02d}", bm, [mats["bark"], mats["spore_sac"]])
    attach_convex_collider(obj, radius=0.95, height=1.15)
    return obj


def attach_convex_collider(parent: bpy.types.Object, radius: float, height: float) -> bpy.types.Object:
    """Adds a Godot `-convcolonly` cylinder child so every GLB gets an automatic StaticBody3D."""
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=8,
        radius1=radius,
        radius2=radius * 0.85,
        depth=height,
        matrix=Matrix.Translation((0.0, 0.0, height * 0.5)),
    )
    mesh = bpy.data.meshes.new(f"{parent.name}_ColMesh")
    bm.to_mesh(mesh)
    bm.free()

    col_obj = bpy.data.objects.new(f"{parent.name}-convcolonly", mesh)
    col_obj.parent = parent
    bpy.context.scene.collection.objects.link(col_obj)
    return col_obj


def build_flora_semak_tanduk(variant: int, mats: dict[str, bpy.types.Material]) -> bpy.types.Object:
    """Low ground-cover cluster of curved dark horn-blades (0.6-1.0m tall)."""
    rng = random.Random(400 + variant * 43)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Knotted central crown
    add_uv_organic_bulb(bm, uv_layer, Vector((0.0, 0.0, 0.10)), 0.34, 0.55, mat_index=0, rng=rng, subdivisions=2)

    num_horns = 7 + variant * 2
    for i in range(num_horns):
        ang = (2.0 * math.pi * i) / num_horns + rng.uniform(-0.22, 0.22)
        dx, dy = math.cos(ang), math.sin(ang)
        reach = rng.uniform(0.55, 1.05)
        height = rng.uniform(0.55, 1.05)
        # Curved upward & outward horn-blade
        pts = [
            Vector((dx * 0.10, dy * 0.10, 0.0)),
            Vector((dx * reach * 0.45, dy * reach * 0.45, height * 0.42)),
            Vector((dx * reach * 0.85, dy * reach * 0.85, height * 0.80)),
            Vector((dx * reach * 0.72, dy * reach * 0.72, height * 1.08)),
        ]
        mat_idx = 1 if (i % 2 == 0) else 0
        add_uv_tapered_tube(bm, uv_layer, pts, [0.14, 0.10, 0.055, 0.012], sides=6, mat_index=mat_idx, rng=rng, organic_wobble=0.08)

    obj = finalize_bmesh_object(f"flora_semak_tanduk_{variant:02d}", bm, [mats["bark"], mats["fan"]])
    attach_convex_collider(obj, radius=0.52, height=0.75)
    return obj


def build_flora_jamur_payung(variant: int, mats: dict[str, bpy.types.Material]) -> bpy.types.Object:
    """Mid-height tiered alien umbrella fungus with cupped caps and faint violet-rose rim."""
    rng = random.Random(500 + variant * 47)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    total_h = rng.uniform(2.0, 2.8)
    num_caps = 2 + (variant % 2)
    for c_idx in range(num_caps):
        ang = (2.0 * math.pi * c_idx) / num_caps + rng.uniform(-0.3, 0.3)
        spread = 0.28 + c_idx * 0.26
        cap_h = total_h * (0.55 + 0.45 * (c_idx / max(1, num_caps - 1)))
        dx, dy = math.cos(ang), math.sin(ang)

        stalk_pts = [
            Vector((0.0, 0.0, -0.04)),
            Vector((dx * spread * 0.45, dy * spread * 0.45, cap_h * 0.45)),
            Vector((dx * spread * 0.95, dy * spread * 0.95, cap_h * 0.85)),
            Vector((dx * spread, dy * spread, cap_h)),
        ]
        add_uv_tapered_tube(bm, uv_layer, stalk_pts, [0.22, 0.15, 0.12, 0.14], sides=8, mat_index=0, rng=rng, organic_wobble=0.1)

        cap_origin = stalk_pts[-1]
        cap_rad = rng.uniform(0.75, 1.15) * (1.0 - 0.14 * c_idx)
        tilt_n = Vector((dx * 0.22, dy * 0.22, 1.0)).normalized()
        up_h = Vector((1.0, 0.0, 0.0)) if abs(tilt_n.x) < 0.8 else Vector((0.0, 1.0, 0.0))

        # Full 360-degree organic cupped umbrella cap
        rings = 4
        segs = 14
        right = up_h.cross(tilt_n).normalized()
        fwd = tilt_n.cross(right).normalized()
        top_grid, bot_grid = [], []
        for r_i in range(rings + 1):
            rf = r_i / rings
            row_t, row_b = [], []
            for s_i in range(segs):
                a = (2.0 * math.pi * s_i) / segs
                lobe = 1.0 + 0.09 * math.sin(a * 5.0 + c_idx)
                rad = (0.08 + rf * (cap_rad - 0.08)) * lobe
                radial_dir = right * math.cos(a) + fwd * math.sin(a)
                # Dome up slightly then droop/cup at outer rim
                dome_z = (0.28 * math.sin(rf * math.pi * 0.85) - 0.14 * rf * rf) * cap_rad
                th = 0.14 * (1.0 - 0.65 * rf)
                p = cap_origin + radial_dir * rad + tilt_n * dome_z
                row_t.append(bm.verts.new(p + tilt_n * (th * 0.5)))
                row_b.append(bm.verts.new(p - tilt_n * (th * 0.5)))
            top_grid.append(row_t)
            bot_grid.append(row_b)

        for r_i in range(rings):
            v0, v1 = r_i / rings, (r_i + 1) / rings
            for s_i in range(segs):
                ns = (s_i + 1) % segs
                u0, u1 = s_i / segs, (s_i + 1) / segs
                ft = bm.faces.new((top_grid[r_i][s_i], top_grid[r_i][ns], top_grid[r_i + 1][ns], top_grid[r_i + 1][s_i]))
                ft.material_index = 1
                ft.loops[0][uv_layer].uv = (u0, v0)
                ft.loops[1][uv_layer].uv = (u1, v0)
                ft.loops[2][uv_layer].uv = (u1, v1)
                ft.loops[3][uv_layer].uv = (u0, v1)

                fb = bm.faces.new((bot_grid[r_i][ns], bot_grid[r_i][s_i], bot_grid[r_i + 1][s_i], bot_grid[r_i + 1][ns]))
                fb.material_index = 1
                fb.loops[0][uv_layer].uv = (u1, v0)
                fb.loops[1][uv_layer].uv = (u0, v0)
                fb.loops[2][uv_layer].uv = (u0, v1)
                fb.loops[3][uv_layer].uv = (u1, v1)

    obj = finalize_bmesh_object(f"flora_jamur_payung_{variant:02d}", bm, [mats["bark"], mats["fungal_cap"]])
    attach_convex_collider(obj, radius=0.45, height=total_h * 0.85)
    return obj


def build_flora_spiral_menara(variant: int, mats: dict[str, bpy.types.Material]) -> bpy.types.Object:
    """Tall double-helix corkscrew alien spire with dangling lantern seed pods."""
    rng = random.Random(600 + variant * 59)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    height = rng.uniform(3.4, 4.6)
    steps = 14
    turns = 1.6 + variant * 0.35

    # Twin braided helical trunks spiraling upward
    for strand in range(2):
        phase = strand * math.pi
        pts = []
        rads = []
        for i in range(steps):
            t = i / (steps - 1)
            ang = phase + t * math.pi * 2.0 * turns
            helix_r = lerp(0.32, 0.08, t) * math.sin(t * math.pi * 0.92 + 0.15)
            pts.append(Vector((math.cos(ang) * helix_r, math.sin(ang) * helix_r, height * t)))
            rads.append(lerp(0.24, 0.06, t))
        add_uv_tapered_tube(bm, uv_layer, pts, rads, sides=8, mat_index=0, rng=rng, organic_wobble=0.06, v_scale=2.5)

        # Hang 2 lantern seed pods from upper side-hooks on each strand
        for hook_t in (0.58, 0.82):
            hi = min(steps - 1, int(hook_t * (steps - 1)))
            anchor = pts[hi]
            ang = phase + hook_t * math.pi * 2.0 * turns
            out_dir = Vector((math.cos(ang), math.sin(ang), 0.0)).normalized()
            tip = anchor + out_dir * rng.uniform(0.45, 0.72) - Vector((0.0, 0.0, 0.18))
            hook_pts = [
                anchor,
                anchor + out_dir * 0.25 + Vector((0.0, 0.0, 0.12)),
                tip,
            ]
            add_uv_tapered_tube(bm, uv_layer, hook_pts, [0.07, 0.045, 0.025], sides=5, mat_index=0, rng=rng)
            pod_center = tip - Vector((0.0, 0.0, 0.22))
            add_uv_organic_bulb(bm, uv_layer, pod_center, rng.uniform(0.14, 0.20), 1.45, mat_index=1, rng=rng, subdivisions=2)

    obj = finalize_bmesh_object(f"flora_spiral_menara_{variant:02d}", bm, [mats["bark"], mats["lantern_pod"]])
    attach_convex_collider(obj, radius=0.48, height=height * 0.85)
    return obj


def finalize_bmesh_object(
    name: str,
    bm: bmesh.types.BMesh,
    materials: list[bpy.types.Material],
) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True  # Organic smooth shading; surface detail comes from low-res normal & albedo textures

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for mat in materials:
        obj.data.materials.append(mat)
    return obj


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def clamp01(v: float) -> float:
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def clamp_range(v: float, lo: float, hi: float) -> float:
    return lo if v < lo else (hi if v > hi else v)


def export_glb(obj: bpy.types.Object, filepath: str) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    orig_loc = obj.location.copy()
    obj.location = (0.0, 0.0, 0.0)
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
    obj.location = orig_loc


def main() -> None:
    os.makedirs(MODELS_DIR, exist_ok=True)
    clear_scene()
    tex_pack = generate_texture_pack()

    mats = {
        "bark": make_textured_material("Mat_AlienBark", tex_pack["bark"]),
        "fan": make_textured_material("Mat_AlienFan", tex_pack["fan"]),
        "bio_bulb": make_textured_material("Mat_BioBulb", tex_pack["bio_bulb"], emission_strength=1.7),
        "spore_sac": make_textured_material("Mat_SporeSac", tex_pack["spore_sac"], emission_strength=1.3),
        "fungal_cap": make_textured_material("Mat_FungalCap", tex_pack["fungal_cap"], emission_strength=0.65),
        "lantern_pod": make_textured_material("Mat_LanternPod", tex_pack["lantern_pod"], emission_strength=1.2),
    }

    objects = [
        build_flora_kipas_hitam(1, mats),
        build_flora_kipas_hitam(2, mats),
        build_flora_kipas_hitam(3, mats),
        build_flora_fluoresen(1, mats),
        build_flora_fluoresen(2, mats),
        build_flora_spora_getar(1, mats),
        build_flora_spora_getar(2, mats),
        build_flora_semak_tanduk(1, mats),
        build_flora_semak_tanduk(2, mats),
        build_flora_jamur_payung(1, mats),
        build_flora_jamur_payung(2, mats),
        build_flora_spiral_menara(1, mats),
        build_flora_spiral_menara(2, mats),
    ]

    for idx, obj in enumerate(objects):
        col = idx % 7
        row = idx // 7
        obj.location = (col * 5.0, row * 6.0, 0.0)
        glb_path = os.path.join(MODELS_DIR, f"{obj.name}.glb")
        export_glb(obj, glb_path)
        print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
