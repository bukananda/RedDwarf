"""Sculpted Red-Dwarf valley terrain generator for Sector 01 (Ekspedisi Katai Merah).

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_terrain.py

Generates:
    - Editable Blender file: blender/terrain_sector_01.blend
    - Game-ready GLB with concave physics collider: assets/models/env_terrain_sector_01.glb
    - Deterministic height table printed cleanly for grounding scene props in world_sector_01.tscn
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND_PATH = os.path.join(PROJECT_DIR, "blender", "terrain_sector_01.blend")
MODELS_DIR = os.path.join(PROJECT_DIR, "assets", "models")
TEXTURES_DIR = os.path.join(PROJECT_DIR, "assets", "textures")


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def clamp01(v: float) -> float:
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = clamp01((x - edge0) / max(1e-6, edge1 - edge0))
    return t * t * (3.0 - 2.0 * t)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def hash2d(ix: int, iy: int, seed: int) -> float:
    n = ix * 374761393 + iy * 668265263 + seed * 1442695041
    n = (n ^ (n >> 13)) * 1274126177
    n = n ^ (n >> 16)
    return (n & 0x7FFFFFFF) / 2147483647.0


def value_noise(x: float, z: float, scale: float, seed: int) -> float:
    sx = x / scale
    sz = z / scale
    ix = math.floor(sx)
    iz = math.floor(sz)
    fx = sx - ix
    fz = sz - iz
    ux = fx * fx * (3.0 - 2.0 * fx)
    uz = fz * fz * (3.0 - 2.0 * fz)
    return lerp(
        lerp(hash2d(ix, iz, seed), hash2d(ix + 1, iz, seed), ux),
        lerp(hash2d(ix, iz + 1, seed), hash2d(ix + 1, iz + 1, seed), ux),
        uz,
    )


def fbm(x: float, z: float, base_scale: float = 16.0, octaves: int = 4, seed: int = 404) -> float:
    total = 0.0
    amp = 0.5
    norm = 0.0
    sc = base_scale
    for o in range(octaves):
        total += (value_noise(x, z, sc, seed + o * 59) * 2.0 - 1.0) * amp
        norm += amp
        amp *= 0.5
        sc *= 0.5
    return total / max(1e-6, norm)


def crater_offset(gx: float, gz: float, cx: float, cz: float, radius: float, depth: float, rim: float) -> float:
    d = math.hypot(gx - cx, gz - cz) / max(1e-5, radius)
    if d >= 1.55:
        return 0.0
    bowl = -depth * (1.0 - smoothstep(0.0, 0.88, d))
    rim_ring = rim * math.exp(-((d - 0.96) ** 2) / 0.045)
    return bowl + rim_ring


def height_at_godot(gx: float, gz: float) -> float:
    """Deterministic Red-Dwarf valley height in Godot world space (Y-up, -Z forward)."""
    # Broad rolling terrain + tactile medium ridges + gravel micro-undulation
    macro = fbm(gx + 11.0, gz - 7.0, base_scale=24.0, octaves=3, seed=101) * 1.65
    ridges = fbm(gx - 3.0, gz + 19.0, base_scale=9.5, octaves=3, seed=211) * 0.58
    micro = fbm(gx, gz, base_scale=3.8, octaves=2, seed=307) * 0.16

    # Shallow winding gully running roughly from Dropship (-Z) toward central valley
    gully_center_x = math.sin(gz * 0.075) * 4.2
    gully_dist = abs(gx - gully_center_x)
    gully_dip = -0.55 * (1.0 - smoothstep(2.5, 13.0, gully_dist)) * smoothstep(6.0, -8.0, gz)

    # Two distinct impact / spore craters in the valley floor
    c1 = crater_offset(gx, gz, -1.5, -16.5, radius=4.8, depth=0.62, rim=0.26)
    c2 = crater_offset(gx, gz, 6.2, -29.0, radius=6.4, depth=0.78, rim=0.30)

    # Outer valley bowl perimeter rising cleanly under/around cliffs
    dx_wall = max(0.0, abs(gx) - 27.0) / 36.0
    dz_north = max(0.0, -45.0 - gz) / 32.0
    dz_south = max(0.0, gz - 25.0) / 32.0
    bowl_rise = (dx_wall * dx_wall * 3.8 + dz_north * dz_north * 4.4 + dz_south * dz_south * 3.2)

    h = macro + ridges + micro + gully_dip + c1 + c2 + bowl_rise

    # 1. Level compacted clearing for DropshipSAR at (0, 17)
    d_ship = math.hypot(gx - 0.0, gz - 17.0)
    w_ship = 1.0 - smoothstep(10.5, 17.5, d_ship)
    # Subtle scorched perimeter berm just outside the pad
    ship_berm = 0.24 * math.exp(-((d_ship - 14.5) ** 2) / 6.5)
    h = lerp(h + ship_berm, 0.0, w_ship)

    # 2. Level slightly elevated bluff terrace for ResearchOutpost at (-20, -34)
    d_outpost = math.hypot(gx - (-20.0), gz - (-34.0))
    w_outpost = 1.0 - smoothstep(5.4, 12.2, d_outpost)
    outpost_y = 0.75
    h = lerp(h, outpost_y, w_outpost)

    return round(h, 4)


def load_soil_image(filename: str, colorspace: str) -> bpy.types.Image:
    path = os.path.join(TEXTURES_DIR, filename)
    img = bpy.data.images.load(path)
    img.colorspace_settings.name = colorspace
    return img


def make_terrain_material() -> bpy.types.Material:
    mat = bpy.data.materials.new(name="Mat_AlienTerrain")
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
        node.location = (-540, y_pos)
        nt.links.new(tex_coord.outputs["UV"], node.inputs["Vector"])
        return node

    t_alb = add_tex(load_soil_image("alien_soil_albedo.png", "sRGB"), 280)
    t_rgh = add_tex(load_soil_image("alien_soil_rough.png", "Non-Color"), 0)
    t_nrm = add_tex(load_soil_image("alien_soil_normal.png", "Non-Color"), -280)

    # Multiply tiled soil albedo with terrain vertex color (dark damp hollows, ochre ridges, basalt slopes)
    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Col"
    vcol.location = (-540, 500)

    mix_col = nt.nodes.new("ShaderNodeMix")
    mix_col.data_type = "RGBA"
    mix_col.blend_type = "MULTIPLY"
    mix_col.inputs["Factor"].default_value = 1.0
    mix_col.location = (-240, 320)
    nt.links.new(t_alb.outputs["Color"], mix_col.inputs[6])
    nt.links.new(vcol.outputs["Color"], mix_col.inputs[7])
    nt.links.new(mix_col.outputs[2], bsdf.inputs["Base Color"])

    nt.links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    nrm_map = nt.nodes.new("ShaderNodeNormalMap")
    nrm_map.inputs["Strength"].default_value = 1.15
    nrm_map.location = (-220, -280)
    nt.links.new(t_nrm.outputs["Color"], nrm_map.inputs["Color"])
    nt.links.new(nrm_map.outputs["Normal"], bsdf.inputs["Normal"])

    bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def build_terrain_mesh(mat: bpy.types.Material, size: float = 160.0, segs: int = 96) -> bpy.types.Object:
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.new("Col")

    half = size * 0.5
    step = size / segs

    grid: list[list[bmesh.types.BMVert]] = []
    for iy in range(segs + 1):
        # Blender Y maps to -Godot Z
        by = -half + iy * step
        gz = -by
        row: list[bmesh.types.BMVert] = []
        for ix in range(segs + 1):
            bx = -half + ix * step
            gx = bx
            bz = height_at_godot(gx, gz)
            v = bm.verts.new((bx, by, bz))
            row.append(v)
        grid.append(row)

    bm.verts.ensure_lookup_table()

    for iy in range(segs):
        for ix in range(segs):
            v00 = grid[iy][ix]
            v10 = grid[iy][ix + 1]
            v11 = grid[iy + 1][ix + 1]
            v01 = grid[iy + 1][ix]

            # Alternate diagonal split for crisp natural rock triangulation
            if (ix + iy) % 2 == 0:
                faces = [bm.faces.new((v00, v10, v11)), bm.faces.new((v00, v11, v01))]
            else:
                faces = [bm.faces.new((v00, v10, v01)), bm.faces.new((v10, v11, v01))]

            for f in faces:
                f.material_index = 0
                f.smooth = False  # Crisp retro low-poly terrain facets that catch flashlight beams!

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    flipped = 0
    for f in bm.faces:
        if f.normal.z < 0.0:
            f.normal_flip()
            flipped += 1
    bm.normal_update()
    print(f"Terrain normals verified upward (+Z Blender / +Y Godot), flipped {flipped} faces")

    for f in bm.faces:
        slope = 1.0 - max(0.0, min(1.0, f.normal.z))
        for lp in f.loops:
            p = lp.vert.co
            lp[uv_layer].uv = (((p.x + half) / size) * 44.0, ((p.y + half) / size) * 44.0)

            # Height- and slope-driven retro biome tint
            gz = -p.y
            d_ship = math.hypot(p.x, gz - 17.0)
            pad_mix = 1.0 - smoothstep(8.0, 14.0, d_ship)

            hollow_mix = smoothstep(-0.7, 0.35, p.z)
            # Deep damp plum-charcoal in hollows -> warm ochre-rust on higher soil
            cr = lerp(0.48, 0.86, hollow_mix)
            cg = lerp(0.38, 0.64, hollow_mix)
            cb = lerp(0.44, 0.56, hollow_mix)

            # Darker slate-basalt tint on steeper ridges/rims
            rock_mix = smoothstep(0.04, 0.24, slope)
            cr = lerp(cr, 0.42, rock_mix)
            cg = lerp(cg, 0.38, rock_mix)
            cb = lerp(cb, 0.42, rock_mix)

            # Scorched/compacted steel-gravel around landing pad
            cr = lerp(cr, 0.55, pad_mix * 0.65)
            cg = lerp(cg, 0.52, pad_mix * 0.65)
            cb = lerp(cb, 0.54, pad_mix * 0.65)

            lp[col_layer] = (clamp01(cr), clamp01(cg), clamp01(cb), 1.0)

    mesh = bpy.data.meshes.new("TerrainSector01_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("TerrainSector01-col", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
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


def print_grounding_samples() -> None:
    samples = [
        ("DropshipSAR", 0.0, 17.0),
        ("ResearchOutpost", -20.0, -34.0),
        ("DriftStalker", 12.0, -37.0),
        ("Survivor2", -9.6, -24.1),
        ("Rock5", -11.0, -27.0),
    ]
    print("--- Sample Terrain Heights ---")
    for label, x, z in samples:
        print(f"  {label}: ({x}, {height_at_godot(x, z):.4f}, {z})")


def main() -> None:
    os.makedirs(MODELS_DIR, exist_ok=True)
    clear_scene()
    mat = make_terrain_material()
    terrain = build_terrain_mesh(mat)
    glb_path = os.path.join(MODELS_DIR, "env_terrain_sector_01.glb")
    export_glb(terrain, glb_path)
    print(f"Exported: {glb_path}")
    print_grounding_samples()

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved Blender file: {BLEND_PATH}")


if __name__ == "__main__":
    main()
