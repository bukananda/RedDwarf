"""Retro sci-fi SAR Crew Revival Defibrillator Kit generator.

Run headless:
    blender --background --python blender/generate_revival.py

Generates:
    - 128x128 textured PBR maps in assets/textures/
    - Editable Blender file: blender/revival.blend
    - Game-ready GLB: assets/models/prop_revival.glb
"""

import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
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


def heightmap_to_normal_rgba(height: list[float], size: int, strength: float = 2.6) -> list[float]:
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


def make_pbr_tex(name_prefix: str, base_rgb: tuple[float, float, float], rough_val: float, seed: int, metallic: float = 0.25, stripe_rgb: tuple[float, float, float] | None = None) -> bpy.types.Material:
    sz = 128
    alb = [0.0] * (sz * sz * 4)
    rgh = [0.0] * (sz * sz * 4)
    hgt = [0.0] * (sz * sz)

    for y in range(sz):
        v = y / sz
        for x in range(sz):
            u = x / sz
            fbm = tile_fbm(u, v, 8, 3, seed)
            grit = hash2d(x, y, seed + 17) * 0.05
            edge_wear = max(0.0, 0.24 - min(u, 1.0 - u, v, 1.0 - v)) * 1.2
            col = [
                base_rgb[0] * (0.88 + fbm * 0.24 + grit) + edge_wear * 0.12,
                base_rgb[1] * (0.88 + fbm * 0.24 + grit) + edge_wear * 0.12,
                base_rgb[2] * (0.88 + fbm * 0.24 + grit) + edge_wear * 0.12,
            ]
            if stripe_rgb is not None and 0.40 < v < 0.60:
                col = [stripe_rgb[0] * (0.90 + fbm * 0.20), stripe_rgb[1] * (0.90 + fbm * 0.20), stripe_rgb[2] * (0.90 + fbm * 0.20)]

            i = (y * sz + x) * 4
            alb[i] = clamp01(col[0])
            alb[i + 1] = clamp01(col[1])
            alb[i + 2] = clamp01(col[2])
            alb[i + 3] = 1.0
            hgt[y * sz + x] = clamp01(fbm * 0.70 + grit * 2.0)
            rv = clamp01(rough_val + (0.5 - fbm) * 0.16 - edge_wear * 0.18)
            rgh[i] = rgh[i + 1] = rgh[i + 2] = rv
            rgh[i + 3] = 1.0

    mat = bpy.data.materials.new(name=f"Mat_{name_prefix}")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tc = nt.nodes.new("ShaderNodeTexCoord")

    def add_img(img: bpy.types.Image, y_off: float) -> bpy.types.ShaderNodeTexImage:
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        node.interpolation = "Closest"
        node.location = (-460, y_off)
        nt.links.new(tc.outputs["UV"], node.inputs["Vector"])
        return node

    t_alb = add_img(save_rgba_png(f"{name_prefix}_albedo", sz, alb, "sRGB"), 260)
    t_rgh = add_img(save_rgba_png(f"{name_prefix}_rough", sz, rgh, "Non-Color"), 0)
    t_nrm = add_img(save_rgba_png(f"{name_prefix}_normal", sz, heightmap_to_normal_rgba(hgt, sz, 2.2), "Non-Color"), -260)
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.location = (-180, -260)
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(t_nrm.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def make_emissive_material(name: str, color: tuple[float, float, float, float], emit_strength: float) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Metallic"].default_value = 0.15
        bsdf.inputs["Roughness"].default_value = 0.25
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = color
            bsdf.inputs["Emission Strength"].default_value = emit_strength
    return mat


def make_flat_material(name: str, color: tuple[float, float, float, float], metallic: float, roughness: float) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
    return mat


def assign_uvs(bm: bmesh.types.BMesh, uv_layer: bmesh.types.BMLayerItem, verts: list[bmesh.types.BMVert], mat_idx: int) -> None:
    vset = set(verts)
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx
            n = f.normal
            for lp in f.loops:
                p = lp.vert.co
                if abs(n.z) >= abs(n.x) and abs(n.z) >= abs(n.y):
                    lp[uv_layer].uv = (p.x * 2.5 + 0.5, p.y * 2.5 + 0.5)
                elif abs(n.x) >= abs(n.y):
                    lp[uv_layer].uv = (p.y * 2.5 + 0.5, p.z * 2.5 + 0.5)
                else:
                    lp[uv_layer].uv = (p.x * 2.5 + 0.5, p.z * 2.5 + 0.5)


def add_box(bm: bmesh.types.BMesh, uv_layer: bmesh.types.BMLayerItem, size: tuple[float, float, float], center: tuple[float, float, float], mat_idx: int, bevel_w: float = 0.0, rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> None:
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    xform = Matrix.Translation(center) @ Euler(rot_euler).to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    for v in verts:
        v.co = xform @ v.co
    vset = set(verts)
    if bevel_w > 0.0:
        edges = [e for e in bm.edges if all(v in vset for v in e.verts)]
        b_res = bmesh.ops.bevel(bm, geom=edges, offset=bevel_w, segments=1, affect="EDGES")
        vset.update(b_res.get("verts", []))
    assign_uvs(bm, uv_layer, list(vset), mat_idx)


def main() -> None:
    clear_scene()
    mats = [
        make_pbr_tex("revival_case", (0.86, 0.89, 0.92), 0.42, 8301, metallic=0.22, stripe_rgb=(0.16, 0.78, 0.92)),
        make_pbr_tex("revival_trim", (0.14, 0.17, 0.22), 0.58, 8403, metallic=0.45),
        make_emissive_material("RevivalPulseCyan", (0.18, 0.95, 0.86, 1.0), 2.4),
        make_flat_material("RevivalMetal", (0.78, 0.83, 0.88, 1.0), 0.85, 0.26),
        make_emissive_material("RevivalCrossGreen", (0.20, 0.96, 0.54, 1.0), 1.6),
    ]

    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Main armored AED / defibrillator pack chassis
    add_box(bm, uv, (0.31, 0.17, 0.13), (0.0, 0.0, -0.01), 0, bevel_w=0.008)
    # Dark rubber shock-absorber corner bumpers
    for cx in (-0.148, 0.148):
        for cy in (-0.078, 0.078):
            add_box(bm, uv, (0.028, 0.028, 0.142), (cx, cy, -0.01), 1, bevel_w=0.003)
    # Top biometric diagnostic screen & glowing heartbeat bar
    add_box(bm, uv, (0.18, 0.11, 0.018), (0.0, 0.0, 0.058), 1, bevel_w=0.003)
    add_box(bm, uv, (0.14, 0.022, 0.008), (0.0, 0.018, 0.068), 2, bevel_w=0.002)
    add_box(bm, uv, (0.06, 0.018, 0.008), (-0.03, -0.024, 0.068), 4, bevel_w=0.001)
    add_box(bm, uv, (0.018, 0.052, 0.008), (-0.03, -0.024, 0.068), 4, bevel_w=0.001)
    # Dual shock paddles docked on front/sides with metallic contact plates
    for px in (-0.10, 0.10):
        add_box(bm, uv, (0.062, 0.048, 0.068), (px, -0.095, 0.008), 1, bevel_w=0.004)
        add_box(bm, uv, (0.048, 0.016, 0.048), (px, -0.118, 0.008), 3, bevel_w=0.002)
        add_box(bm, uv, (0.026, 0.024, 0.052), (px, -0.088, 0.048), 2, bevel_w=0.002)
    # Top carry handle
    add_box(bm, uv, (0.018, 0.022, 0.044), (-0.072, 0.0, 0.076), 3, bevel_w=0.003)
    add_box(bm, uv, (0.018, 0.022, 0.044), (0.072, 0.0, 0.076), 3, bevel_w=0.003)
    add_box(bm, uv, (0.164, 0.026, 0.020), (0.0, 0.0, 0.100), 1, bevel_w=0.004)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    mesh = bpy.data.meshes.new("prop_revival_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("prop_revival", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(PROJECT_DIR, "blender", "revival.blend"))
    os.makedirs(MODELS_DIR, exist_ok=True)
    out_glb = os.path.join(MODELS_DIR, "prop_revival.glb")
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB")
    print(f"Exported {out_glb}")


if __name__ == "__main__":
    main()
