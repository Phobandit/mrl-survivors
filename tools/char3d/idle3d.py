"""Four idle frames of the 3D Vixen on grey (832x1216), with each frame's openpose keypoints, for Comfy.
blender -b tools/stage_art/blend/vixen_full.blend -P tools/char3d/idle3d.py -- <out_dir>"""
import os
# the posing and pistol helpers are sprite2d.py's, without its renders
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "sprite2d.py"), encoding="utf-8").read().split("cam = sc.camera")[0])

BREATH, SWAY = (0.0, 0.5, 1.0, 0.5), (0.0, 1.0, 0.0, -1.0)


def frame(t):
    for o in [o for o in obj if o.name.startswith("pistol")]:
        bpy.data.objects.remove(o)
    pose(True)
    obj["spine"].location.z -= 0.9 * BREATH[t]
    obj["tail"].rotation_euler.z += math.radians(8 * SWAY[t])
    obj["elbow_l"].rotation_euler.y += math.radians(5 * BREATH[t])
    bpy.context.view_layer.update()
    hand = obj["wrist_l"].matrix_world @ Vector((3.6, -1.0, -3.0))
    pistol(hand + Vector((0.3, 2.2, 0.8)), 17 + 4 * BREATH[t])
    bpy.context.view_layer.update()


cam = sc.camera
cam.data.type = "ORTHO"
d = Vector((0, -math.cos(ELEV), math.sin(ELEV)))
cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
W, H = 832, 1216
frame(0)
q = cam.rotation_euler.to_matrix().inverted()
pts = [q @ (o.matrix_world @ Vector(c)) for o in obj if o.type == "MESH" and not o.hide_render for c in o.bound_box]
x0, x1, y0, y1 = (f(getattr(p, a) for p in pts) for a, f in (("x", min), ("x", max), ("y", min), ("y", max)))
unit = max((y1 - y0) / 1100, (x1 - x0) / 800)                 # model units per pixel
cam.location = q.inverted() @ Vector(((x0 + x1) / 2, y0 + (H / 2 - 55) * unit, 0)) + d * 600
cam.data.ortho_scale = H * unit
sc.render.resolution_x, sc.render.resolution_y = W, H
sc.eevee.taa_render_samples = 24

for t in range(4):
    frame(t)
    sc.render.filepath = os.path.join(OUT, "f%d.png" % t)
    bpy.ops.render.render(write_still=True)

    def at(name, local=(0, 0, 0)):
        v = world_to_camera_view(sc, cam, obj[name].matrix_world @ Vector(local))
        return (v.x * W, (1 - v.y) * H)

    kp = {1: at("neck"), 0: at("neck", (0, -10, 6.4)), 14: at("neck", (-3.3, -6.6, 9.4)), 15: at("neck", (3.3, -6.6, 9.4)),
          16: at("neck", (-6.5, 0, 10)), 17: at("neck", (6.5, 0, 10))}
    for base, side in ((2, "r"), (5, "l")):
        kp.update({base: at("shoulder_" + side), base + 1: at("elbow_" + side), base + 2: at("wrist_" + side)})
    for base, side in ((8, "r"), (11, "l")):
        kp.update({base: at("thigh_" + side), base + 1: at("knee_" + side), base + 2: at("ankle_" + side)})
    json.dump(kp, open(os.path.join(OUT, "f%d.json" % t), "w"))
print("DONE")

# the key frame (1) again as tail-only and tail-less, to find the tail in Comfy's drawing
frame(1)
tail = [o for o in obj if o.type == "MESH" and o.parent == obj["tail"]]
meshes = [o for o in obj if o.type == "MESH" and not o.hide_render]
for name, show in (("tail", True), ("body", False)):
    for o in meshes:
        o.hide_render = (o in tail) != show
    sc.render.filepath = os.path.join(OUT, "m_%s.png" % name)
    bpy.ops.render.render(write_still=True)
