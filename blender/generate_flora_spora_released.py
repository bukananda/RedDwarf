"""Generates the spore-releasing state assets for flora_spora_getar_01 and _02.

Run headless:
    blender --background --python blender/generate_flora_spora_released.py

Outputs:
    - assets/textures/alien_sporeplume_*.png
    - assets/models/flora_spora_getar_01_released.glb
    - assets/models/flora_spora_getar_02_released.glb
    - blender/flora_spora_getar_released.blend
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
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "flora_spora_getar_released.blend")
MODELS_DIR = os.path.join(PROJECT_DIR, "assets", "models")
TEXTURES_DIR = os.path.join(PROJECT_DIR, "assets", "textures")


def clamp01(v: float) -> float:
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def clamp_range(v: float, lo: float, hi: float) -> float:
    return lo if v < lo else (hi if v > hi else v)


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


def load_existing_img(filename: str, colorspace: str) -> bpy.types.Image:
    filepath = os.path.join(TEXTURES_DIR, filename)
    img = bpy.data.images.load(filepath)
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
        node.interpolation = "Closest"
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
    cap_end: bool = True,
) -> None:
    rings = []
    for i, pt in enumerate(points):
        tangent = (points[i + 1] - pt).normalized() if i < len(points) - 1 else (pt - points[i - 1]).normalized()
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
        v0 = i / max(1, num_rings - 1)
        v1 = (i + 1) / max(1, num_rings - 1)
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
        if cap_end:
            f_end = bm.faces.new(rings[-1])
            f_end.material_index = mat_index
            for lp in f_end.loops:
                lp[uv_layer].uv = (0.5, 1.0)


def add_uv_ruptured_bulb(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    center: Vector,
    radius: float,
    z_stretch: float,
    mat_crater: int,
    mat_vent: int,
    rng: random.Random,
) -> None:
    """Flattened, split-open spore sac with jagged ruptured crater rim."""
    res = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=radius)
    verts = res["verts"]
    for v in verts:
        n_dir = v.co.normalized()
        # Flatten top & pinch into ruptured crater mouth
        bump = 1.0 + rng.uniform(-0.14, 0.14)
        vx = v.co.x * bump * 1.18
        vy = v.co.y * bump * 1.18
        vz = v.co.z * z_stretch * bump
        if n_dir.z > 0.35:
            vz = vz * 0.35 - 0.06
        v.co = center + Vector((vx, vy, vz))

    vert_set = set(verts)
    for f in bm.faces:
        if all(v in vert_set for v in f.verts):
            c_local = f.calc_center_median() - center
            f.material_index = mat_vent if c_local.z > radius * z_stretch * 0.10 else mat_crater
            for lp in f.loops:
                d = (lp.vert.co - center).normalized()
                u = 0.5 + math.atan2(d.y, d.x) / (2.0 * math.pi)
                v_coord = 0.5 - math.asin(clamp_range(d.z, -1.0, 1.0)) / math.pi
                lp[uv_layer].uv = (u, v_coord)


def add_uv_organic_bulb(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    center: Vector,
    radius: float,
    z_stretch: float,
    mat_index: int,
    rng: random.Random,
    subdivisions: int = 1,
) -> None:
    res = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius)
    verts = res["verts"]
    for v in verts:
        bump = 1.0 + rng.uniform(-0.15, 0.18)
        v.co = center + Vector((v.co.x * bump, v.co.y * bump, v.co.z * z_stretch * bump))
    vert_set = set(verts)
    for f in bm.faces:
        if all(v in vert_set for v in f.verts):
            f.material_index = mat_index
            for lp in f.loops:
                d = (lp.vert.co - center).normalized()
                u = 0.5 + math.atan2(d.y, d.x) / (2.0 * math.pi)
                v_coord = 0.5 - math.asin(clamp_range(d.z, -1.0, 1.0)) / math.pi
                lp[uv_layer].uv = (u, v_coord)


def build_sporeplume_textures() -> dict[str, bpy.types.Image]:
    sz = 128
    albedo = [0.0] * (sz * sz * 4)
    rough = [0.0] * (sz * sz * 4)
    emis = [0.0] * (sz * sz * 4)
    height = [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            swirl = tile_fbm(u, v, 8, 3, 733)
            grain = tile_fbm(u, v, 24, 2, 757)
            hot = clamp01(swirl * 0.72 + grain * 0.28)
            height[y * sz + x] = hot
            i = (y * sz + x) * 4
            # Sickly amber-chartreuse toxic spore dust
            albedo[i] = clamp01(0.56 + hot * 0.42)
            albedo[i + 1] = clamp01(0.38 + hot * 0.52)
            albedo[i + 2] = clamp01(0.05 + hot * 0.14)
            albedo[i + 3] = 1.0
            emis[i] = clamp01(0.45 + hot * 0.55)
            emis[i + 1] = clamp01(0.30 + hot * 0.58)
            emis[i + 2] = clamp01(0.04 + hot * 0.10)
            emis[i + 3] = 1.0
            rough[i] = rough[i + 1] = rough[i + 2] = clamp01(0.82 - hot * 0.25)
            rough[i + 3] = 1.0
    return {
        "albedo": save_rgba_png("alien_sporeplume_albedo", sz, albedo, "sRGB"),
        "normal": save_rgba_png("alien_sporeplume_normal", sz, heightmap_to_normal_rgba(height, sz, 2.8), "Non-Color"),
        "rough": save_rgba_png("alien_sporeplume_rough", sz, rough, "Non-Color"),
        "emissive": save_rgba_png("alien_sporeplume_emissive", sz, emis, "sRGB"),
    }


def build_flora_spora_released(variant: int, mats: dict[str, bpy.types.Material]) -> bpy.types.Object:
    rng = random.Random(300 + variant * 61)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Flared/ruptured outer crater base
    base_pts = [
        Vector((0.0, 0.0, -0.05)),
        Vector((0.0, 0.0, 0.15)),
        Vector((0.0, 0.0, 0.34)),
        Vector((0.0, 0.0, 0.46)),
    ]
    add_uv_tapered_tube(bm, uv_layer, base_pts, [0.78, 0.76, 0.70, 0.54], sides=12, mat_index=0, rng=rng, organic_wobble=0.16)

    # Splayed-open chitinous thorns blown outward after impact
    num_spikes = 6 + (variant % 2)
    for i in range(num_spikes):
        ang = (2.0 * math.pi * i) / num_spikes + rng.uniform(-0.18, 0.18)
        dx, dy = math.cos(ang), math.sin(ang)
        spike_pts = [
            Vector((dx * 0.52, dy * 0.52, 0.22)),
            Vector((dx * 0.98, dy * 0.98, 0.34)),
            Vector((dx * 1.34, dy * 1.34, 0.50)),
            Vector((dx * 1.54, dy * 1.54, rng.uniform(0.56, 0.76))),
        ]
        add_uv_tapered_tube(bm, uv_layer, spike_pts, [0.16, 0.11, 0.06, 0.015], sides=6, mat_index=0, rng=rng)

    # Ruptured, deflated spore sacs with glowing vent craters + upward spore jets
    num_sacs = 3 + (variant % 2)
    for s in range(num_sacs):
        ang = (2.0 * math.pi * s) / num_sacs + 0.3
        ox, oy = math.cos(ang) * 0.30, math.sin(ang) * 0.30
        sac_center = Vector((ox, oy, rng.uniform(0.42, 0.54)))
        add_uv_ruptured_bulb(bm, uv_layer, sac_center, rng.uniform(0.25, 0.33), 0.72, mat_crater=1, mat_vent=2, rng=rng)

        # Open erupting spore nozzle chimney above each torn sac
        jet_ang = ang + rng.uniform(-0.35, 0.35)
        jx, jy = math.cos(jet_ang), math.sin(jet_ang)
        vent_pts = [
            sac_center + Vector((0.0, 0.0, 0.04)),
            sac_center + Vector((jx * 0.10, jy * 0.10, 0.24)),
            sac_center + Vector((jx * 0.20, jy * 0.20, rng.uniform(0.42, 0.54))),
        ]
        add_uv_tapered_tube(bm, uv_layer, vent_pts, [0.13, 0.18, 0.22], sides=7, mat_index=2, rng=rng, cap_end=False)

    # Suspended spore puff clusters billowing out of the ruptured core
    for p in range(11):
        p_ang = rng.uniform(0.0, TAU := 2.0 * math.pi)
        p_rad = rng.uniform(0.10, 0.85)
        p_z = rng.uniform(0.68, 1.52)
        p_center = Vector((math.cos(p_ang) * p_rad, math.sin(p_ang) * p_rad, p_z))
        add_uv_organic_bulb(bm, uv_layer, p_center, rng.uniform(0.08, 0.16), rng.uniform(0.8, 1.15), mat_index=2, rng=rng, subdivisions=1)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    name = f"flora_spora_getar_{variant:02d}_released"
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mats["bark"])
    obj.data.materials.append(mats["spore_sac_ruptured"])
    obj.data.materials.append(mats["spore_plume"])
    return obj


def export_glb(obj: bpy.types.Object, filepath: str) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    orig_loc = obj.location.copy()
    obj.location = (0.0, 0.0, 0.0)
    obj.select_set(True)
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
    bpy.ops.wm.read_factory_settings(use_empty=True)

    bark_tex = {
        "albedo": load_existing_img("alien_bark_albedo.png", "sRGB"),
        "normal": load_existing_img("alien_bark_normal.png", "Non-Color"),
        "rough": load_existing_img("alien_bark_rough.png", "Non-Color"),
    }
    sporesac_tex = {
        "albedo": load_existing_img("alien_sporesac_albedo.png", "sRGB"),
        "normal": load_existing_img("alien_sporesac_normal.png", "Non-Color"),
        "rough": load_existing_img("alien_sporesac_rough.png", "Non-Color"),
        "emissive": load_existing_img("alien_sporesac_emissive.png", "sRGB"),
    }
    plume_tex = build_sporeplume_textures()

    mats = {
        "bark": make_textured_material("Mat_AlienBark", bark_tex, emission_strength=0.0),
        "spore_sac_ruptured": make_textured_material("Mat_SporeSacRuptured", sporesac_tex, emission_strength=1.9),
        "spore_plume": make_textured_material("Mat_SporeToxicPlume", plume_tex, emission_strength=2.4),
    }

    objs = [
        build_flora_spora_released(1, mats),
        build_flora_spora_released(2, mats),
    ]
    for idx, obj in enumerate(objs):
        obj.location = (idx * 4.5, 0.0, 0.0)
        glb_path = os.path.join(MODELS_DIR, f"{obj.name}.glb")
        export_glb(obj, glb_path)
        print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
