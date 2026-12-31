"""Vixen, hand-built as a jointed puppet (adult anthro fox, clothed; design: enemy_art/vixen_workflow/VIXEN.md).
blender -b --factory-startup -P tools/char3d/vixen.py -- <out_dir>
Every limb hangs from an empty at its joint, so posing and animating is just rotating those."""
import bpy, bmesh, json, math, os, sys, random
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "stage_art")); sys.dont_write_bytecode = True
import blib as B

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
PAINT = ARGS[1] if len(ARGS) > 1 else None     # a projection image (projection.py): wraps the painting on
B.reset()

# ---- colours -------------------------------------------------------------------------------
FUR = (226, 212, 240); LAV = (196, 164, 236); HAIR_TOP = (226, 206, 250); PINK = (238, 122, 196)
MAG = (190, 40, 150); DEEP = (90, 22, 96); PAW = (86, 28, 90); EAR_DARK = (62, 24, 80)
KNIT = (248, 246, 244); LEATHER = (48, 40, 58); LEATHER_HI = (92, 78, 112); BLACK = (30, 24, 34)
METAL = (190, 186, 204); EYE = (130, 70, 224); SKIN_PINK = (232, 150, 190)

def grad(v, stops):
    """stops: [(value, colour)] rising."""
    if v <= stops[0][0]:
        return stops[0][1]
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        if v <= b:
            k = (v - a) / (b - a)
            return tuple(ca[i] + (cb[i] - ca[i]) * k for i in range(3))
    return stops[-1][1]

LEG = lambda p: grad(p.z, [(24, DEEP), (28, (146, 30, 132)), (36, (196, 40, 168)), (43, (196, 168, 232))])
HAIR = lambda p: grad(p.z, [(64, (110, 22, 112)), (72, (176, 34, 156)), (81, (196, 52, 176)), (86, LAV), (90, HAIR_TOP)])
EAR = lambda p: grad(p.z, [(91, (196, 168, 232)), (96, LAV), (99, EAR_DARK)])
ARM_FUR = lambda p: DEEP

def briefs(under):
    """Her knit briefs, painted over hips and thigh tops so the two read as one garment."""
    def colour(p):
        edge = 40.0 + abs(p.x) * 0.42        # leg openings rise toward the hips
        if p.z > 48.2 or p.z < edge:
            return under(p)
        return (164, 146, 190) if (p.z > 46.9 or p.z < edge + 1.1) else KNIT
    return colour

def solid(c):
    return lambda p: c

