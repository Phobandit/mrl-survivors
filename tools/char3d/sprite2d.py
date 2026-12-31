"""The full-size Vixen model posed and rendered for a 2D sprite pass (sprite2d_pixel.py finishes it).
blender -b tools/stage_art/blend/vixen_full.blend -P tools/char3d/sprite2d.py -- <out_dir>"""
import bpy, math, sys, os, json
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view

OUT = sys.argv[sys.argv.index("--") + 1]
sc = bpy.context.scene
obj = sc.objects
SS = 4
ELEV = math.radians(6)
# points on her face, in the neck's own space (model units from the joint at z 89)
FACE = {"eye_r": (-3.3, -6.6, 9.4), "eye_l": (3.3, -6.6, 9.4), "mouth": (0.0, -9.5, 4.4)}
for o in obj:                                            # a heavier ink edge so the thigh straps still read when small
    if o.name.startswith("strap"):
        for m in o.modifiers:
            if m.type == "SOLIDIFY":
                m.thickness = 1.0

rest = {o.name: (o.location.copy(), o.scale.copy(), o.rotation_euler.copy()) for o in obj if o.type == "EMPTY"}


def flat(name, rgb):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    e = nt.nodes.new("ShaderNodeEmission"); o = nt.nodes.new("ShaderNodeOutputMaterial")
    e.inputs[0].default_value = [(c / 255) ** 2.2 for c in rgb] + [1]
    nt.links.new(e.outputs[0], o.inputs[0])
    return m


def pistol(at, lean):
    """Her pistol: blocks with an ink hull, grip at `at`, barrel up and leaning outward."""
    root = bpy.data.objects.new("pistol", None); sc.collection.objects.link(root)
    root.scale = (.82, .82, .82)
    root.location, root.rotation_euler = at, (0, math.radians(lean), math.radians(-12))
    steel, light, dark, violet = (flat("g%d" % i, c) for i, c in enumerate(((172, 170, 194), (240, 240, 252), (78, 74, 100), (158, 112, 224))))
    parts = [((0, 0, 9.8), (4.6, 3.0, 17.0), steel), ((-1.3, -1.6, 9.8), (1.5, .4, 16.0), light),     # slide, its shine
             ((0, 0, 0.6), (4.2, 3.0, 2.8), dark), ((0.2, 0, -3.2), (3.4, 2.6, 6.0), dark),            # frame, grip
             ((-3.0, 0, -0.9), (.9, 1.6, 3.4), dark), ((-2.0, 0, -2.6), (2.6, 1.6, .8), dark),         # trigger guard
             ((0.9, 0, 19.0), (1.2, 1.4, 1.6), dark), ((0.3, -1.7, 6.0), (3.6, .4, 1.2), violet)]      # sight, band
    for i, (loc, size, mat) in enumerate(parts):
        v = [(x * size[0] / 2, y * size[1] / 2, z * size[2] / 2) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        me = bpy.data.meshes.new("pistol"); me.from_pydata(v, [], f)
        me.materials.append(mat); me.materials.append(bpy.data.materials["ink"])
        o = bpy.data.objects.new("pistol.%d" % i, me); sc.collection.objects.link(o)
        o.parent, o.location = root, loc
        if size[1] > 1:
            hull = o.modifiers.new("ink", "SOLIDIFY")
            hull.thickness, hull.offset, hull.use_flip_normals, hull.material_offset = .7, 1, True, 1


def pose(compact):
    for n, (loc, scale, rot) in rest.items():
        o = obj[n]
        o.location, o.scale, o.rotation_euler = loc.copy(), scale.copy(), rot.copy()
    obj["tail"].rotation_euler = (math.radians(-34), 0, math.radians(72))  # swung out and low, to read from the front
    obj["tail"].scale = (1.2, 1.2, 1.2)
    # pistol hand up beside her shoulder, the other on her hip
    for name, deg in (("shoulder_l", 30), ("elbow_l", -125), ("wrist_l", -10), ("shoulder_r", -8), ("elbow_r", -88)):
        obj[name].rotation_euler.y = math.radians(deg)
    if compact:
        obj["neck"].scale = (1.55, 1.55, 1.55)
        for side in "rl":
            obj["thigh_" + side].scale.z = 0.76
        obj["hips"].location.z -= 12.5
    bpy.context.view_layer.update()


cam = sc.camera
cam.data.type = "ORTHO"
d = Vector((0, -math.cos(ELEV), math.sin(ELEV)))
cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()


def bounds():
    pts = []
    q = cam.rotation_euler.to_matrix().inverted()
    for o in obj:
        if o.type == "MESH" and not o.hide_render:
            pts += [q @ (o.matrix_world @ Vector(c)) for c in o.bound_box]
    return q, min(p.x for p in pts), max(p.x for p in pts), min(p.y for p in pts), max(p.y for p in pts)


for name, turn, compact, tall in (("front", 0, True, 128), ("turned", 20, True, 128)):
    for o in [o for o in obj if o.name.startswith("pistol")]:
        bpy.data.objects.remove(o)
    pose(compact)
    obj["neck"].rotation_euler.z = rest["neck"][2].z + math.radians(turn)
    bpy.context.view_layer.update()
    hand = obj["wrist_l"].matrix_world @ Vector((3.6, -1.0, -3.0))
    pistol(hand + Vector((0.3, 2.2, 0.8)), 17)
    bpy.context.view_layer.update()
    q, x0, x1, y0, y1 = bounds()
    unit = (y1 - y0) / tall                                    # model units per sprite pixel
    w, h = int((x1 - x0) / unit) + 4, tall + 4
    centre = q.inverted() @ Vector(((x0 + x1) / 2, (y0 + y1) / 2, 0))
    cam.location = centre + d * 600
    cam.data.ortho_scale = max(w, h) * unit
    sc.render.resolution_x, sc.render.resolution_y = w * SS, h * SS
    sc.eevee.taa_render_samples = 24                      # one sample turns the blush into solid paint
    sc.render.filter_size = 0.01
    bpy.context.view_layer.update()
    sc.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    pts = {}
    for k, p in FACE.items():
        v = world_to_camera_view(sc, cam, obj["neck"].matrix_world @ Vector(p))
        pts[k] = (v.x * w, (1 - v.y) * h)
    nm = obj["neck"].matrix_world
    head = obj["head"]
    tip = min((head.matrix_world @ v.co for v in head.data.vertices if 93 < (head.matrix_world @ v.co).z < 99),
              key=lambda c: (nm.inverted() @ c).y)
    v = world_to_camera_view(sc, cam, tip)
    pts["nose"] = (v.x * w, (1 - v.y) * h)
    straps = []                                               # centre line of each thigh strap below the briefs
    for o in obj:
        if o.name.startswith("strap"):
            pts3 = [(v.co.z, o.matrix_world @ v.co) for v in o.data.vertices if v.co.z < 42.5]   # rest height
            lo, line = min(z for z, _ in pts3), []
            for k in range(12):
                z = lo + (42.5 - lo) * k / 11
                near = [c for rz, c in pts3 if abs(rz - z) < 1.6]
                if near:
                    v = world_to_camera_view(sc, cam, sum(near, Vector()) / len(near))
                    line.append((v.x * w, (1 - v.y) * h))
            straps.append(line)
    pts["straps"] = straps
    json.dump(pts, open(os.path.join(OUT, name + ".json"), "w"))
print("DONE")
