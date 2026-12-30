"""Retro-gritty Ticking Spore-Bomb Alien Flora generator.

Run headless:
    blender --background --python blender/generate_flora_bomb.py

Generates:
    - Editable Blender file: blender/flora_bomb_pod.blend
    - Game-ready GLB: assets/models/flora_bomb_pod_01.glb
"""

import math
import os
import bpy
import bmesh
from mathutils import Euler, Matrix


PROJECT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODELS_DIR = os.path.join(PROJECT_DIR, "assets", "models")


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba: tuple[float, float, float, float], rough: float, emission_rgba: tuple[float, float, float, float] | None = None, emission_str: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = 0.05
        if emission_rgba is not None and emission_str > 0.0:
            bsdf.inputs["Emission Color"].default_value = emission_rgba
            bsdf.inputs["Emission Strength"].default_value = emission_str
    return mat


def assign_mat(bm: bmesh.types.BMesh, verts: list[bmesh.types.BMVert], mat_idx: int) -> None:
    vset = set(verts)
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx


def add_icosphere(bm: bmesh.types.BMesh, radius: float, scale: tuple[float, float, float], center: tuple[float, float, float], mat_idx: int, subdiv: int = 2) -> None:
    res = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    xf = Matrix.Translation(center) @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    for v in res["verts"]:
        v.co = xf @ v.co
    assign_mat(bm, res["verts"], mat_idx)


def add_cone(bm: bmesh.types.BMesh, r1: float, r2: float, depth: float, center: tuple[float, float, float], rot_euler: tuple[float, float, float], mat_idx: int, segs: int = 8) -> None:
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=r1,
        radius2=r2,
        depth=depth,
        matrix=Matrix.Translation(center) @ Euler(rot_euler).to_matrix().to_4x4(),
    )
    assign_mat(bm, res["verts"], mat_idx)


def main() -> None:
    clear_scene()
    mats = [
        make_mat("BombFloraCharcoal", (0.14, 0.08, 0.09, 1.0), 0.86),
        make_mat("BombFloraCarapace", (0.36, 0.09, 0.08, 1.0), 0.72),
        make_mat("BombFloraVolatileCore", (1.0, 0.42, 0.08, 1.0), 0.32, (1.0, 0.38, 0.06, 1.0), 2.4),
    ]

    bm = bmesh.new()

    # Deep root base extending down to -0.14 so it plants firmly on slopes
    add_cone(bm, 0.42, 0.26, 0.36, (0.0, 0.0, 0.04), (0.0, 0.0, 0.0), 0, segs=10)
    # 5 jagged protective outer spines / petals cradling the spore sac
    for i in range(5):
        ang = (i / 5.0) * math.tau
        px = math.cos(ang) * 0.26
        py = math.sin(ang) * 0.26
        tilt = (math.sin(ang) * -0.45, math.cos(ang) * 0.45, ang)
        add_cone(bm, 0.14, 0.025, 0.78, (px, py, 0.44), tilt, 1, segs=6)

    # Thick middle stalk + volatile pulsing spore sac
    add_cone(bm, 0.20, 0.15, 0.42, (0.0, 0.0, 0.36), (0.0, 0.0, 0.0), 0, segs=8)
    add_icosphere(bm, 0.31, (1.0, 1.0, 1.18), (0.0, 0.0, 0.74), 2, subdiv=2)
    # Secondary volatile blisters around the sac
    for i in range(4):
        ang = (i / 4.0) * math.tau + 0.4
        add_icosphere(bm, 0.11, (1.0, 1.0, 1.1), (math.cos(ang) * 0.25, math.sin(ang) * 0.25, 0.68), 2, subdiv=1)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    mesh = bpy.data.meshes.new("flora_bomb_pod_01_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("flora_bomb_pod_01", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(PROJECT_DIR, "blender", "flora_bomb_pod.blend"))
    os.makedirs(MODELS_DIR, exist_ok=True)
    out_glb = os.path.join(MODELS_DIR, "flora_bomb_pod_01.glb")
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB")
    print(f"Exported {out_glb}")


if __name__ == "__main__":
    main()
