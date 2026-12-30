"""Generate one editable, textured alien pitcher plant and its Godot GLB.

Run: blender --background --python blender/generate_flora_corong_pendar.py
Reuses the project's own existing pixelated flora texture set. No other
asset, scene, or gameplay script is generated or modified.
"""
from pathlib import Path
import math
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Quaternion

# Keep the existing geometry/material utilities and texture palette consistent.
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_flora import (
    add_uv_tapered_tube, attach_convex_collider, clear_scene,
    export_glb, finalize_bmesh_object, make_textured_material,
)

ROOT = Path(__file__).resolve().parent.parent
NAME = "flora_corong_pendar_01"
TAU = math.tau


def load_texture_set(prefix, emission=False):
    result = {}
    for key in ("albedo", "normal", "rough", "emissive"):
        if key == "emissive" and not emission:
            continue
        file = ROOT / "assets" / "textures" / f"alien_{prefix}_{key}.png"
        image = bpy.data.images.load(str(file), check_existing=True)
        image.colorspace_settings.name = "Non-Color" if key in ("normal", "rough") else "sRGB"
        image.pack()
        result[key] = image
    return result


def make_materials():
    bark = make_textured_material("Mat_Corong_Bark", load_texture_set("bark"))
    skin = make_textured_material("Mat_Corong_Membrane", load_texture_set("fan"))
    lining = make_textured_material("Mat_Corong_Throat", load_texture_set("bark"))
    lip = make_textured_material("Mat_Corong_Glow", load_texture_set("biobulb", True), emission_strength=0.85)
    # The diffuse colors also make Solid / Material viewport previews legible.
    for mat, color in zip((bark, skin, lining, lip), ((0.12, 0.047, 0.055, 1), (0.29, 0.06, 0.09, 1), (0.07, 0.025, 0.04, 1), (0.07, 0.65, 0.56, 1))):
        mat.diffuse_color = color
    return [bark, skin, lining, lip]


def connect_rings(bm, uv, rings, band_mats):
    n = len(rings[0])
    for i, mat_idx in enumerate(band_mats):
        for j in range(n):
            k = (j + 1) % n
            f = bm.faces.new((rings[i][j], rings[i][k], rings[i + 1][k], rings[i + 1][j]))
            f.material_index = mat_idx
            v0, v1 = i / len(band_mats), (i + 1) / len(band_mats)
            for lp, coord in zip(f.loops, ((j / n, v0), ((j + 1) / n, v0), ((j + 1) / n, v1), (j / n, v1))):
                lp[uv].uv = coord
    for ring in (list(reversed(rings[0])), rings[-1]):
        f = bm.faces.new(ring)
        f.material_index = 2
        for i, lp in enumerate(f.loops):
            a = i * TAU / n
            lp[uv].uv = (0.5 + 0.49 * math.cos(a), 0.5 + 0.49 * math.sin(a))


def trumpet(bm, uv, angle, height, spread, width, phase):
    """A closed-wall hollow pitcher, with a scalloped flared lip and deep throat."""
    outward = Vector((math.cos(angle), math.sin(angle), 0))
    side = Vector((-math.sin(angle), math.cos(angle), 0))
    axis = (Vector((0, 0, 1)) + outward * 0.24).normalized()
    plane_x = side.cross(axis).normalized()
    # Outer skin -> narrow luminescent lip -> inner wall -> sealed interior.
    # The inner rings descend into the mouth, rather than pretending it is hollow
    # with a flat disk. This gives a true, readable silhouette from above.
    profile = [
        (0.00, 0.17, 0.0, 0.0),
        (0.18, 0.42, 0.12, 0.0),
        (0.42, 0.85, 0.34, 0.0),
        (0.65, 0.70, 0.62, 0.0),
        (0.82, 0.57, 0.82, 0.16),
        (0.94, 0.78, 0.94, 0.65),
        (1.00, 1.00, 1.00, 1.0),
        (1.005, 0.89, 1.00, 1.0),
        (0.935, 0.77, 0.96, 0.65),
        (0.76, 0.48, 0.77, 0.08),
        (0.50, 0.21, 0.49, 0.0),
        (0.43, 0.12, 0.40, 0.0),
    ]
    rings = []
    n = 14
    for h, radius, bend, lobe in profile:
        center = outward * (0.085 + spread * bend) + Vector((0, 0, 0.035 + height * h))
        row = []
        for j in range(n):
            a = TAU * j / n
            scallop = math.sin(a * 5 + phase)
            rib = 1 + 0.095 * math.cos(7 * a + phase) + 0.035 * math.sin(3 * a - phase)
            # Wider and taller on alternating ridges, like a living membrane.
            r = width * radius * rib * (1 + lobe * 0.09 * scallop)
            off = plane_x * (math.cos(a) * r) + side * (math.sin(a) * r)
            off += axis * (0.075 * lobe * scallop + 0.035 * lobe * math.sin(a + phase))
            row.append(bm.verts.new(center + off))
        rings.append(row)
    connect_rings(bm, uv, rings, [0, 1, 1, 1, 1, 1, 3, 3, 2, 2, 2])


