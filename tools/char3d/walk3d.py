"""The 3D Vixen's walk cycle (8 frames) rendered in 8 facings, for review before the 2D pass.
blender -b tools/stage_art/blend/vixen_full.blend -P tools/char3d/walk3d.py -- <out_dir>"""
import os
# compact build and pistol come from sprite2d.py, without its renders
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "sprite2d.py"), encoding="utf-8").read().split("cam = sc.camera")[0])
from math import radians as R, sin, cos, pi

FRAMES = 8
FACINGS = (("s", 0), ("se", 45), ("e", 90), ("ne", 135), ("n", 180), ("nw", 225), ("w", 270), ("sw", 315))
ELEV = R(14)                                                   # a little from above, as the game looks
STRIDE, LIFT, ARM = 26, 58, 24                                 # degrees


def feet():
    bpy.context.view_layer.update()
    return [obj["ankle_" + s].matrix_world.translation.z for s in "rl"]


# The model's upper thighs belong to the hip mesh, so rotating a thigh alone leaves them behind. Bend the hips, briefs,
# thighs, straps and buckles together instead: nothing moves at the waist, everything below the crotch follows the leg.
SKIN = []
bpy.context.view_layer.update()
for o in obj:
    if o.type == "MESH" and o.parent and (o.parent.name == "hips" or o.parent.name.startswith("thigh")):
        SKIN.append((o, o.parent.name, [v.co.copy() for v in o.data.vertices]))


def ease(a, b, x):
    k = min(1.0, max(0.0, (x - a) / (b - a)))
    return k * k * (3 - 2 * k)


def skin():
    hips = rest["hips"][0]
    joint = {s: hips + rest["thigh_" + s][0] for s in "rl"}
    turn = {s: obj["thigh_" + s].rotation_euler.to_matrix() for s in "rl"}

    def bent(p, s):                                            # p: standing position, on leg s
        w = 1 - ease(45, 61, p.z)
        w *= max(ease(0.0, 3.0, abs(p.x)), 1 - ease(43, 50, p.z))    # the middle of the seat stays put
        return p.lerp(turn[s] @ (p - joint[s]) + joint[s], w)

    for o, parent, co in SKIN:
        if parent == "hips":
            for v, c in zip(o.data.vertices, co):
                v.co = bent(c, "l" if c.x > 0 else "r")
        else:
            s = parent[-1]
            tall = obj["thigh_" + s].scale.z                    # the compact build shortens the thigh
            knee = rest["knee_" + s][0]
            bend = obj["knee_" + s].rotation_euler.to_matrix()
            back = turn[s].inverted()
            strap = o.name.startswith("strap")
            for v, c in zip(o.data.vertices, co):
                p = c.copy()
                if strap:                                       # its end is hooked to the warmer on the shin
                    k = 1 - ease(29, 39, c.z)
                    if k:
                        p = p.lerp(bend @ (c - joint[s] - knee) + joint[s] + knee, k)
                d = p - joint[s]
                d.z *= tall
                d = back @ (bent(d + joint[s], s) - joint[s])  # undo the object's own turn and scale
                d.z /= tall
                v.co = d + joint[s]
        o.data.update()


def walk(t):
    """Pose frame t. Forward is -Y; a negative turn about X swings a limb forward."""
    pose(True)
    obj["root"].rotation_euler.z = 0
    for n in ("shoulder_r", "elbow_r", "shoulder_l", "elbow_l", "wrist_l", "tail"):
        obj[n].rotation_euler = rest[n][2]
    obj["tail"].scale = rest["tail"][1]
    ground = min(feet())                                       # where her soles sit standing straight
    p = 2 * pi * t / FRAMES
    for s, k in (("l", 1), ("r", -1)):
        thigh = -STRIDE * k * sin(p)
        knee = 6 + LIFT * max(0.0, k * cos(p))                 # bends while that leg swings through
        obj["thigh_" + s].rotation_euler.x = R(thigh)
        obj["knee_" + s].rotation_euler.x = R(knee)
        obj["ankle_" + s].rotation_euler.x = R(-0.85 * (thigh + knee))
    obj["hips"].location.z += ground - min(feet())             # the planted foot stays on the ground: a natural bob
    obj["spine"].rotation_euler = (R(4), 0, R(5 * sin(p)))
    obj["neck"].rotation_euler = (R(-3), 0, R(-5 * sin(p)))
    obj["shoulder_r"].rotation_euler = (R(-ARM * sin(p)), R(-11), 0)       # free arm swings against her left leg
    obj["elbow_r"].rotation_euler.x = R(-18 - 10 * max(0.0, sin(p)))
    obj["shoulder_l"].rotation_euler = (R(5 * sin(p)), R(30), 0)           # pistol arm stays up, riding the step
    obj["elbow_l"].rotation_euler.y = R(-125 - 4 * cos(2 * p))
    obj["wrist_l"].rotation_euler.y = R(-10)
    obj["tail"].rotation_euler = (R(-36 + 5 * cos(2 * p)), 0, R(22 + 16 * sin(p - 0.8)))
    skin()
    bpy.context.view_layer.update()