def vc_material():
    m = bpy.data.materials.new("vc"); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    dot = nt.nodes.new("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"; dot.inputs[1].default_value = B.LIGHT
    nt.links.new(geo.outputs["Normal"], dot.inputs[0])
    half = nt.nodes.new("ShaderNodeMath"); half.operation = "MULTIPLY_ADD"; half.inputs[1].default_value = 0.5; half.inputs[2].default_value = 0.5
    nt.links.new(dot.outputs["Value"], half.inputs[0])
    r = nt.nodes.new("ShaderNodeValToRGB"); r.color_ramp.interpolation = "CONSTANT"
    el = r.color_ramp.elements
    el[0].position, el[1].position = 0.0, 0.40
    el.new(0.60); el.new(0.93)
    for e, c in zip(el, ((0.36, 0.27, 0.52), (0.64, 0.55, 0.76), (1.0, 1.0, 1.0), (1.14, 1.12, 1.14))):
        e.color = c + (1.0,)
    nt.links.new(half.outputs[0], r.inputs[0])
    att = nt.nodes.new("ShaderNodeAttribute"); att.attribute_name = "col"
    mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"; mix.inputs["Factor"].default_value = 1.0
    nt.links.new(att.outputs["Color"], mix.inputs["A"]); nt.links.new(r.outputs["Color"], mix.inputs["B"])
    em = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(mix.outputs["Result"], em.inputs["Color"]); nt.links.new(em.outputs[0], out.inputs["Surface"])
    return m

VC = vc_material()
JOINT = {"root": Vector((0, 0, 0))}
NODE = {"root": B.root}

def joint(name, at, parent="root"):
    e = bpy.data.objects.new(name, None); B.sc.collection.objects.link(e)
    bpy.context.view_layer.update()
    e.parent = NODE[parent]; e.location = Vector(at) - JOINT[parent]
    NODE[name], JOINT[name] = e, Vector(at)
    return e

def finish(bm, name, colour, to, hull, smooth=True):
    """Vertices are given in world space; the part then hangs from joint `to`."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    cols = [B.lin(tuple(colour(v.co))) for v in bm.verts]
    ob = B.add(name, bm, VC, NODE[to], Matrix.Translation(-JOINT[to]), hull, smooth)
    for m in ob.modifiers:
        m.use_even_offset = False
    att = ob.data.color_attributes.new("col", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(cols):
        att.data[i].color = c
    return ob

def loft(pts, radii, colour, to="root", hull=0.55, sides=20, arc=None, steps=4, wave=0.0):
    """A smooth limb through `pts`; radii are (side, depth) pairs. arc=(from, to) degrees leaves it open
    (0 = +x, 270 = the front). wave ripples the radius (knitted folds)."""
    P = [Vector(p) for p in pts]
    R = [r if isinstance(r, tuple) else (r, r) for r in radii]
    path, rad = [], []
    n = len(P)
    for i in range(n - 1):
        for s in range(steps):
            t = s / steps
            p0, p1, p2, p3 = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, n - 1)]
            path.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
            rad.append((R[i][0] + (R[i + 1][0] - R[i][0]) * t, R[i][1] + (R[i + 1][1] - R[i][1]) * t))
    path.append(P[-1]); rad.append(R[-1])
    bm = bmesh.new(); rows = []
    a0, a1 = arc if arc else (0, 360)
    count = sides if not arc else sides + 1
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        u = Vector((1, 0, 0)) - t * t.x
        if u.length < 0.2:
            u = Vector((0, 0, 1)) - t * t.z
        u.normalize()
        v = t.cross(u)
        if v.y < 0:          # keep +v pointing to the back
            v = -v
        k = 1 + wave * math.sin(i * 1.7)
        rows.append([bm.verts.new(p + u * math.cos(math.radians(a0 + (a1 - a0) * j / sides)) * rad[i][0] * k
                                    + v * math.sin(math.radians(a0 + (a1 - a0) * j / sides)) * rad[i][1] * k) for j in range(count)])
    for i in range(len(rows) - 1):
        for j in range(count if not arc else count - 1):
            bm.faces.new((rows[i][j], rows[i][(j + 1) % count], rows[i + 1][(j + 1) % count], rows[i + 1][j]))
    if not arc:
        bm.faces.new(rows[0]); bm.faces.new(rows[-1])
    return finish(bm, "loft", colour, to, hull)

def orb(at, size, colour, to="root", hull=0.55, rot=None):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
    m = Matrix.Translation(at) @ (rot or Matrix()) @ Matrix.Diagonal((size[0], size[1], size[2], 1))
    bm.transform(m)
    return finish(bm, "orb", colour, to, hull)

def block(at, size, colour, to="root", hull=0.45, rot=None):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(size) * 0.22, segments=2, affect="EDGES")
    bm.transform(Matrix.Translation(at) @ (rot or Matrix()))
    return finish(bm, "block", colour, to, hull, False)

def roll(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Y")

# ---- joints --------------------------------------------------------------------------------
joint("hips", (0, 0, 44)); joint("spine", (0, 0, 52), "hips"); joint("neck", (0, 0, 68), "spine")
joint("tail", (0, 5, 45), "hips")
for s, n in ((-1, "r"), (1, "l")):     # her right is the viewer's left
    joint("thigh_" + n, (s * 6.4, 0, 44), "hips"); joint("knee_" + n, (s * 8.6, 0, 24), "thigh_" + n); joint("ankle_" + n, (s * 10.4, 0, 6), "knee_" + n)
    joint("shoulder_" + n, (s * 9.6, 0, 65), "spine")
# posed like her sprite: right hand on her hip, pistol raised in the left
joint("elbow_r", (-17, 0.5, 56), "shoulder_r"); joint("wrist_r", (-9.5, -2, 49), "elbow_r")
joint("elbow_l", (16.5, -0.5, 55), "shoulder_l"); joint("wrist_l", (19.5, -5, 66), "elbow_l")

# ---- legs ----------------------------------------------------------------------------------
for s, n in ((-1, "r"), (1, "l")):
    hip, knee, ankle = JOINT["thigh_" + n], JOINT["knee_" + n], JOINT["ankle_" + n]
    loft([(s * 6.0, 0, 47), (s * 7.6, 0, 39), (s * 8.3, 0, 30), knee], [(6.6, 6.4), (7.8, 7.0), (5.4, 5.2), (3.8, 3.9)], briefs(LEG), "thigh_" + n, steps=14, sides=36)
    loft([knee, (s * 9.5, 0.6, 16), ankle], [3.8, 4.0, 2.7], LEG, "knee_" + n)
    # cable-knit leg warmer, slouched and flaring over the paw
    loft([(s * 8.6, 0, 24.5), (s * 9.2, 0.4, 18), (s * 9.9, 0.2, 12), (s * 10.4, -0.3, 7), (s * 10.6, -0.6, 3.4)], [4.8, 5.6, 5.4, 6.6, 6.0],
         lambda p: (196, 188, 208) if int(math.atan2(p.y, p.x - s * 10) * 5) % 2 else KNIT, "knee_" + n, sides=32, wave=0.09, steps=6)
    orb((s * 10.8, -2.2, 2.4), (4.4, 5.6, 2.7), solid(PAW), "ankle_" + n)
    for dx in (-2.0, 0, 2.0):
        orb((s * 10.8 + dx * 1.2, -6.6, 1.8), (1.45, 1.8, 1.5), solid(PAW), "ankle_" + n, hull=0.35)

# ---- torso ---------------------------------------------------------------------------------
loft([(0, 0, 40.5), (0, 0.4, 44), (0, 0.3, 48)], [(8.0, 5.0), (11.8, 6.8), (8.6, 5.4)], briefs(lambda p: FUR), "hips", steps=14, sides=36)
loft([(0, 0.2, 46), (0, 0, 52), (0, 0, 57)], [(9.0, 5.6), (5.5, 4.1), (6.8, 4.8)], solid(FUR), "spine")                       # waist
loft([(0, 0, 55.5), (0, -0.4, 60), (0, -0.2, 65), (0, 0, 68)], [(7.0, 5.1), (8.4, 6.0), (8.6, 5.6), (5.0, 4.0)], solid(KNIT), "spine")   # knit top
for x in (-3.7, 3.7):
    orb((x, -3.8, 61.2), (4.6, 4.0, 4.2), solid(KNIT), "spine", hull=0.4)
for x in (-6, -3, 0, 3, 6):                                                                  # ribbing
    loft([(x, -5.0, 55.8), (x, -5.9, 57.5)], [0.28, 0.28], solid((198, 190, 206)), "spine", hull=0, sides=8)
loft([(0, 0, 67), (0, 0, 70.5)], [(3.9, 3.6), (3.5, 3.3)], solid(KNIT), "neck")                  # collar
loft([(-8.2, -3.6, 65.4), (-4, -7.0, 65.6), (0, -6.4, 65.4), (4, -7.0, 65.6), (8.2, -3.6, 65.4)], [0.85] * 5, solid(BLACK), "spine", hull=0.3, sides=8)  # chest strap
block((0, -7.2, 65.4), (3.0, 1.0, 2.2), solid(METAL), "spine", hull=0.35)
block((0, -7.8, 65.4), (1.2, 0.5, 0.9), solid(BLACK), "spine", hull=0)
leather = lambda p: LEATHER_HI if (abs(p.x) > 8.2 and p.z > 64) else LEATHER
loft([(0, 0.6, 56.5), (0, 0.6, 61), (0, 0.6, 66), (0, 0.6, 68.6)], [(9.3, 6.8), (10.2, 7.2), (10.6, 6.9), (6.0, 5.0)], leather, "spine", arc=(-42, 222), sides=28)   # cropped jacket, open
for s in (-1, 1):
    block((s * 7.0, -5.0, 65.2), (2.6, 1.2, 7.0), solid(LEATHER_HI), "spine", rot=roll(s * 28))     # lapels
    block((s * 9.6, -1.2, 57.4), (2.0, 7.0, 1.6), solid(LEATHER_HI), "spine", hull=0.3)
    # the two straps: from the hem of her top, under the briefs, down each thigh through a buckle
    loft([(s * 3.2, -5.4, 56), (s * 4.0, -5.4, 50), (s * 4.8, -6.5, 45)], [0.62] * 3, solid(KNIT), "hips", hull=0 if PAINT else 0.3, sides=8)
    loft([(s * 4.8, -7.0, 45), (s * 7.6, -7.3, 38), (s * 8.7, -6.0, 30), (s * 9.0, -5.0, 24)], [0.62] * 4, solid(KNIT), "thigh_" + ("r" if s < 0 else "l"), hull=0 if PAINT else 0.3, sides=8)
    block((s * 7.7, -7.6, 37.6), (2.6, 1.0, 2.8), solid(BLACK), "thigh_" + ("r" if s < 0 else "l"), hull=0 if PAINT else 0.45, rot=roll(-s * 8))
    block((s * 7.7, -8.2, 37.6), (1.0, 0.4, 1.4), solid(METAL), "thigh_" + ("r" if s < 0 else "l"), hull=0, rot=roll(-s * 8))

# ---- arms ----------------------------------------------------------------------------------
for s, n in ((-1, "r"), (1, "l")):
    sh, el, wr = JOINT["shoulder_" + n], JOINT["elbow_" + n], JOINT["wrist_" + n]
    loft([(s * 7.8, 0.3, 66), sh.lerp(el, 0.45), el], [3.9, 3.5, 3.1], solid(LEATHER), "shoulder_" + n)
    loft([el, el.lerp(wr, 0.5), el.lerp(wr, 0.9)], [3.1, 3.2, 2.7], solid(LEATHER), "elbow_" + n)
    loft([el.lerp(wr, 0.86), el.lerp(wr, 0.98)], [3.0, 3.0], solid(LEATHER_HI), "elbow_" + n, hull=0.3)   # cuff
    hand = wr + (wr - el).normalized() * 2.4
    orb(hand, (2.6, 2.4, 2.8), solid(PAW), "wrist_" + n)
    orb(hand + Vector((-s * 1.6, -1.5, 0.8)), (1.0, 1.0, 1.6), solid(PAW), "wrist_" + n, hull=0.35)
# pistol, upright in her left hand
g = JOINT["wrist_l"] + (JOINT["wrist_l"] - JOINT["elbow_l"]).normalized() * 2.6 + Vector((0.4, -1.6, 0))
tilt = roll(16)
def gun(dx, dz):
    return g + tilt.to_3x3() @ Vector((dx, 0, dz))
block(gun(0, 0.2), (2.4, 2.2, 5.0), solid((86, 72, 112)), "wrist_l", rot=tilt)
block(gun(-0.2, 7.6), (3.6, 2.8, 11.6), solid((226, 222, 236)), "wrist_l", rot=tilt)
block(gun(-0.2, 7.6) + Vector((0, -1.5, 0)), (1.1, 0.4, 9.4), solid((150, 70, 230)), "wrist_l", hull=0, rot=tilt)
block(gun(-0.2, 14.0), (2.2, 2.0, 1.6), solid(BLACK), "wrist_l", rot=tilt)

# ---- head ----------------------------------------------------------------------------------
orb((0, 0, 79), (9.6, 8.6, 9.2), solid(FUR), "neck")
orb((0, -6.0, 75.4), (4.4, 3.8, 3.0), solid(FUR), "neck", hull=0.35)                             # short muzzle
orb((0, -9.8, 76.6), (1.4, 0.9, 1.0), solid(DEEP), "neck", hull=0)
def mark(pts, r, colour):
    loft(pts, [r] * len(pts), solid(colour), "neck", hull=0, sides=8)
mark([(-2.2, -9.0, 74.0), (-0.8, -9.75, 73.5), (0.6, -9.8, 73.7), (2.0, -9.4, 74.4), (3.2, -8.4, 75.8)], 0.45, DEEP)   # sly smile
for s in (-1, 1):
    orb((s * 4.3, -7.7, 79.6), (3.0, 0.9, 3.5), solid((252, 250, 255)), "neck", hull=0, rot=Matrix.Rotation(math.radians(s * 22), 4, "Z"))
    orb((s * 4.25, -8.45, 79.4), (2.3, 0.6, 3.3), solid(EYE), "neck", hull=0, rot=Matrix.Rotation(math.radians(s * 22), 4, "Z"))
    orb((s * 4.2, -8.95, 79.2), (1.15, 0.4, 2.1), solid((40, 12, 62)), "neck", hull=0)
    orb((s * 4.2 - 0.7, -9.35, 80.5), (0.6, 0.3, 0.6), solid((255, 255, 255)), "neck", hull=0)
    mark([(s * 1.7, -9.0, 81.2), (s * 4.4, -9.5, 82.3), (s * 7.4, -7.2, 82.6), (s * 8.6, -5.6, 83.8)], 0.8, BLACK)     # lash line
    orb((s * 4.3, -8.5, 82.9), (2.9, 1.2, 1.5), solid((206, 176, 228)), "neck", hull=0, rot=Matrix.Rotation(math.radians(s * 22), 4, "Z"))   # upper lid
    orb((s * 6.4, -6.2, 75.6), (1.5, 0.7, 0.7), solid((240, 170, 206)), "neck", hull=0)          # blush
    for dz, ln in ((0, 4.6), (-2.6, 3.6)):                                                       # cheek tufts
        loft([(s * 7.6, -2.5, 76 + dz), (s * (8.0 + ln), -2.0, 74 + dz)], [(1.9, 1.5), (0.15, 0.15)], solid(FUR), "neck", hull=0.4, sides=10)
    # ears
    loft([(s * 5.4, 1.0, 85.5), (s * 9.0, 1.2, 93), (s * 11.8, 1.4, 102)], [(5.6, 2.8), (4.2, 2.0), (0.25, 0.25)], EAR, "neck", sides=14)
    loft([(s * 6.0, -1.5, 87), (s * 8.8, -1.2, 93), (s * 10.8, 0.2, 99)], [(3.1, 0.7), (2.1, 0.5), (0.15, 0.15)], solid(SKIN_PINK), "neck", hull=0, sides=10)

# hair: a back mass, then locks as tapered clumps
orb((0, 2.6, 80.5), (10.6, 8.4, 9.6), HAIR, "neck")
orb((0, 0.8, 86.0), (9.0, 7.6, 4.6), HAIR, "neck", hull=0.4)
def lock(pts, w, d=None):
    d = d or w * 0.55
    k = [1.0, 0.85, 0.55, 0.05]
    loft(pts, [(w * k[i], d * k[i]) for i in range(len(pts))], HAIR, "neck", hull=0.45, sides=10)
for s in (-1, 1):
    lock([(s * 7.0, -2.0, 87), (s * 10.4, -3.0, 80), (s * 9.6, -4.6, 72), (s * 11.4, -4.0, 66)], 3.0)   # front side locks
    lock([(s * 8.6, 2.0, 86), (s * 12.4, 2.0, 78), (s * 12.0, 1.5, 71), (s * 15.4, 1.0, 68)], 3.6)
    lock([(s * 6.0, 6.0, 85), (s * 9.0, 8.4, 77), (s * 8.4, 8.6, 70), (s * 11.6, 8.0, 64)], 4.0)
rng = random.Random(11)
for s in (-1, 1):
    for x, y, z, ln, up in ((9.5, -2.5, 84, 6, -2), (10.5, 0, 77, 7, -1), (10, -3.5, 70, 5, -3), (12, 1, 72, 6, 1), (9, 6, 67, 6, -2), (10.5, 4, 82, 6, 1), (8, 2, 90, 5, 2.5)):
        lock([(s * (x - 2), y, z + 2), (s * (x + 1), y - 0.5, z - 0.5), (s * (x + ln * 0.7), y - 1, z + up - 1.5), (s * (x + ln), y - 1, z + up)], 2.1, 1.1)
for x in (-7, -2.5, 2.5, 7):                                                                  # ragged ends at the back
    lock([(x, 8.0, 76), (x * 1.15, 10.2, 70), (x * 1.3, 9.8, 65), (x * 1.6, 9.0, 61)], 2.8)
lock([(0, 8.0, 86), (0, 10.4, 78), (0.6, 9.6, 71), (-0.6, 9.4, 63)], 5.2)
lock([(1.0, -3.0, 89.5), (-1.2, -8.0, 86.6), (-2.0, -9.4, 84.4), (-0.4, -9.8, 81.4)], 2.3, 1.1)    # fringe, between the eyes
lock([(2.0, -3.0, 89.0), (4.6, -7.4, 86.6), (7.2, -7.8, 85.0), (9.6, -5.6, 82.0)], 2.8, 1.1)
lock([(-1.0, -3.0, 89.0), (-4.8, -7.4, 87.0), (-7.8, -7.2, 85.0), (-9.8, -5.4, 81.0)], 2.8, 1.1)
loft([(0.5, -1, 89), (1.5, -1.5, 96), (-1.5, -2, 99.5), (-4.0, -2.2, 97.4), (-3.6, -2.3, 95.0)], [1.1, 0.9, 0.75, 0.55, 0.12], solid(HAIR_TOP), "neck", hull=0.4, sides=10)   # ahoge

# ---- tail ----------------------------------------------------------------------------------
TAIL = [(0, 5.5, 45), (-7, 11, 37), (-16, 13, 25), (-27, 11.5, 22), (-35, 9.5, 31), (-36, 8.5, 45)]
TR = [2.8, 7.0, 9.8, 10.4, 7.6, 0.4]
def tail_col(p):
    if p.x < -26 and p.z > 39: return DEEP
    if p.x < -25 and p.z > 33: return MAG
    return grad(p.z, [(14, LAV), (34, FUR)])
loft(TAIL, TR, tail_col, "tail", sides=28, steps=8)
rng = random.Random(4)
for i in range(1, len(TAIL) - 1):                      # clumps of fur breaking up the outline, lying along the tail
    for k in range(9):
        t = rng.random()
        p0, p1 = Vector(TAIL[i]), Vector(TAIL[i + 1])
        along = (p1 - p0).normalized()
        side = Vector((along.z, 0, -along.x)).normalized() * (1 if k % 2 else -1)
        r = TR[i] + (TR[i + 1] - TR[i]) * t
        base = p0.lerp(p1, t) + side * r * 0.62 + Vector((0, rng.uniform(-3, 1), 0))
        end = base + along * rng.uniform(4.5, 7.5) + side * r * rng.uniform(0.45, 0.7)
        loft([base, base.lerp(end, 0.5) + side * 0.8, end], [(2.6, 2.0), (1.6, 1.2), (0.12, 0.12)], tail_col, "tail", hull=0.4, sides=8, steps=3)
# small ruffs at the hips and below the knees' fade
for s in (-1, 1):
    for j, (x, z) in enumerate(((11.6, 45), (13.0, 41.5), (13.4, 38))):
        loft([(s * (x - 2.5), 0, z + 1), (s * (x + 2.2), -0.5, z - 2.5)], [(2.2, 1.6), (0.12, 0.12)], solid(FUR), "thigh_" + ("r" if s < 0 else "l"), hull=0.35, sides=8)

NODE["neck"].scale = (1.14, 1.14, 1.14)
NODE["tail"].scale = (1.04, 1.0, 1.04)


def wrap(image_path, mid, yaw, elev, w, h, scale):
    """Project the painting from the front camera into each part's UVs, so it moves with the part.
    Only surfaces that camera can see take it; the rest keep their own colours."""
    a, e = math.radians(yaw), math.radians(elev)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    q = (-d).to_track_quat("-Z", "Y")
    right, up = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0))
    px = max(w, h) / scale
    bpy.context.view_layer.update()
    parts = [o for o in B.sc.objects if o.type == "MESH" and "col" in o.data.color_attributes]
    for o in parts:
        for m in o.modifiers:
            m.show_viewport = False
    deps = bpy.context.evaluated_depsgraph_get()
    img = bpy.data.images.load(os.path.abspath(image_path))
    for o in parts:
        me = o.data
        mw = o.matrix_world
        nm = mw.to_3x3().inverted_safe().transposed()
        world = [mw @ v.co for v in me.vertices]
        seen = []
        for v, p in zip(me.vertices, world):
            n = (nm @ v.normal).normalized()
            ok = n.dot(d) > 0.12 and not B.sc.ray_cast(deps, p + n * 0.35 + d * 0.35, d)[0]
            seen.append(1.0 if ok else 0.0)
        uv = me.uv_layers.new(name="proj")
        for loop in me.loops:
            r = world[loop.vertex_index] - mid
            uv.data[loop.index].uv = ((r.dot(right) * px + w / 2) / w, (r.dot(up) * px + h / 2) / h)
        att = me.attributes.new("seen", "FLOAT", "POINT")
        for i, val in enumerate(seen):
            att.data[i].value = val
    for o in parts:
        for m in o.modifiers:
            m.show_viewport = True
    nt = VC.node_tree
    em = next(n for n in nt.nodes if n.type == "EMISSION")
    base = em.inputs["Color"].links[0].from_socket
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img; tex.interpolation = "Closest"; tex.extension = "CLIP"
    uvn = nt.nodes.new("ShaderNodeUVMap"); uvn.uv_map = "proj"
    nt.links.new(uvn.outputs["UV"], tex.inputs["Vector"])
    s_ = nt.nodes.new("ShaderNodeAttribute"); s_.attribute_name = "seen"
    both = nt.nodes.new("ShaderNodeMath"); both.operation = "MULTIPLY"
    nt.links.new(s_.outputs["Fac"], both.inputs[0]); nt.links.new(tex.outputs["Alpha"], both.inputs[1])
    gate = nt.nodes.new("ShaderNodeMath"); gate.operation = "GREATER_THAN"; gate.inputs[1].default_value = 0.45
    nt.links.new(both.outputs[0], gate.inputs[0])
    mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"
    nt.links.new(gate.outputs[0], mix.inputs["Factor"])
    nt.links.new(base, mix.inputs["A"]); nt.links.new(tex.outputs["Color"], mix.inputs["B"])
    nt.links.new(mix.outputs["Result"], em.inputs["Color"])


if PAINT:
    wrap(PAINT, Vector((-6, 0, 51)), 0, 8, 720, 900, 116)

# ---- renders -------------------------------------------------------------------------------
sc = B.sc
cam_data = bpy.data.cameras.new("cam"); cam_data.type = "ORTHO"
cam = bpy.data.objects.new("cam", cam_data); sc.collection.objects.link(cam); sc.camera = cam
sc.render.engine = "BLENDER_EEVEE_NEXT"
sc.render.filter_size = 0.01
sc.render.film_transparent = True
sc.render.image_settings.color_mode = "RGBA"
sc.view_settings.view_transform = "Standard"

def shoot(name, yaw, elev, w, h, scale, samples):
    a, e = math.radians(yaw), math.radians(elev)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    mid = Vector((-6, 0, 51))
    cam.location = mid + d * 600
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    cam_data.ortho_scale = scale
    sc.eevee.taa_render_samples = samples
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)

def face_points(name, yaw, elev):
    """Where her eyes, nose and mouth land in the game-size frame (84 x 114, one unit per pixel)."""
    a, e = math.radians(yaw), math.radians(elev)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    q = (-d).to_track_quat("-Z", "Y")
    right, up = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0))
    bpy.context.view_layer.update()
    head = NODE["neck"].matrix_world @ Matrix.Translation(-JOINT["neck"])
    out = {}
    for key, p, outward in (("eye_r", (-4.3, -9.0, 79.6), (-0.42, -0.9, 0)), ("eye_l", (4.3, -9.0, 79.6), (0.42, -0.9, 0)),
                            ("nose", (0, -9.8, 76.6), (0, -1, 0)), ("mouth", (0.3, -9.7, 74.0), (0, -1, 0))):
        facing = (head.to_3x3() @ Vector(outward)).normalized().dot(d)
        if key.startswith("eye") and facing < 0.45:
            continue
        r = head @ Vector(p) - Vector((-6, 0, 51))
        out[key] = (r.dot(right) + 42 - 0.5, 57 - r.dot(up) - 0.5, facing)
    with open(os.path.join(OUT, name + "_face.json"), "w") as f:
        json.dump(out, f)

for name, yaw in (("front", 0), ("quarter", 35), ("side", 90), ("back", 180)):
    shoot(name, yaw, 8, 720, 900, 116, 16)
    face_points(name, yaw, 18)
    shoot(name + "_game", yaw, 18, 84 * 4, 114 * 4, 114, 1)    # one pixel of sprite = one unit, 4x over
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "vixen.blend"))
print("DONE")