def basal_blade(bm, uv, angle, length, phase):
    """Folded, recurving leathery leaves around the bases of the pitchers."""
    d = Vector((math.cos(angle), math.sin(angle), 0))
    side = Vector((-d.y, d.x, 0))
    rows = []
    for i, (s, z, w) in enumerate(((0.04, 0.07, 0.045), (0.30, 0.14, 0.12), (0.58, 0.22, 0.105), (0.82, 0.18, 0.055), (1.0, 0.12, 0.008))):
        c = d * (length * s) + side * (0.08 * math.sin(s * math.pi + phase) * s) + Vector((0, 0, z))
        # Diamond cross section gives thickness (no vanishing one-sided planes).
        rows.append([bm.verts.new(c - side*w), bm.verts.new(c + Vector((0, 0, 0.045*(1-s)))), bm.verts.new(c + side*w), bm.verts.new(c - Vector((0, 0, 0.025*(1-s)+0.006)))])
    connect_rings(bm, uv, rows, [1, 1, 1, 1])


def main():
    clear_scene()
    mats = make_materials()
    rng = random.Random(37429)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    # An irregular cluster rather than a repeated radially perfect prop.
    for angle, height, spread, width, phase in ((0.55, 1.85, 0.30, 0.39, 0.2), (2.54, 1.26, 0.51, 0.30, 1.7), (4.63, 0.94, 0.49, 0.25, 3.8)):
        trumpet(bm, uv, angle, height, spread, width, phase)
    # Low roots transition naturally into the soil.
    for i in range(5):
        a = TAU * i / 5 + rng.uniform(-0.22, 0.22)
        d = Vector((math.cos(a), math.sin(a), 0))
        points = [d * 0.09 + Vector((0, 0, 0.13)), d * 0.25 + Vector((0, 0, 0.08)), d * rng.uniform(0.47, 0.56) + Vector((0, 0, 0.015)), d * rng.uniform(0.60, 0.72) + Vector((0, 0, 0.005))]
        add_uv_tapered_tube(bm, uv, points, [0.078, 0.065, 0.036, 0.009], 5, 0, rng, organic_wobble=0.12)
    for i in range(4):
        basal_blade(bm, uv, TAU*i/4 + 0.37 + rng.uniform(-0.18, 0.18), rng.uniform(0.58, 0.81), rng.uniform(0, TAU))

    obj = finalize_bmesh_object(NAME, bm, mats)
    obj["asset_type"] = "alien_flora"
    obj["description"] = "Hollow scalloped maroon pitchers with a muted cyan bioluminescent lip."
    obj["world_scale"] = "meters"
    col = attach_convex_collider(obj, radius=0.38, height=1.12)
    col.display_type = "WIRE"
    col.hide_render = True
    # Export the visible geometry and the automatic Godot collision child.
    # Blender's glTF exporter includes selected hidden-render meshes.
    export_path = ROOT / "assets" / "models" / f"{NAME}.glb"
    export_glb(obj, str(export_path))
    col.select_set(False)
    col.hide_set(True)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    # Present the editable source model at a useful framing on opening Blender.
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                space = area.spaces.active
                space.shading.color_type = "MATERIAL"
                space.region_3d.view_location = (0, 0, 0.86)
                space.region_3d.view_rotation = Quaternion((0.851, 0.378, 0.148, 0.335)).normalized()
                space.region_3d.view_distance = 3.6
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1.0
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "blender" / f"{NAME}.blend"))
    print("ASSET_READY", obj.name, "verts", len(obj.data.vertices), "faces", len(obj.data.polygons), "dims", tuple(round(v,3) for v in obj.dimensions))


if __name__ == "__main__":
    main()
