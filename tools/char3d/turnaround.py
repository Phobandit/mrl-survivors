"""Renders a model from four sides, at full size and at the game's sprite height.
blender -b --factory-startup -P tools/char3d/turnaround.py -- <model.glb> <out_dir>"""
import bpy, sys, os, math
from mathutils import Vector

src, out = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
sc = bpy.context.scene
meshes = [o for o in sc.objects if o.type == "MESH"]
pts = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)])
mid = (lo + hi) / 2
tall = hi.z - lo.z
print("SIZE", [round(v, 3) for v in hi - lo], "FACES", sum(len(o.data.polygons) for o in meshes), "VERTS", sum(len(o.data.vertices) for o in meshes))
# show the painted colours as they are, without scene lighting
for o in meshes:
    for m in o.data.materials:
        nt = m.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            continue
        base = bsdf.inputs["Base Color"]
        em = nt.nodes.new("ShaderNodeEmission")
        if base.is_linked:
            nt.links.new(base.links[0].from_socket, em.inputs["Color"])
        else:
            em.inputs["Color"].default_value = base.default_value
        outn = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        nt.links.new(em.outputs[0], outn.inputs["Surface"])
cam_data = bpy.data.cameras.new("cam"); cam_data.type = "ORTHO"; cam_data.ortho_scale = max(hi - lo) * 1.15
cam = bpy.data.objects.new("cam", cam_data); sc.collection.objects.link(cam); sc.camera = cam
sc.render.engine = "BLENDER_EEVEE_NEXT"
sc.render.film_transparent = True
sc.render.image_settings.color_mode = "RGBA"
sc.view_settings.view_transform = "Standard"
for name, yaw in (("front", 0), ("quarter", 45), ("side", 90), ("back", 180)):
    for suffix, elev, res in (("", 0, 900), ("_game", 20, int(96 * 1.15 * 4))):
        a, e = math.radians(yaw), math.radians(elev)
        d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
        cam.location = mid + d * 10
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        sc.render.resolution_x = sc.render.resolution_y = res
        sc.render.filepath = os.path.join(out, name + suffix + ".png")
        bpy.ops.render.render(write_still=True)
print("DONE")
