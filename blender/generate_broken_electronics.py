"""Generates damaged / short-circuited variants of the 3 handheld electronics:
    - assets/models/prop_flashlight_broken.glb
    - assets/models/prop_radar_broken.glb
    - assets/models/prop_warmer_broken.glb

Run headless:
    blender --background --python-exit-code 1 --python blender/generate_broken_electronics.py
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


def make_mat(name: str, color: tuple[float, float, float, float], metallic: float = 0.25, roughness: float = 0.85, emission: tuple[float, float, float] | None = None, emission_strength: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.diffuse_color = color
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emission is not None and emission_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_box(bm: bmesh.types.BMesh, uv: bmesh.types.BMLayerItem, size: tuple[float, float, float], center: tuple[float, float, float], mat_idx: int, rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0), bevel_w: float = 0.0) -> None:
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    xform = Matrix.Translation(center) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    for v in verts:
        v.co = xform @ v.co
    vset = set(verts)
    if bevel_w > 0.0:
        edges = [e for e in bm.edges if all(v in vset for v in e.verts)]
        b_res = bmesh.ops.bevel(bm, geom=edges, offset=bevel_w, segments=1, affect="EDGES")
        vset.update(b_res.get("verts", []))
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx
            for lp in f.loops:
                lp[uv].uv = (lp.vert.co.x * 4.0 + 0.5, lp.vert.co.z * 4.0 + 0.5)


def add_cyl(bm: bmesh.types.BMesh, uv: bmesh.types.BMLayerItem, r1: float, r2: float, depth: float, center: tuple[float, float, float], rot_euler: tuple[float, float, float], segments: int, mat_idx: int) -> None:
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=r1,
        radius2=r2,
        depth=depth,
        matrix=Matrix.Translation(center) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4(),
    )
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx
            for lp in f.loops:
                lp[uv].uv = (lp.vert.co.x * 4.5 + 0.5, lp.vert.co.y * 4.5 + 0.5)


def finalize_and_export(bm: bmesh.types.BMesh, obj_name: str, mats: list[bpy.types.Material], out_path: str) -> None:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    mesh = bpy.data.meshes.new(obj_name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(obj_name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
    )
    print(f"Exported: {out_path}")


def build_flashlight_broken() -> None:
    clear_scene()
    mats = [
        make_mat("FlashlightScorchedBody", (0.38, 0.28, 0.09, 1.0), metallic=0.22, roughness=0.84),
        make_mat("FlashlightCharredMetal", (0.10, 0.11, 0.12, 1.0), metallic=0.62, roughness=0.76),
        make_mat("FlashlightCrackedLens", (0.04, 0.05, 0.055, 1.0), metallic=0.35, roughness=0.32),
        make_mat("FlashlightDeadLED", (0.28, 0.05, 0.03, 1.0), metallic=0.0, roughness=0.6),
        make_mat("FrayedCopperWire", (0.86, 0.34, 0.12, 1.0), metallic=0.75, roughness=0.45),
        make_mat("SootPatch", (0.03, 0.025, 0.025, 1.0), metallic=0.05, roughness=0.96),
    ]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    fwd_rot = (-math.pi * 0.5, 0.0, 0.0)

    # Tail cap & handle barrel
    add_cyl(bm, uv, 0.025, 0.027, 0.028, (0.0, -0.104, 0.0), fwd_rot, 10, 1)
    add_box(bm, uv, (0.018, 0.018, 0.008), (0.0, -0.123, -0.004), 1, bevel_w=0.002)
    add_cyl(bm, uv, 0.023, 0.023, 0.116, (0.0, -0.030, 0.0), fwd_rot, 10, 1)
    for gy in (-0.072, -0.052, -0.032, -0.012, 0.008):
        add_cyl(bm, uv, 0.0255, 0.0255, 0.010, (0.0, gy, 0.0), fwd_rot, 10, 1)

    # Charred spine + broken off switch cavity + dead red fault LED
    add_box(bm, uv, (0.030, 0.112, 0.022), (0.0, -0.028, 0.020), 0, bevel_w=0.004)
    add_box(bm, uv, (0.024, 0.034, 0.008), (0.003, -0.008, 0.030), 5)
    add_box(bm, uv, (0.012, 0.008, 0.006), (0.0, -0.042, 0.031), 3)

    # Bent / crooked head housing & neck (bent sideways & slightly downward)
    bent_rot = (-math.pi * 0.5 - 0.12, 0.0, 0.16)
    add_cyl(bm, uv, 0.026, 0.033, 0.028, (0.003, 0.040, -0.002), bent_rot, 8, 0)
    add_cyl(bm, uv, 0.033, 0.041, 0.048, (0.010, 0.078, -0.007), bent_rot, 8, 0)
    # Only one surviving dented bumper rail; opposite side is soot-scarred
    add_box(bm, uv, (0.010, 0.056, 0.020), (-0.031, 0.074, -0.007), 1, rot_euler=(-0.12, 0.0, 0.16), bevel_w=0.003)
    add_box(bm, uv, (0.014, 0.042, 0.024), (0.046, 0.080, -0.006), 5, rot_euler=(-0.12, 0.0, 0.16))

    # Dented bezel + dark shattered lens shards
    add_cyl(bm, uv, 0.043, 0.040, 0.020, (0.015, 0.108, -0.011), bent_rot, 8, 1)
    add_cyl(bm, uv, 0.033, 0.033, 0.005, (0.016, 0.111, -0.012), bent_rot, 10, 2)
    # Shattered glass crack ribs across lens face
    add_box(bm, uv, (0.058, 0.004, 0.006), (0.016, 0.115, -0.010), 5, rot_euler=(0.0, 0.42, 0.16))
    add_box(bm, uv, (0.050, 0.004, 0.006), (0.016, 0.115, -0.014), 5, rot_euler=(0.0, -0.58, 0.16))

    # Frayed exposed copper wires poking out of neck & switch cavity
    add_box(bm, uv, (0.004, 0.028, 0.004), (0.012, 0.038, 0.036), 4, rot_euler=(0.55, 0.25, -0.35))
    add_box(bm, uv, (0.004, 0.024, 0.004), (-0.006, 0.046, 0.034), 4, rot_euler=(0.68, -0.30, 0.42))
    add_box(bm, uv, (0.004, 0.032, 0.004), (0.042, 0.092, -0.004), 4, rot_euler=(0.15, 0.35, -0.65))

    finalize_and_export(bm, "prop_flashlight_broken", mats, os.path.join(MODELS_DIR, "prop_flashlight_broken.glb"))


def build_radar_broken() -> None:
    clear_scene()
    mats = [
        make_mat("RadarScorchedBody", (0.14, 0.16, 0.14, 1.0), metallic=0.22, roughness=0.84),
        make_mat("RadarCharredTrim", (0.08, 0.09, 0.095, 1.0), metallic=0.48, roughness=0.72),
        make_mat("RadarShatteredScreen", (0.03, 0.038, 0.035, 1.0), metallic=0.25, roughness=0.35),
        make_mat("RadarFaultLED", (0.45, 0.06, 0.03, 1.0), metallic=0.0, roughness=0.6),
        make_mat("FrayedWire", (0.86, 0.34, 0.12, 1.0), metallic=0.75, roughness=0.45),
        make_mat("SootCrack", (0.02, 0.02, 0.022, 1.0), metallic=0.05, roughness=0.95),
    ]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Main casing & single surviving rubber bumper (right bumper ripped/scorched)
    add_box(bm, uv, (0.156, 0.044, 0.132), (0.0, 0.0, 0.040), 0, bevel_w=0.006)
    add_box(bm, uv, (0.014, 0.052, 0.118), (-0.080, 0.0, 0.040), 1, bevel_w=0.003)
    add_box(bm, uv, (0.016, 0.046, 0.096), (0.078, 0.0, 0.036), 5)

    # Crooked / cracked screen bezel
    add_box(bm, uv, (0.134, 0.014, 0.012), (0.0, -0.025, 0.098), 1, rot_euler=(0.0, 0.04, 0.0))
    add_box(bm, uv, (0.134, 0.014, 0.012), (0.0, -0.025, -0.014), 1)
    for bx in (-0.062, 0.062):
        add_box(bm, uv, (0.012, 0.014, 0.108), (bx, -0.025, 0.042), 1)

    # Dark shattered CRT face + diagonal crack ribs across screen (-Y face = Godot +Z)
    add_box(bm, uv, (0.112, 0.006, 0.102), (0.0, -0.022, 0.042), 2)
    add_box(bm, uv, (0.116, 0.008, 0.007), (-0.004, -0.024, 0.048), 5, rot_euler=(0.0, 0.62, 0.0))
    add_box(bm, uv, (0.094, 0.008, 0.006), (0.012, -0.024, 0.030), 5, rot_euler=(0.0, -0.45, 0.0))
    add_box(bm, uv, (0.065, 0.008, 0.005), (-0.016, -0.024, 0.066), 5, rot_euler=(0.0, -0.25, 0.0))

    # Handle grip + scorch & broken red LED
    add_box(bm, uv, (0.054, 0.036, 0.086), (0.0, 0.002, -0.066), 1, bevel_w=0.006)
    add_box(bm, uv, (0.064, 0.042, 0.018), (0.0, 0.002, -0.104), 0, bevel_w=0.004)
    add_box(bm, uv, (0.018, 0.012, 0.012), (-0.024, -0.024, -0.020), 3)
    add_box(bm, uv, (0.022, 0.010, 0.014), (0.024, -0.022, -0.020), 5)

    # Snapped / bent antenna + protruding frayed wire
    add_cyl(bm, uv, 0.014, 0.012, 0.022, (0.052, 0.004, 0.116), (0.0, 0.0, 0.0), 8, 1)
    add_cyl(bm, uv, 0.006, 0.004, 0.044, (0.066, -0.004, 0.136), (0.35, 0.65, 0.0), 6, 1)
    add_box(bm, uv, (0.004, 0.004, 0.034), (0.056, 0.002, 0.140), 4, rot_euler=(-0.3, -0.45, 0.2))
    add_box(bm, uv, (0.004, 0.028, 0.004), (0.082, -0.006, 0.062), 4, rot_euler=(0.35, 0.15, -0.55))
    add_cyl(bm, uv, 0.009, 0.009, 0.012, (-0.048, -0.004, 0.110), (0.0, 0.0, 0.0), 8, 3)

    finalize_and_export(bm, "prop_radar_broken", mats, os.path.join(MODELS_DIR, "prop_radar_broken.glb"))


def build_warmer_broken() -> None:
    clear_scene()
    mats = [
        make_mat("WarmerScorchedChassis", (0.11, 0.13, 0.15, 1.0), metallic=0.30, roughness=0.86),
        make_mat("WarmerBurntOrange", (0.28, 0.12, 0.03, 1.0), metallic=0.18, roughness=0.82),
        make_mat("WarmerDeadCharredCoil", (0.035, 0.025, 0.02, 1.0), metallic=0.25, roughness=0.92),
        make_mat("WarmerBentGrille", (0.07, 0.075, 0.085, 1.0), metallic=0.72, roughness=0.58),
        make_mat("WarmerFrayedWire", (0.86, 0.34, 0.12, 1.0), metallic=0.75, roughness=0.45),
        make_mat("WarmerSoot", (0.022, 0.02, 0.02, 1.0), metallic=0.05, roughness=0.96),
    ]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Body + scorched bumper rails
    add_box(bm, uv, (0.145, 0.082, 0.165), (0.0, 0.0, -0.01), 0, bevel_w=0.008)
    add_box(bm, uv, (0.158, 0.092, 0.024), (0.0, 0.0, 0.068), 1, rot_euler=(0.04, -0.03, 0.0), bevel_w=0.005)
    add_box(bm, uv, (0.158, 0.092, 0.024), (0.0, 0.0, -0.088), 1, bevel_w=0.005)

    # Bent top carrying handle (one post snapped/tilted)
    add_box(bm, uv, (0.018, 0.022, 0.036), (-0.052, 0.0, 0.096), 3)
    add_box(bm, uv, (0.018, 0.022, 0.022), (0.052, 0.0, 0.086), 3, rot_euler=(0.2, 0.25, 0.0))
    add_box(bm, uv, (0.124, 0.024, 0.016), (-0.004, 0.004, 0.106), 1, rot_euler=(0.05, -0.14, 0.04), bevel_w=0.003)

    # Dead charred front & rear coils + soot scars + crooked/broken grille bars
    add_box(bm, uv, (0.110, 0.014, 0.105), (0.0, -0.040, -0.005), 2)
    add_box(bm, uv, (0.100, 0.016, 0.035), (0.005, -0.042, 0.012), 5, rot_euler=(0.0, 0.22, 0.0))
    for i, gz in enumerate((-0.044, -0.022, 0.0, 0.044)):
        tilt = 0.18 if i == 1 else (-0.12 if i == 2 else 0.0)
        add_box(bm, uv, (0.122, 0.010, 0.008), (0.0, -0.048, gz - 0.005), 3, rot_euler=(0.0, tilt, 0.0))
    for gx in (-0.042, 0.042):
        add_box(bm, uv, (0.008, 0.010, 0.108), (gx, -0.048, -0.005), 3)

    add_box(bm, uv, (0.096, 0.012, 0.086), (0.0, 0.040, 0.002), 2)
    for gz in (-0.028, 0.028):
        add_box(bm, uv, (0.106, 0.010, 0.008), (0.0, 0.047, gz + 0.002), 3, rot_euler=(0.0, 0.10, 0.0))

    # Frayed exposed wires poking out from shorted coil vent
    add_box(bm, uv, (0.004, 0.030, 0.004), (0.018, -0.056, 0.004), 4, rot_euler=(-0.35, 0.25, 0.45))
    add_box(bm, uv, (0.004, 0.026, 0.004), (-0.020, 0.052, 0.010), 4, rot_euler=(0.45, -0.30, -0.25))

    finalize_and_export(bm, "prop_warmer_broken", mats, os.path.join(MODELS_DIR, "prop_warmer_broken.glb"))


def build_battery_broken() -> None:
    clear_scene()
    mats = [
        make_mat("BatteryScorchedCasing", (0.08, 0.085, 0.09, 1.0), metallic=0.20, roughness=0.88),
        make_mat("BatteryCharredAmber", (0.34, 0.22, 0.06, 1.0), metallic=0.14, roughness=0.86),
        make_mat("BatteryMeltedBrass", (0.44, 0.28, 0.12, 1.0), metallic=0.72, roughness=0.58),
        make_mat("BatteryDeadLED", (0.28, 0.04, 0.03, 1.0), metallic=0.0, roughness=0.65),
        make_mat("BatteryFrayedWire", (0.86, 0.34, 0.12, 1.0), metallic=0.75, roughness=0.45),
        make_mat("BatterySoot", (0.022, 0.02, 0.02, 1.0), metallic=0.05, roughness=0.96),
    ]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Twin bulging/dented cylindrical cells + ruptured polymer housing
    for i, cx in enumerate((-0.032, 0.032)):
        tilt = (0.06, -0.05, 0.04) if i == 0 else (-0.04, 0.08, -0.06)
        add_cyl(bm, uv, 0.041, 0.037, 0.150, (cx, 0.0, -0.006), tilt, 10, 0)
    add_box(bm, uv, (0.126, 0.072, 0.148), (0.0, 0.0, -0.006), 0, bevel_w=0.006)
    add_box(bm, uv, (0.096, 0.024, 0.046), (0.014, -0.036, 0.008), 5, rot_euler=(0.0, 0.28, 0.0))

    # Crooked top & bottom scorched hazard caps + ruptured center strap
    add_box(bm, uv, (0.136, 0.088, 0.026), (0.003, -0.002, 0.068), 1, rot_euler=(0.05, 0.09, -0.04), bevel_w=0.004)
    add_box(bm, uv, (0.136, 0.088, 0.024), (0.0, 0.0, -0.080), 1, bevel_w=0.005)
    add_box(bm, uv, (0.134, 0.086, 0.022), (0.0, 0.0, -0.012), 1, rot_euler=(0.0, -0.06, 0.0), bevel_w=0.003)

    # One bent shorted terminal + one blown stub terminal + dead fault LEDs
    add_cyl(bm, uv, 0.014, 0.012, 0.024, (-0.036, 0.004, 0.090), (0.28, -0.32, 0.15), 8, 2)
    add_cyl(bm, uv, 0.015, 0.010, 0.010, (0.032, 0.0, 0.084), (0.0, 0.0, 0.0), 8, 5)
    for lx in (-0.030, -0.010, 0.010, 0.030):
        add_box(bm, uv, (0.014, 0.010, 0.020), (lx, -0.042, 0.028), 3 if lx < 0.0 else 5)

    # Exposed shorted wires out of the blown terminal & cracked seam
    add_box(bm, uv, (0.004, 0.004, 0.032), (0.034, -0.008, 0.098), 4, rot_euler=(-0.45, 0.35, 0.2))
    add_box(bm, uv, (0.004, 0.028, 0.004), (0.024, -0.046, 0.018), 4, rot_euler=(0.35, -0.20, 0.48))

    finalize_and_export(bm, "prop_battery_broken", mats, os.path.join(MODELS_DIR, "prop_battery_broken.glb"))


def build_rover_aki_broken() -> None:
    clear_scene()
    mats = [
        make_mat("AkiScorchedCasing", (0.08, 0.09, 0.11, 1.0), metallic=0.22, roughness=0.88),
        make_mat("AkiCharredLid", (0.045, 0.05, 0.055, 1.0), metallic=0.16, roughness=0.85),
        make_mat("AkiBurntPos", (0.38, 0.09, 0.07, 1.0), metallic=0.22, roughness=0.65),
        make_mat("AkiBurntNeg", (0.09, 0.18, 0.34, 1.0), metallic=0.22, roughness=0.65),
        make_mat("AkiMeltedBrass", (0.42, 0.30, 0.12, 1.0), metallic=0.72, roughness=0.58),
        make_mat("AkiDeadLED", (0.28, 0.04, 0.03, 1.0), metallic=0.0, roughness=0.65),
        make_mat("AkiFrayedWire", (0.88, 0.36, 0.12, 1.0), metallic=0.75, roughness=0.45),
        make_mat("AkiSoot", (0.02, 0.02, 0.022, 1.0), metallic=0.05, roughness=0.96),
    ]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Charred battery body + burst soot blast patch + dented ribs
    add_box(bm, uv, (0.28, 0.19, 0.175), (0.0, 0.0, -0.012), 0, bevel_w=0.006)
    for rx in (-0.09, -0.03, 0.03, 0.09):
        add_box(bm, uv, (0.016, 0.204, 0.145), (rx, 0.0, -0.015), 7 if rx == 0.03 else 0, bevel_w=0.002)
    add_box(bm, uv, (0.14, 0.020, 0.085), (0.035, -0.096, 0.012), 7, rot_euler=(0.0, 0.24, 0.0))

    # Warped top manifold cover + bottom flange
    add_box(bm, uv, (0.295, 0.205, 0.034), (0.0, 0.0, 0.088), 1, rot_euler=(0.04, -0.04, 0.02), bevel_w=0.005)
    add_box(bm, uv, (0.300, 0.210, 0.022), (0.0, 0.0, -0.105), 1, bevel_w=0.004)

    # Snapped / crooked carry handle
    add_box(bm, uv, (0.020, 0.024, 0.042), (-0.085, 0.0, 0.122), 1, bevel_w=0.003)
    add_box(bm, uv, (0.020, 0.024, 0.026), (0.085, 0.0, 0.112), 1, rot_euler=(0.25, 0.30, 0.0))
    add_box(bm, uv, (0.185, 0.026, 0.018), (-0.010, 0.005, 0.138), 1, rot_euler=(0.08, -0.16, 0.04), bevel_w=0.003)

    # Corroded / bent lead terminals & melted brass posts
    add_box(bm, uv, (0.046, 0.046, 0.016), (-0.102, -0.052, 0.110), 2, bevel_w=0.002)
    add_cyl(bm, uv, 0.015, 0.010, 0.028, (-0.105, -0.056, 0.124), (0.32, 0.25, 0.0), 8, 4)
    add_box(bm, uv, (0.046, 0.046, 0.014), (0.102, -0.052, 0.108), 3, bevel_w=0.002)
    add_cyl(bm, uv, 0.016, 0.009, 0.014, (0.102, -0.052, 0.116), (0.0, 0.0, 0.0), 8, 7)

    # Blew out half the cell caps + dead LED bar + frayed jumper wires
    for cx in (-0.095, -0.057, 0.019, 0.095):
        add_cyl(bm, uv, 0.013, 0.012, 0.011, (cx, 0.045, 0.108), (0.18 if cx > 0.0 else 0.0, 0.0, 0.0), 8, 1)
    add_box(bm, uv, (0.075, 0.012, 0.020), (0.0, -0.102, 0.035), 5)
    add_box(bm, uv, (0.005, 0.005, 0.042), (-0.095, -0.054, 0.132), 6, rot_euler=(0.45, -0.35, 0.2))
    add_box(bm, uv, (0.005, 0.005, 0.038), (0.096, -0.046, 0.128), 6, rot_euler=(-0.38, 0.42, -0.25))

    finalize_and_export(bm, "prop_rover_aki_broken", mats, os.path.join(MODELS_DIR, "prop_rover_aki_broken.glb"))


def main() -> None:
    os.makedirs(MODELS_DIR, exist_ok=True)
    build_flashlight_broken()
    build_radar_broken()
    build_warmer_broken()
    build_battery_broken()
    build_rover_aki_broken()


if __name__ == "__main__":
    main()
