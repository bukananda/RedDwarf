"""Retro-gritty Red Dwarf alien grass & groundcover generator.

Run headless:
    blender --background --python blender/generate_grass.py

Generates:
    - Low-res crunchy PNG textures (128x128) in assets/textures/
    - Editable Blender scene: blender/alien_grass.blend
	- V-folded low-poly UV-mapped GLBs in assets/models/:
		* flora_grass_clump_01.glb         (valley scrub grass clump)
		* flora_grass_tall_02.glb          (wetland/pond-edge tall alien reeds)
		* flora_grass_patch_03.glb         (wide low groundcover grass patch)
		* flora_grass_savanna_tall_04.glb  (very tall golden savanna elephant grass)
		* flora_grass_medium_05.glb        (medium waist-high grass between low and tall)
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
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "alien_grass.blend")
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


def _build_blade_tex_set(
    prefix: str,
    root_col: tuple[float, float, float],
    mid_col: tuple[float, float, float],
    tip_col: tuple[float, float, float],
    seed: int,
) -> dict[str, bpy.types.Image]:
    sz = 128
    albedo = [0.0] * (sz * sz * 4)
    rough = [0.0] * (sz * sz * 4)
    height = [0.0] * (sz * sz)

    for y in range(sz):
        v = y / (sz - 1)  # 0 bottom root -> 1 blade tip
        for x in range(sz):
            u = x / sz
            rib = 0.5 + 0.5 * math.cos((u * 2.0 - 1.0) * math.pi)
            grain = tile_fbm(u * 2.5, v * 0.45, 8, 3, seed)
            speck = hash2d(x, y, seed + 53) * 0.08
            mix_t = clamp01(v + (grain - 0.5) * 0.16)

            if mix_t < 0.52:
                k = mix_t / 0.52
                r = lerp(root_col[0], mid_col[0], k)
                g = lerp(root_col[1], mid_col[1], k)
                b = lerp(root_col[2], mid_col[2], k)
            else:
                k = (mix_t - 0.52) / 0.48
                r = lerp(mid_col[0], tip_col[0], k)
                g = lerp(mid_col[1], tip_col[1], k)
                b = lerp(mid_col[2], tip_col[2], k)

            shade = clamp01(0.76 + rib * 0.18 + (grain - 0.5) * 0.24 + speck - 0.04)
            i = (y * sz + x) * 4
            albedo[i] = clamp01(r * shade)
            albedo[i + 1] = clamp01(g * shade)
            albedo[i + 2] = clamp01(b * shade)
            albedo[i + 3] = 1.0

            h = clamp01(rib * 0.55 + grain * 0.45)
            height[y * sz + x] = h

            r_val = clamp01(0.86 - v * 0.18 + (0.5 - grain) * 0.14)
            rough[i] = rough[i + 1] = rough[i + 2] = r_val
            rough[i + 3] = 1.0

    return {
        "albedo": save_rgba_png(f"{prefix}_albedo", sz, albedo, "sRGB"),
        "normal": save_rgba_png(f"{prefix}_normal", sz, heightmap_to_normal_rgba(height, sz, 2.6), "Non-Color"),
        "rough": save_rgba_png(f"{prefix}_rough", sz, rough, "Non-Color"),
    }


def make_grass_material(name: str, tex_set: dict[str, bpy.types.Image]) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.use_backface_culling = False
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

    t_alb = add_tex_node(tex_set["albedo"], 260)
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    t_rgh = add_tex_node(tex_set["rough"], 0)
    nt.links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    t_nrm = add_tex_node(tex_set["normal"], -260)
    nrm_map = nt.nodes.new("ShaderNodeNormalMap")
    nrm_map.location = (-180, -260)
    nt.links.new(t_nrm.outputs["Color"], nrm_map.inputs["Color"])
    nt.links.new(nrm_map.outputs["Normal"], bsdf.inputs["Normal"])

    bsdf.inputs["Specular IOR Level"].default_value = 0.22
    return mat


def add_curved_grass_blade(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    base_pos: Vector,
    yaw: float,
    height: float,
    base_width: float,
    lean: float,
    bend_power: float = 1.65,
    segs: int = 4,
    double_sided: bool = True,
) -> None:
    """Adds a crisp V-creased 3D grass blade anchored slightly below ground (z = -0.04)."""
    fwd = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    side = Vector((-math.sin(yaw), math.cos(yaw), 0.0))
    crease_back = -fwd

    rows = []
    for s in range(segs):
        t = s / float(segs)
        w = base_width * (1.0 - t * 0.78)
        z = -0.03 + height * (t * 0.96 - (t * t) * 0.12)
        reach = lean * (t ** bend_power)
        center = base_pos + fwd * reach + Vector((0.0, 0.0, z))
        v_left = bm.verts.new(center - side * (w * 0.5) + crease_back * (w * 0.20))
        v_mid = bm.verts.new(center + fwd * (w * 0.10))
        v_right = bm.verts.new(center + side * (w * 0.5) + crease_back * (w * 0.20))
        rows.append((t, v_left, v_mid, v_right))

    tip_pos = base_pos + fwd * lean + Vector((0.0, 0.0, -0.03 + height * 0.88))
    v_tip = bm.verts.new(tip_pos)

    def make_tri(va, vb, vc, uva, uvb, uvc):
        try:
            f = bm.faces.new((va, vb, vc))
            f.smooth = True
            f.material_index = 0
            f.loops[0][uv_layer].uv = uva
            f.loops[1][uv_layer].uv = uvb
            f.loops[2][uv_layer].uv = uvc
        except ValueError:
            pass
        if double_sided:
            try:
                fb = bm.faces.new((vc, vb, va))
                fb.smooth = True
                fb.material_index = 0
                fb.loops[0][uv_layer].uv = uvc
                fb.loops[1][uv_layer].uv = uvb
                fb.loops[2][uv_layer].uv = uva
            except ValueError:
                pass

    for s in range(segs - 1):
        t0, l0, m0, r0 = rows[s]
        t1, l1, m1, r1 = rows[s + 1]
        make_tri(l0, m0, m1, (0.05, t0), (0.50, t0), (0.50, t1))
        make_tri(l0, m1, l1, (0.05, t0), (0.50, t1), (0.05, t1))
        make_tri(m0, r0, r1, (0.50, t0), (0.95, t0), (0.95, t1))
        make_tri(m0, r1, m1, (0.50, t0), (0.95, t1), (0.50, t1))

    t_last, l_last, m_last, r_last = rows[-1]
    make_tri(l_last, m_last, v_tip, (0.08, t_last), (0.50, t_last), (0.50, 1.0))
    make_tri(m_last, r_last, v_tip, (0.50, t_last), (0.92, t_last), (0.50, 1.0))


def build_grass_object(
    name: str,
    mat: bpy.types.Material,
    blade_count: int,
    radius_range: tuple[float, float],
    height_range: tuple[float, float],
    width_range: tuple[float, float],
    lean_range: tuple[float, float],
    seed: int,
) -> bpy.types.Object:
    rng = random.Random(seed)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    for i in range(blade_count):
        ang = (i / float(blade_count)) * math.tau + rng.uniform(-0.35, 0.35)
        r = math.sqrt(rng.uniform(0.0, 1.0)) * (radius_range[1] - radius_range[0]) + radius_range[0]
        base_pos = Vector((math.cos(ang) * r, math.sin(ang) * r, 0.0))
        yaw = ang + rng.uniform(-0.85, 0.85)
        h = rng.uniform(height_range[0], height_range[1])
        w = rng.uniform(width_range[0], width_range[1])
        lean = rng.uniform(lean_range[0], lean_range[1])
        add_curved_grass_blade(bm, uv_layer, base_pos, yaw, h, w, lean)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def export_glb(obj: bpy.types.Object, filepath: str) -> None:
    orig_loc = obj.location.copy()
    obj.location = (0.0, 0.0, 0.0)
    bpy.ops.object.select_all(action="DESELECT")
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
    clear_scene()

    scrub_tex = _build_blade_tex_set(
        "alien_grass_scrub",
        root_col=(0.20, 0.09, 0.07),   # dark iron-rich Martian soil root
        mid_col=(0.43, 0.33, 0.20),    # dusty amber-olive stalk
        tip_col=(0.32, 0.48, 0.41),    # muted sage-teal tips
        seed=811,
    )
    reed_tex = _build_blade_tex_set(
        "alien_grass_reed",
        root_col=(0.14, 0.11, 0.13),   # damp dark wetland root
        mid_col=(0.18, 0.40, 0.39),    # deep alien teal blade
        tip_col=(0.38, 0.68, 0.62),    # pale bioluminescent-tinted tip
        seed=929,
    )
    savanna_tall_tex = _build_blade_tex_set(
        "alien_grass_savanna_tall",
        root_col=(0.22, 0.12, 0.06),   # warm earthy savanna root
        mid_col=(0.56, 0.42, 0.18),    # golden ochre savanna stalk
        tip_col=(0.82, 0.66, 0.30),    # sun-bleached amber-wheat tips
        seed=1049,
    )
    medium_tex = _build_blade_tex_set(
        "alien_grass_medium",
        root_col=(0.18, 0.11, 0.06),   # earthy root
        mid_col=(0.38, 0.42, 0.19),    # olive-sage mid stalk
        tip_col=(0.62, 0.64, 0.30),    # sunlit golden-sage tip
        seed=1163,
    )

    mat_scrub = make_grass_material("Mat_AlienGrassScrub", scrub_tex)
    mat_reed = make_grass_material("Mat_AlienGrassReed", reed_tex)
    mat_savanna_tall = make_grass_material("Mat_AlienGrassSavannaTall", savanna_tall_tex)
    mat_medium = make_grass_material("Mat_AlienGrassMedium", medium_tex)

    objects = [
        build_grass_object(
            "flora_grass_clump_01",
            mat_scrub,
            blade_count=10,
            radius_range=(0.02, 0.26),
            height_range=(0.36, 0.60),
            width_range=(0.075, 0.115),
            lean_range=(0.16, 0.34),
            seed=101,
        ),
        build_grass_object(
            "flora_grass_tall_02",
            mat_reed,
            blade_count=11,
            radius_range=(0.03, 0.30),
            height_range=(0.68, 1.08),
            width_range=(0.085, 0.13),
            lean_range=(0.22, 0.44),
            seed=202,
        ),
        build_grass_object(
            "flora_grass_patch_03",
            mat_scrub,
            blade_count=20,
            radius_range=(0.05, 0.72),
            height_range=(0.26, 0.50),
            width_range=(0.08, 0.125),
            lean_range=(0.18, 0.38),
            seed=303,
        ),
        build_grass_object(
            "flora_grass_savanna_tall_04",
            mat_savanna_tall,
            blade_count=15,
            radius_range=(0.04, 0.46),
            height_range=(1.45, 2.35),
            width_range=(0.10, 0.16),
            lean_range=(0.35, 0.78),
            seed=404,
        ),
        build_grass_object(
            "flora_grass_medium_05",
            mat_medium,
            blade_count=13,
            radius_range=(0.03, 0.38),
            height_range=(0.88, 1.32),
            width_range=(0.09, 0.14),
            lean_range=(0.26, 0.52),
            seed=505,
        ),
    ]

    for idx, obj in enumerate(objects):
        obj.location = (idx * 2.5, 0.0, 0.0)
        glb_path = os.path.join(MODELS_DIR, f"{obj.name}.glb")
        export_glb(obj, glb_path)
        print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
