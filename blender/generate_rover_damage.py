"""Original rover damage variants derived from the existing SAR chassis.
Run Blender with blender/rover.blend open:
  blender --background blender/rover.blend --python blender/generate_rover_damage.py
Only writes the new damage assets and a separate editable .blend.
"""
import os
import sys
import bpy

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "blender"))
import generate_rover as base

def material(name, color, metallic=0.2, rough=0.85):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    return mat

def main():
    original = bpy.data.objects.get("prop_rover")
    if original is None:
        raise RuntimeError("Open the original rover.blend before running")
    healthy = list(original.data.materials)[:4]
    char_hull = material("RoverCharredHull", (0.055,0.045,0.037), .65, .88)
    char_cage = material("RoverBurntOrange", (0.14,0.055,0.021), .42, .9)
    char_rubber = material("RoverScorchedRubber", (0.022,0.019,0.017), .08, .97)
    dead_lens = material("RoverBrokenLens", (0.036,0.041,0.042), .35, .7)
    engine = material("RoverExposedEngine", (0.12,0.14,0.15), .76, .66)
    chip = material("RoverScrapedMetal", (0.47,0.43,0.37), .72, .58)
    soot = material("RoverSoot", (0.033,0.028,0.025), .15, .98)
    extras = [engine, chip, soot, dead_lens]
    damaged = healthy + extras
    wreck = [char_hull, char_cage, char_rubber, dead_lens, char_hull, char_cage, soot, dead_lens]
    models = os.path.join(ROOT, "assets", "models")
    variants = [
        ("prop_rover_damage_light", 1, damaged),
        ("prop_rover_damage_heavy", 2, damaged),
        ("prop_rover_wreck", 3, wreck),
    ]
    built = []
    for i, (name, stage, mats) in enumerate(variants):
        obj = base.build_rover_chassis(mats, stage, name)
        obj.location = (i*3.2, 0, 0)
        base._export_single(obj, os.path.join(models,name+".glb"))
        built.append(obj)
    wheel = base.build_rover_wheel(wreck[:4])
    wheel.name = "prop_rover_wheel_wreck"
    wheel.data.name = wheel.name + "_Mesh"
    for v in wheel.data.vertices:
        # Deflated sidewall and buckled wheel circumference.
        v.co.z = max(-0.22, v.co.z * .81)
        v.co.y *= .88
        v.co.x += .045 * (v.co.z / .35)
    wheel.location = (9.0,0,.35)
    base._export_single(wheel, os.path.join(models,wheel.name+".glb"))
    built.append(wheel)
    for obj in list(bpy.context.scene.objects):
        if obj not in built:
            bpy.data.objects.remove(obj, do_unlink=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT,"blender","rover_damage.blend"))

if __name__ == "__main__":
    main()
