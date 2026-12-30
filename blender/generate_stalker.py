"""Retro-gritty alien predator 'Drift Stalker' generator for Ekspedisi Katai Merah.

Builds an eye-less floating ecological horror predator with:
  - StalkerBody: Hunched ribbed chitin mantle, flared acoustic sensory crest (no eyes),
    glowing inner maw fissure, and segmented dorsal spine
  - 6 independent hanging barbed tendrils (TendrilFrontL/R, TendrilMidL/R, TendrilRearL/R)
    with socket pivots so Godot can animate eerie hovering & undulating sway procedurally

Orientation:
  - +Y in Blender -> -Z in Godot (sensory crest / maw faces forward)
  - +Z in Blender -> +Y in Godot (floating ~1.5..2.8m above ground Z=0)

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_stalker.py
"""

import math
import os
import random
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "drift_stalker.blend")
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


def heightmap_to_normal_rgba(height: list[float], size: int, strength: float = 3.4) -> list[float]:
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


def generate_stalker_textures() -> dict[str, dict[str, bpy.types.Image]]:
    sz = 128

    # 1. Slick Wet Obsidian-Plum Carapace Chitin (ribbed & scarred)
    c_alb, c_rgh, c_hgt = [0.0] * (sz * sz * 4), [0.0] * (sz * sz * 4), [0.0] * (sz * sz)
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            rib = abs(math.sin(v * math.pi * 10.0 + tile_fbm(u, v, 4, 2, 1701) * 1.4))
            mottle = tile_fbm(u, v, 10, 3, 1723)
            h = clamp01(rib * 0.55 + mottle * 0.45)
            c_hgt[y * sz + x] = h
            i = (y * sz + x) * 4
            c_alb[i] = clamp01(0.05 + rib * 0.06 + mottle * 0.06)
            c_alb[i + 1] = clamp01(0.025 + mottle * 0.035)
            c_alb[i + 2] = clamp01(0.055 + rib * 0.05 + mottle * 0.06)
            c_alb[i + 3] = 1.0
            # Slick wet chitin highlights catch player flashlight
            rv = clamp01(0.48 - rib * 0.22 + (1.0 - mottle) * 0.14)
            c_rgh[i] = c_rgh[i + 1] = c_rgh[i + 2] = rv
            c_rgh[i + 3] = 1.0

    # 2. Inner Acoustic Flesh / Tendril Membrane (pale grey-crimson with faint red bioluminescent veins)
    f_alb, f_rgh, f_emi, f_hgt = (
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz * 4),
        [0.0] * (sz * sz),
    )
    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            n = tile_fbm(u, v, 8, 3, 1759)
            vein = clamp01(1.0 - abs(n - 0.5) * 8.0)
            vein = vein * vein
            f_hgt[y * sz + x] = clamp01(n * 0.7 + vein * 0.3)
            i = (y * sz + x) * 4
            f_alb[i] = clamp01(0.24 + vein * 0.55)
            f_alb[i + 1] = clamp01(0.11 + vein * 0.08)
            f_alb[i + 2] = clamp01(0.14 + vein * 0.10)
            f_alb[i + 3] = 1.0
            f_emi[i] = clamp01(0.06 + vein * 0.78)
            f_emi[i + 1] = clamp01(0.01 + vein * 0.10)
            f_emi[i + 2] = clamp01(0.02 + vein * 0.08)
            f_emi[i + 3] = 1.0
            rv = clamp01(0.55 - vein * 0.25)
            f_rgh[i] = f_rgh[i + 1] = f_rgh[i + 2] = rv
            f_rgh[i + 3] = 1.0

    return {
        "chitin": {
            "albedo": save_rgba_png("stalker_chitin_albedo", sz, c_alb, "sRGB"),
            "normal": save_rgba_png("stalker_chitin_normal", sz, heightmap_to_normal_rgba(c_hgt, sz, 3.6), "Non-Color"),
            "rough": save_rgba_png("stalker_chitin_rough", sz, c_rgh, "Non-Color"),
        },
        "flesh": {
            "albedo": save_rgba_png("stalker_flesh_albedo", sz, f_alb, "sRGB"),
            "normal": save_rgba_png("stalker_flesh_normal", sz, heightmap_to_normal_rgba(f_hgt, sz, 3.0), "Non-Color"),
            "rough": save_rgba_png("stalker_flesh_rough", sz, f_rgh, "Non-Color"),
            "emissive": save_rgba_png("stalker_flesh_emissive", sz, f_emi, "sRGB"),
        },
    }


