"""Exports the bedroom for Godot: a .glb (meshes, textures, cameras) and lights.json (every light, since glTF has no
area lights). blender -b --factory-startup -P tools/stage_art/bedroom_export.py -- <room.blend> <out_dir>"""
import bpy, sys, json, os
from mathutils import Vector

src, out = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.open_mainfile(filepath=src)
os.makedirs(out, exist_ok=True)


def up(v):
    return [round(v[0], 4), round(v[2], 4), round(-v[1], 4)]   # Blender z-up to Godot y-up


lights = []
for o in bpy.context.scene.objects:
    if o.type == "LIGHT":
        l = o.data
        lights.append({"type": l.type, "pos": up(o.location), "dir": up(o.rotation_euler.to_matrix() @ Vector((0, 0, -1))),
                       "color": [round(c ** (1 / 2.2), 4) for c in l.color], "energy": round(l.energy, 3),
                       "size": round(l.size if l.type == "AREA" else l.shadow_soft_size, 3)})
json.dump(lights, open(os.path.join(out, "lights.json"), "w"), indent=1)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "bedroom.glb"), export_format="GLB", export_cameras=True,
                          export_lights=False, export_apply=True, export_yup=True)
print("EXPORT", len(lights), "lights", sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH"), "faces")