if "idle" in sys.argv:                                          # one standing pose per facing, for the 8-way idle
    FRAMES = 1

    def walk(t):
        pose(True)
        obj["root"].rotation_euler.z = 0
        skin()
        bpy.context.view_layer.update()


loose = [o.name for o in obj if o.type == "MESH" and not o.parent]
walk(0)
hand = obj["wrist_l"].matrix_world @ Vector((3.6, -1.0, -3.0))
pistol(hand + Vector((0.3, 2.2, 0.8)), 17)
gun = obj["pistol"]
bpy.context.view_layer.update()
world = gun.matrix_world.copy()
gun.parent = obj["wrist_l"]
gun.matrix_parent_inverse = obj["wrist_l"].matrix_world.inverted()
gun.matrix_basis = world
print("LOOSE", loose, "SKIN", len(SKIN))

# one framing for every facing and frame, turning about her own axis
cam = sc.camera
cam.data.type = "ORTHO"
d = Vector((0, -cos(ELEV), sin(ELEV)))
cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
q = cam.rotation_euler.to_matrix().inverted()
half, low, high = 0, 1e9, -1e9
for t in range(FRAMES):
    walk(t)
    for _, yaw in FACINGS:
        obj["root"].rotation_euler.z = R(yaw)
        bpy.context.view_layer.update()
        for o in obj:
            if o.type == "MESH" and not o.hide_render:
                for c in o.bound_box:
                    v = q @ (o.matrix_world @ Vector(c))
                    half, low, high = max(half, abs(v.x)), min(low, v.y), max(high, v.y)
COMFY = "comfy" in sys.argv                                     # larger renders plus openpose points, for walk_comfy.py
W, H = (832, 1216) if COMFY else (320, 400)


def keypoints(facing):
    """COCO-18 points of the posed model in image pixels, without the face points the camera cannot see."""
    def at(name, local=(0, 0, 0)):
        v = world_to_camera_view(sc, cam, obj[name].matrix_world @ Vector(local))
        return (v.x * W, (1 - v.y) * H)
    kp = {1: at("neck"), 0: at("neck", (0, -10, 6.4)), 14: at("neck", (-3.3, -6.6, 9.4)), 15: at("neck", (3.3, -6.6, 9.4)),
          16: at("neck", (-6.5, 0, 10)), 17: at("neck", (6.5, 0, 10))}
    for base, side in ((2, "r"), (5, "l")):
        kp.update({base: at("shoulder_" + side), base + 1: at("elbow_" + side), base + 2: at("wrist_" + side)})
    for base, side in ((8, "r"), (11, "l")):
        kp.update({base: at("thigh_" + side), base + 1: at("knee_" + side), base + 2: at("ankle_" + side)})
    for i in {"e": (15, 17), "w": (14, 16), "ne": (0, 14, 15), "n": (0, 14, 15), "nw": (0, 14, 15)}.get(facing, ()):
        del kp[i]
    return kp


unit = max(half * 2 / (W - 8), (high - low) / (H - 8))
cam.location = q.inverted() @ Vector((0, (low + high) / 2, 0)) + d * 600
cam.data.ortho_scale = H * unit
sc.render.resolution_x, sc.render.resolution_y = W, H
sc.render.filter_size = 1.2
sc.eevee.taa_render_samples = 16
for t in range(FRAMES):
    walk(t)
    for name, yaw in FACINGS:
        obj["root"].rotation_euler.z = R(yaw)
        bpy.context.view_layer.update()
        sc.render.filepath = os.path.join(OUT, "%s_%d.png" % (name, t))
        bpy.ops.render.render(write_still=True)
        if COMFY:
            json.dump(keypoints(name), open(os.path.join(OUT, "%s_%d.json" % (name, t)), "w"))
print("DONE")