def make_pbr_material(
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

    bsdf.inputs["Specular IOR Level"].default_value = 0.42
    return mat


def make_maw_material() -> bpy.types.Material:
    mat = bpy.data.materials.new(name="Mat_StalkerMawGlow")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        c = (0.95, 0.16, 0.08, 1.0)
        bsdf.inputs["Base Color"].default_value = c
        bsdf.inputs["Roughness"].default_value = 0.25
        bsdf.inputs["Emission Color"].default_value = c
        bsdf.inputs["Emission Strength"].default_value = 2.0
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

    if rings:
        fb = bm.faces.new(list(reversed(rings[0])))
        fb.material_index = mat_index
        for lp in fb.loops:
            lp[uv_layer].uv = (0.5, 0.0)
        ft = bm.faces.new(rings[-1])
        ft.material_index = mat_index
        for lp in ft.loops:
            lp[uv_layer].uv = (0.5, 1.0)


def build_drift_stalker(mats: list[bpy.types.Material]) -> bpy.types.Object:
    """Material indices: 0=chitin, 1=flesh_veined, 2=maw_glow."""
    rng = random.Random(1901)
    root = bpy.data.objects.new("StalkerRoot", None)
    bpy.context.scene.collection.objects.link(root)

    # 1. Main Floating Mantle, Acoustic Sensory Crest (eye-less), Maw Fissure & Dorsal Spine
    bm_b = bmesh.new()
    uv_b = bm_b.loops.layers.uv.new("UVMap")

    # Hunched arched carapace body hovering at Z = 1.65..2.75 (+Y forward)
    body_pts = [
        Vector((0.0, 0.55, 2.02)),   # Front prow/snout (eye-less sensory head)
        Vector((0.0, 0.35, 2.28)),   # Acoustic brow
        Vector((0.0, 0.05, 2.48)),   # High hunched dorsal crown
        Vector((0.0, -0.35, 2.38)),  # Mid mantle
        Vector((0.0, -0.78, 2.12)),  # Tapered tail rib
        Vector((0.0, -1.18, 1.82)),  # Tail tip curving down
    ]
    body_radii = [
        (0.24, 0.28),
        (0.42, 0.44),
        (0.54, 0.56),
        (0.46, 0.48),
        (0.26, 0.28),
        (0.06, 0.08),
    ]
    add_lofted_tube(bm_b, uv_b, body_pts, body_radii, sides=12, mat_index=0, rng=rng, wobble=0.06)

    # Underbelly acoustic sac & glowing vertical maw slit (+Y front-underside)
    sac_pts = [
        Vector((0.0, 0.48, 1.92)),
        Vector((0.0, 0.20, 1.82)),
        Vector((0.0, -0.18, 1.85)),
        Vector((0.0, -0.52, 1.98)),
    ]
    sac_radii = [(0.18, 0.16), (0.34, 0.28), (0.30, 0.24), (0.12, 0.12)]
    add_lofted_tube(bm_b, uv_b, sac_pts, sac_radii, sides=10, mat_index=1, rng=rng, wobble=0.06)

    # Glowing inner vertical sensory/maw slit on front face (+Y)
    maw_pts = [
        Vector((0.0, 0.59, 1.86)),
        Vector((0.0, 0.62, 2.02)),
        Vector((0.0, 0.56, 2.18)),
    ]
    add_lofted_tube(bm_b, uv_b, maw_pts, [(0.05, 0.04), (0.09, 0.06), (0.04, 0.03)], sides=8, mat_index=2)

    # Twin flared eye-less acoustic sensory horns/antennae sweeping up & back from head
    for sx in (-1.0, 1.0):
        horn_pts = [
            Vector((sx * 0.24, 0.36, 2.26)),
            Vector((sx * 0.58, 0.24, 2.58)),
            Vector((sx * 0.82, -0.05, 2.84)),
            Vector((sx * 0.72, -0.34, 2.98)),
        ]
        add_lofted_tube(bm_b, uv_b, horn_pts, [(0.13, 0.10), (0.09, 0.08), (0.05, 0.05), (0.015, 0.015)], sides=7, mat_index=0)

        # Lower mandible sensory feelers flanking the maw
        fang_pts = [
            Vector((sx * 0.18, 0.45, 1.92)),
            Vector((sx * 0.26, 0.68, 1.78)),
            Vector((sx * 0.16, 0.78, 1.62)),
        ]
        add_lofted_tube(bm_b, uv_b, fang_pts, [(0.07, 0.07), (0.045, 0.045), (0.015, 0.015)], sides=6, mat_index=1)

    # Dorsal chitin spines running along the arched back
    for sp_idx, t in enumerate((0.25, 0.42, 0.60, 0.78)):
        py = lerp(0.35, -0.85, t)
        pz = 2.48 - 0.6 * (t - 0.35) ** 2
        sp_pts = [
            Vector((0.0, py, pz - 0.05)),
            Vector((0.0, py - 0.12, pz + 0.34 - sp_idx * 0.04)),
            Vector((0.0, py - 0.28, pz + 0.56 - sp_idx * 0.06)),
        ]
        add_lofted_tube(bm_b, uv_b, sp_pts, [(0.10, 0.08), (0.06, 0.05), (0.015, 0.015)], sides=5, mat_index=0)

    bmesh.ops.recalc_face_normals(bm_b, faces=bm_b.faces)
    for f in bm_b.faces:
        f.smooth = True
    body_mesh = bpy.data.meshes.new("StalkerBody_Mesh")
    bm_b.to_mesh(body_mesh)
    bm_b.free()
    body_obj = bpy.data.objects.new("StalkerBody", body_mesh)
    body_obj.parent = root
    bpy.context.scene.collection.objects.link(body_obj)
    for m in mats:
        body_obj.data.materials.append(m)

    # 2. Six Independent Hanging Barbed Tendrils (pivoted under mantle so Godot animates sway)
    tendril_specs = [
        ("TendrilFrontL", (-0.34, 0.24, 1.88), -0.35, 0.25, 1.55),
        ("TendrilFrontR", (0.34, 0.24, 1.88), 0.35, 0.25, 1.55),
        ("TendrilMidL", (-0.44, -0.10, 1.86), -0.45, -0.05, 1.72),
        ("TendrilMidR", (0.44, -0.10, 1.86), 0.45, -0.05, 1.72),
        ("TendrilRearL", (-0.28, -0.48, 1.92), -0.28, -0.32, 1.48),
        ("TendrilRearR", (0.28, -0.48, 1.92), 0.28, -0.32, 1.48),
    ]
    for t_name, socket_pos, out_x, out_y, length in tendril_specs:
        bm_t = bmesh.new()
        uv_t = bm_t.loops.layers.uv.new("UVMap")
        t_pts = [
            Vector((0.0, 0.0, 0.0)),
            Vector((out_x * 0.25, out_y * 0.2, -length * 0.25)),
            Vector((out_x * 0.45, out_y * 0.35, -length * 0.55)),
            Vector((out_x * 0.20, out_y * 0.15, -length * 0.82)),
            Vector((out_x * 0.10, out_y * 0.05, -length)),
        ]
        t_rads = [(0.10, 0.10), (0.075, 0.075), (0.055, 0.055), (0.032, 0.032), (0.012, 0.012)]
        add_lofted_tube(bm_t, uv_t, t_pts, t_rads, sides=7, mat_index=1, rng=rng, wobble=0.08)

        # Small chitinous barbs halfway down each tendril
        for b_frac in (0.45, 0.70):
            bi = 2 if b_frac < 0.6 else 3
            bp = t_pts[bi]
            b_sign = 1.0 if out_x >= 0 else -1.0
            barb_pts = [
                bp,
                bp + Vector((b_sign * 0.14, 0.05, -0.08)),
                bp + Vector((b_sign * 0.22, 0.08, -0.18)),
            ]
            add_lofted_tube(bm_t, uv_t, barb_pts, [(0.035, 0.035), (0.02, 0.02), (0.006, 0.006)], sides=5, mat_index=0)

        bmesh.ops.recalc_face_normals(bm_t, faces=bm_t.faces)
        for f in bm_t.faces:
            f.smooth = True
        t_mesh = bpy.data.meshes.new(t_name + "_Mesh")
        bm_t.to_mesh(t_mesh)
        bm_t.free()
        t_obj = bpy.data.objects.new(t_name, t_mesh)
        t_obj.parent = body_obj  # Parented to StalkerBody so hovering moves tendrils together!
        t_obj.location = socket_pos
        bpy.context.scene.collection.objects.link(t_obj)
        for m in mats:
            t_obj.data.materials.append(m)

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
    tex = generate_stalker_textures()

    mats = [
        make_pbr_material("Mat_StalkerChitin", tex["chitin"]),
        make_pbr_material("Mat_StalkerFlesh", tex["flesh"], emission_strength=0.65),
        make_maw_material(),
    ]

    stalker = build_drift_stalker(mats)
    glb_path = os.path.join(MODELS_DIR, "creature_drift_stalker.glb")
    export_glb(stalker, glb_path)
    print(f"Exported: {glb_path}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
