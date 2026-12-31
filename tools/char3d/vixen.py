"""Vixen at full size, hand-built as a jointed puppet and measured off her 3D sheet's front view
(adult anthro fox, clothed; design: enemy_art/vixen_workflow/VIXEN.md). 1 unit = 10 pixels of that picture.
blender -b --factory-startup -P tools/char3d/vixen.py -- <out_dir>
vixen_compact.py is the earlier short build (kept for the game-size work later)."""
import bpy, bmesh, json, math, os, sys, random
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "stage_art")); sys.dont_write_bytecode = True
import blib as B

OUT = sys.argv[sys.argv.index("--") + 1]
DOLL = "sheet" not in sys.argv     # hair and ears painted like the doll head (the default) or like the 3D sheet
B.reset()

# ---- colours -------------------------------------------------------------------------------
# FUR and FACE are her peach skin tone, taken from a photo of the doll
FUR = (242, 205, 185); FACE = (244, 208, 187); LILAC = (236, 230, 250); LAV = (188, 156, 232); PINKHAIR = (214, 92, 208); STREAK = (138, 110, 224)
PAW = (48, 22, 30); SHINE = (100, 58, 72); CLAW = (20, 8, 14); PAD = (214, 122, 148); EAR_TIP = (70, 46, 150); KNIT = (250, 245, 232); KNIT_DARK = (172, 158, 164); LEATHER = (30, 27, 36)
LEATHER_HI = (92, 88, 116); BLACK = (24, 20, 28); METAL = (184, 182, 196); EYE = (132, 62, 214); LIP = (178, 36, 62); SHADOW_RED = (206, 96, 110)

def grad(v, stops):
    """stops: [(value, colour)] rising."""
    if v <= stops[0][0]:
        return stops[0][1]
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        if v <= b:
            k = (v - a) / (b - a)
            return tuple(ca[i] + (cb[i] - ca[i]) * k for i in range(3))
    return stops[-1][1]

COAT = (222, 180, 212)          # light purple fur on her sides and back; the front keeps the face's skin tone
def coated(p):
    """FUR on the front panel (inner thighs, belly, chest), COAT round the sides and back, with a ragged edge."""
    edge = along_w(p.z) + 0.25 * math.sin(p.z * 2.3)
    k = max((abs(p.x) - edge) / 1.8 + 0.5, (p.y + 0.4) / 1.6)
    k = min(1.0, max(0.0, k))
    return tuple(f + (c - f) * k for f, c in zip(FUR, COAT))
def along_w(z):
    """Half-width of the skin-toned front at height z."""
    return grad(z, [(46, (0.0, 0, 0)), (51, (1.5, 0, 0)), (56, (5.0, 0, 0)), (60, (6.4, 0, 0)), (65, (5.6, 0, 0)), (70, (4.6, 0, 0)), (76, (5.0, 0, 0)), (84, (6.5, 0, 0))])[0]
def coat(p):
    return coated(p)
coat.skin = True
def LEG(p):
    low = [(20, (44, 18, 28)), (27, (68, 20, 42)), (31, (122, 26, 76)), (35, (180, 46, 112)), (40, (210, 100, 150))]
    if p.z <= 40:
        return grad(p.z, low)
    k = min(1.0, (p.z - 40) / 10.0)
    return tuple(a + (b - a) * k for a, b in zip(low[-1][1], coated(p)))
HAIR = lambda p: grad(p.z, [(89, PINKHAIR), (93.5, (222, 128, 224)), (97.5, (222, 190, 242)), (101, (246, 240, 252))])
EAR = lambda p: grad(p.z, [(104, LILAC), (108, LAV), (111, EAR_TIP)])
EAR_IN = lambda p: (226, 208, 240); TUFT = lambda p: FUR; TIP = LILAC
if DOLL:
    HAIR = lambda p: grad(p.z, [(84, (164, 28, 122)), (91, (192, 50, 150)), (97, (212, 86, 180)), (103, (224, 120, 200)), (108, (232, 156, 216))])
    STREAK = (148, 140, 228); TIP = (228, 150, 214)
    EAR = lambda p: grad(p.z, [(103, (170, 110, 160)), (106.5, (74, 48, 74)), (111, (40, 22, 38))])
    EAR_IN = lambda p: grad(p.z, [(104.5, (240, 188, 214)), (108, (150, 160, 222))]); TUFT = lambda p: (238, 186, 216)

def solid(c):
    f = lambda p: c
    f.skin = c in (FUR, FACE, PAW)
    f.leather = c in (LEATHER, LEATHER_HI)
    return f

def vc_material(tones=((0.36, 0.27, 0.52), (0.64, 0.55, 0.76), (1.0, 1.0, 1.0), (1.14, 1.12, 1.14))):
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
    for e, c in zip(el, tones):
        e.color = c + (1.0,)
    nt.links.new(half.outputs[0], r.inputs[0])
    att = nt.nodes.new("ShaderNodeAttribute"); att.attribute_name = "col"
    mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"; mix.inputs["Factor"].default_value = 1.0
    nt.links.new(att.outputs["Color"], mix.inputs["A"]); nt.links.new(r.outputs["Color"], mix.inputs["B"])
    em = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(mix.outputs["Result"], em.inputs["Color"]); nt.links.new(em.outputs[0], out.inputs["Surface"])
    return m

VC = vc_material()
SKIN = vc_material(((0.70, 0.48, 0.60), (0.93, 0.82, 0.86), (1.0, 1.0, 1.0), (1.02, 1.02, 1.02)))     # fur and paws: warm shadows
CLOTH = vc_material(((0.66, 0.58, 0.72), (0.84, 0.79, 0.88), (1.0, 1.0, 1.0), (1.03, 1.02, 1.02)))

def leather_material():
    m = vc_material(((0.55, 0.50, 0.66), (0.80, 0.76, 0.90), (1.0, 1.0, 1.0), (1.6, 1.55, 1.75)))
    m.name = "leather"; nt = m.node_tree
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    half = nt.nodes.new("ShaderNodeVectorMath"); half.operation = "ADD"; half.inputs[1].default_value = B.LIGHT
    nt.links.new(geo.outputs["Incoming"], half.inputs[0])
    unit = nt.nodes.new("ShaderNodeVectorMath"); unit.operation = "NORMALIZE"; nt.links.new(half.outputs[0], unit.inputs[0])
    dot = nt.nodes.new("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"
    nt.links.new(geo.outputs["Normal"], dot.inputs[0]); nt.links.new(unit.outputs[0], dot.inputs[1])
    r = nt.nodes.new("ShaderNodeValToRGB"); r.color_ramp.interpolation = "CONSTANT"
    el = r.color_ramp.elements
    el[0].position, el[1].position = 0.0, 0.90
    el.new(0.975)
    for e, c in zip(el, ((0, 0, 0), (0.035, 0.032, 0.062), (0.42, 0.40, 0.56))):      # nothing, sheen, glint
        e.color = c + (1.0,)
    nt.links.new(dot.outputs["Value"], r.inputs[0])
    add = nt.nodes.new("ShaderNodeMix"); add.data_type = "RGBA"; add.blend_type = "ADD"; add.inputs["Factor"].default_value = 1.0
    em = next(n for n in nt.nodes if n.type == "EMISSION")
    base = em.inputs["Color"].links[0].from_socket
    nt.links.new(base, add.inputs["A"]); nt.links.new(r.outputs["Color"], add.inputs["B"])
    nt.links.new(add.outputs["Result"], em.inputs["Color"])
    return m

LEATHER_MAT = leather_material()
JOINT = {"root": Vector((0, 0, 0))}
NODE = {"root": B.root}

def joint(name, at, parent="root"):
    e = bpy.data.objects.new(name, None); B.sc.collection.objects.link(e)
    bpy.context.view_layer.update()
    e.parent = NODE[parent]; e.location = Vector(at) - JOINT[parent]
    NODE[name], JOINT[name] = e, Vector(at)
    return e

SEAT = False
def finish(bm, name, colour, to, hull, smooth=True):
    """Vertices are given in world space; the part then hangs from joint `to`."""
    if PINCH:                                        # keep the inner thighs out of the way of the briefs
        for v in bm.verts:
            side = 1 if PINCH > 0 else -1
            room = 1.9 * min(1.0, max(0.0, (56.0 - v.co.z) / 2.0))
            if 46.0 < v.co.z < 56.0 and v.co.x * side < room:
                v.co.x = side * room
    if SEAT:
        for v in bm.verts:
            if v.co.y > 0:
                v.co.y *= 1.0 + 0.36 * math.exp(-((v.co.z - 55.0) / 6.0) ** 2)
    if REC is not None:
        base = len(REC[0]); index = {v: i for i, v in enumerate(bm.verts)}
        REC[0].extend(v.co.copy() for v in bm.verts)
        REC[1].extend([base + index[v] for v in f.verts] for f in bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    cols = [B.lin(tuple(colour(v.co))) for v in bm.verts]
    ob = B.add(name, bm, VC, NODE[to], Matrix.Translation(-JOINT[to]), hull, smooth)
    for m in ob.modifiers:
        m.use_even_offset = False
    att = ob.data.color_attributes.new("col", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(cols):
        att.data[i].color = c
    if colour is LEG or getattr(colour, "skin", False):
        ob.data.materials[0] = SKIN
    elif getattr(colour, "leather", False):
        ob.data.materials[0] = LEATHER_MAT
    elif min(sum(c[i] for c in cols) / max(1, len(cols)) for i in range(3)) > 0.5:      # pale: knit and straps
        ob.data.materials[0] = CLOTH
    return ob

def loft(pts, radii, colour, to="root", hull=0.55, sides=20, arc=None, steps=4, wave=0.0, blade=False, over=None):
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
        if blade:
            u = Vector((-t.z, 0, t.x))
        u.normalize()
        v = t.cross(u)
        if v.y < 0:          # keep +v pointing to the back
            v = -v
        k = 1 + wave * math.sin(i * 1.7)
        rows.append([bm.verts.new(p + u * math.cos(math.radians(a0 + (a1 - a0) * j / sides)) * rad[i][0] * k
                                    + v * math.sin(math.radians(a0 + (a1 - a0) * j / sides)) * rad[i][1] * k) for j in range(count)])
    if over is not None:
        for row in rows:
            for j, q in enumerate(row):
                hit = over.ray_cast(Vector((q.co.x, -40, q.co.z)), Vector((0, 1, 0)))[0]
                if hit is not None:
                    near = max(0.0, -math.sin(math.radians(a0 + (a1 - a0) * j / sides)))
                    q.co.y = min(q.co.y, hit.y - 0.55 - 0.8 * near)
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

# ---- joints (A-pose, as on the sheet) --------------------------------------------------------
joint("hips", (0, 0, 58)); joint("spine", (0, 0, 68), "hips"); joint("neck", (0, 0, 89), "spine")
joint("tail", (0, 6, 62), "hips")
for s, n in ((-1, "r"), (1, "l")):     # her right is the viewer's left
    joint("thigh_" + n, (s * 7.4, 0, 58), "hips"); joint("knee_" + n, (s * 9.2, 0, 34), "thigh_" + n); joint("ankle_" + n, (s * 11.4, 0, 6), "knee_" + n)
    joint("shoulder_" + n, (s * 9.6, 0.6, 85), "spine")
    joint("elbow_" + n, (s * 19.5, 1.0, 75), "shoulder_" + n); joint("wrist_" + n, (s * 29.0, 0, 66.5), "elbow_" + n)
H = 0.34          # outline thickness

def cable(x, z, pitch=3.2):
    """Cable knit at (across, height): -> (colour, how far it stands up, 0..1). Two strands plait between furrows."""
    u = ((x % pitch) - pitch / 2) / pitch              # -0.5 .. 0.5 across one cable
    if abs(u) > 0.4:
        return (222, 213, 207), 0.0                     # the furrow between cables
    phase = z * 2.3
    da, db = abs(u - 0.18 * math.sin(phase)), abs(u + 0.18 * math.sin(phase))
    for d in ((da, db) if math.cos(phase) > 0 else (db, da)):      # the strand on top comes first
        if d < 0.11:
            return KNIT, 1.0
        if d < 0.17:
            return (226, 217, 212), 0.4                 # its shadowed edge, drawn over the strand beneath
    return (244, 238, 228), 0.3

def knit(p):
    return cable(p.x, p.z, 2.6)[0]

REC = ([], [])           # body surface (vertices, faces) that fitted clothing is laid over
def along(table, z):
    """Linear lookup in a list of (z, value, ...) rows sorted by rising z."""
    if z <= table[0][0]:
        return table[0][1:]
    for a, b in zip(table, table[1:]):
        if z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            return tuple(u + (v - u) * t for u, v in zip(a[1:], b[1:]))
    return table[-1][1:]

def warmer(s, n):
    shape = ((3.4, 12.1, -0.5, 4.5), (5, 11.9, -0.4, 4.0), (7.5, 11.75, -0.3, 3.8), (10, 11.5, -0.2, 3.9), (13, 11.2, -0.1, 4.0), (18, 10.8, 0.2, 4.5), (25, 10.2, 0.3, 5.1), (32, 9.6, 0.1, 4.65))
    folds = ((8.6, 0.8, 0.6, 0.4), (11.8, 0.95, 1.1, 2.1), (15.6, 0.9, 1.3, 4.0), (20.0, 0.5, 1.8, 5.3))
    front = math.radians(270 - s * 8)
    N, M = 240, 170
    bm = bmesh.new(); rows, cols = [], []
    def ring(z_of, shrink, fold=1.0):
        row = []
        for j in range(N):
            a = 2 * math.pi * j / N
            z = z_of(a)
            x, y, r = along(shape, z)
            for zk, amp, tilt, phase in folds:
                d = z - zk - tilt * math.sin(a + phase) - 0.35 * math.sin(3 * a + phase * 2)
                r += fold * amp * (math.exp(-(d / 0.95) ** 2) - 0.45 * math.exp(-((d + 1.6) / 0.7) ** 2))
            r += fold * 0.55 * min(1.0, max(0.0, (6.8 - z) / 0.25))                       # turned cuff
            shade, up = cable(a * 10 * 2.8 / (2 * math.pi), z, 2.8)         # ten cables round the leg
            r += fold * 0.11 * up - shrink
            row.append(bm.verts.new((s * x + math.cos(a) * r, y + math.sin(a) * r, z)))
            cols.append(shade)
        rows.append(row)
    top = lambda a: 26.6 + 4.6 * max(0.0, math.cos(a - front)) ** 3
    ring(lambda a: 6.0, 1.3, 0); ring(lambda a: 3.4, 0.7, 0)                                # inside of the hem
    for i in range(M + 1):
        ring(lambda a: 3.4 + (top(a) - 3.4) * i / M, 0.0)
    ring(top, 0.55, 0); ring(lambda a: top(a) - 3.0, 0.9, 0)                                  # inside of the top
    for a, b in zip(rows, rows[1:]):
        for j in range(N):
            bm.faces.new((a[j], a[(j + 1) % N], b[(j + 1) % N], b[j]))
    it = iter(cols)
    finish(bm, "warmer", lambda p: next(it), "knee_" + n, 0.3)

PINCH = 0
# ---- legs ----------------------------------------------------------------------------------
for s, n in ((-1, "r"), (1, "l")):
    knee, ankle = JOINT["knee_" + n], JOINT["ankle_" + n]
    PINCH = s
    # the thigh runs on past the knee and tapers inside the calf; the shin starts just inside it, so no seam shows
    loft([(s * 5.5, 1.5, 60.5), (s * 7.0, 1.9, 57.0), (s * 8.0, 1.5, 53.5), (s * 8.7, 0.6, 48.5), (s * 8.85, 0.25, 45.5), (s * 8.95, 0.1, 42.5), (s * 9.0, 0, 39), knee, (s * 9.4, 0.1, 31.0)],
         [(3.0, 3.8), (5.6, 6.8), (6.9, 7.5), (6.35, 6.45), (5.75, 5.85), (5.15, 5.25), (4.5, 4.6), (3.95, 4.15), (2.8, 3.0)], LEG, "thigh_" + n, hull=H, sides=48, steps=16)
    PINCH = 0
    loft([(s * 9.05, 0.0, 36.0), (s * 9.3, -0.1, 32.5), (s * 9.8, 0.2, 27), (s * 10.3, 0.2, 21), (s * 11.0, 0.2, 13), (s * 11.4, 0.5, 7.5), (s * 11.7, 0.1, 4.6), (s * 12.0, -1.0, 2.6)],
         [(3.6, 3.8), (3.85, 4.05), (4.05, 4.4), (3.8, 4.15), (2.75, 3.0), (2.35, 2.6), (2.6, 3.0), (3.0, 3.6)], LEG, "knee_" + n, hull=H, sides=40, steps=14)
    warmer(s, n)
    orb((s * 12.1, -1.8, 2.3), (4.0, 5.2, 2.4), solid(PAW), "ankle_" + n, hull=H)
    for i, dx in enumerate((-3.3, -1.15, 1.15, 3.3)):
        y = -6.6 + abs(dx) * 0.4
        orb((s * 12.1 + dx, y, 1.75), (1.15, 2.1, 1.75), solid(PAW), "ankle_" + n, hull=0.28)
        orb((s * 12.1 + dx, y - 1.45, 0.95), (0.82, 1.0, 0.72), solid(PAD), "ankle_" + n, hull=0.12)              # toe pad
        loft([(s * 12.1 + dx, y - 1.5, 2.6), (s * 12.1 + dx * 1.04, y - 2.9, 2.1)], [(0.42, 0.42), (0.06, 0.06)], solid(CLAW), "ankle_" + n, hull=0.14, sides=10)

# ---- torso ---------------------------------------------------------------------------------
def melt(build, colour, to, hull):
    """Lofts made by build() remeshed into one smooth surface, so no ledge or outline shows where they meet."""
    global REC, PINCH
    keep, REC = REC, None
    parts = build()
    REC, PINCH = keep, 0
    bm = bmesh.new()
    for ob in parts:
        bm.from_mesh(ob.data)
        bpy.data.objects.remove(ob)
    me = bpy.data.meshes.new("tmp"); bm.to_mesh(me); bm.free()
    tmp = bpy.data.objects.new("tmp", me); B.sc.collection.objects.link(tmp)
    m = tmp.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = 0.3
    m = tmp.modifiers.new("s", "SMOOTH"); m.iterations = 30; m.factor = 0.6
    out = bmesh.new(); out.from_object(tmp, bpy.context.evaluated_depsgraph_get())
    bpy.data.objects.remove(tmp)
    seen, shells = set(), []                     # the remesh can leave flat slivers floating: keep the body only
    for v in out.verts:
        if v not in seen:
            shell, todo = [], [v]; seen.add(v)
            while todo:
                a = todo.pop(); shell.append(a)
                for e in a.link_edges:
                    c = e.other_vert(a)
                    if c not in seen:
                        seen.add(c); todo.append(c)
            shells.append(shell)
    shells.sort(key=len)
    bmesh.ops.delete(out, geom=[v for shell in shells[:-1] for v in shell], context="VERTS")
    return finish(out, "pelvis", colour, to, hull)

def pelvis():
    global PINCH
    # (width, depth): narrow waist, hollow lower back, hips swelling out behind, as on the doll's side photos
    # level rings from a table (z, centre y, half-width, half-depth): a swept loft folds over itself on curves this tight
    table = ((52.8, 1.8, 4.0, 3.0), (54.5, 1.8, 10.4, 6.4), (56.5, 2.1, 13.4, 8.5), (59.0, 1.6, 13.0, 7.9), (62.0, 0.8, 11.6, 6.5),
             (65.0, 0.1, 10.0, 5.4), (68.0, -0.2, 8.7, 4.8), (70.0, -0.2, 8.0, 4.65))
    bm = bmesh.new(); rows = []
    for i in range(len(table) - 1):
        for k in range(12 + (i == len(table) - 2)):
            t = k / 12
            p0, p1, p2, p3 = table[max(i - 1, 0)], table[i], table[i + 1], table[min(i + 2, len(table) - 1)]
            z = p1[0] + (p2[0] - p1[0]) * t
            cy, rx, ry = (0.5 * (2 * p1[j] + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t * t
                                 + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t ** 3) for j in (1, 2, 3))
            rows.append([bm.verts.new((math.cos(2 * math.pi * n / 64) * rx, cy + math.sin(2 * math.pi * n / 64) * ry, z)) for n in range(64)])
    for lo, hi in zip(rows, rows[1:]):
        for n in range(64):
            bm.faces.new((lo[n], lo[(n + 1) % 64], hi[(n + 1) % 64], hi[n]))
    bm.faces.new(rows[0]); bm.faces.new(rows[-1])
    parts = [finish(bm, "torso", LEG, "hips", 0)]
    for s in (-1, 1):
        PINCH = s
        parts.append(loft([(s * 5.5, 1.5, 61.5), (s * 7.0, 2.0, 57.5), (s * 8.0, 1.6, 53.5), (s * 8.7, 0.6, 48.5), (s * 8.85, 0.25, 45.5), (s * 8.95, 0.1, 43.0)],
                          [(3.4, 4.6), (6.3, 8.2), (7.45, 8.3), (6.65, 6.75), (5.5, 5.6), (4.6, 4.7)], LEG, "hips", hull=0, sides=64, steps=12))
    return parts

SEAT = False
melt(pelvis, LEG, "hips", H)
loft([(0, -0.2, 66.0), (0, -0.2, 69.0), (0, -0.1, 72.5), (0, 0, 76), (0, 0, 80)], [(9.0, 4.75), (8.35, 4.75), (7.6, 4.7), (7.8, 5.0), (8.4, 5.4)], coat, "spine", hull=H, sides=48, steps=10)
orb((0, -4.75, 67.2), (0.5, 0.5, 1.0), solid((150, 90, 120)), "spine", hull=0)
loft([(0, 0.3, 74), (0, 0.2, 80), (0, 0.4, 85), (0, 0.5, 88)], [(8.3, 5.5), (8.8, 6.0), (8.2, 5.0), (4.6, 3.8)], knit, "spine", hull=H, sides=48, steps=10)
def chest():
    levels = ((66.0, 7.9, 1.6), (68.5, 8.6, 2.2), (70.0, 9.4, 3.0), (71.4, 11.0, 4.8), (73.2, 12.6, 6.4), (75.6, 13.3, 7.3), (78.2, 12.8, 7.0), (80.6, 11.2, 5.6), (82.6, 9.0, 3.9), (84.2, 6.6, 2.2))
    def hem(x, y):
        if y > 0:                                              # plain lower edge round the back
            return 70.6
        ax = abs(x)
        if ax < 5.8:                                           # the arch over her midriff
            return 67.2 + 5.4 * math.sqrt(1 - (ax / 5.8) ** 2)
        if ax < 8.0:                                           # where the two tails hang from
            return 67.2
        return min(71.6, 67.2 + (ax - 8.0) * 1.5)
    bm = bmesh.new(); rows, cols = [], []
    N, M = 320, 110
    for i in range(M + 1):
        row = []
        for j in range(N):
            a = 2 * math.pi * j / N
            z0 = 70.0
            for _ in range(12):
                w, depth = along(levels, z0)
                z0 = 0.5 * z0 + 0.5 * hem(math.cos(a) * w, math.sin(a))
            z = z0 + (84.2 - z0) * i / M
            w, depth = along(levels, z)
            x, y = math.cos(a) * w, math.sin(a)
            k = min(1.0, max(0.0, (z - 71.5) / 4))
            lobes = 1.0 + k * (0.16 * math.exp(-((abs(x) - 5.8) / 3.4) ** 2) - 0.2 * math.exp(-(x / 2.0) ** 2))   # two soft swells
            shade, up = cable(x + 1.6, z)
            rib = 0.0                                        # the cables are painted: bumps blotched the toon shading
            row.append(bm.verts.new((x, -3.6 + y * (depth * (lobes if y < 0 else 0.45) + rib), z)))
            cols.append((214, 204, 198) if (i < 2 or 3 < i < 6) else shade if y < 0 else KNIT)
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for j in range(N):
            bm.faces.new((a[j], a[(j + 1) % N], b[(j + 1) % N], b[j]))
    inner = [bm.verts.new((v.co.x * 0.7, -1.6, v.co.z)) for v in rows[0]]           # the underside tucks into the body
    cols.extend([KNIT] * N)
    for j in range(N):
        bm.faces.new((inner[j], inner[(j + 1) % N], rows[0][(j + 1) % N], rows[0][j]))
    bm.faces.new(inner); bm.faces.new(rows[-1])
    it = iter(cols)
    global CHEST
    CHEST = BVHTree.FromBMesh(bm)
    finish(bm, "top", lambda p: next(it), "spine", H)
chest()
loft([(0, 0.4, 86.5), (0, 0.3, 89), (0, 0.3, 92.5)], [(4.4, 3.8), (3.2, 3.0), (2.9, 2.8)], solid(KNIT), "neck", hull=H, sides=36)       # turtleneck collar
for z in (87.8, 89.4, 91.0):
    loft([(0, 0.3, z), (0, 0.3, z + 0.35)], [(3.35, 3.2)] * 2, solid(KNIT_DARK), "neck", hull=0, sides=36, steps=2)
loft([(-8.8, -3.4, 84.4), (-5, -7.2, 84.8), (0, -7.0, 84.4), (5, -7.2, 84.8), (8.8, -3.4, 84.4)], [0.7] * 5, solid(BLACK), "spine", hull=0.18, sides=16, steps=10)
block((0, -7.9, 84.5), (3.6, 0.8, 2.0), solid(METAL), "spine", hull=0.2)
block((0, -8.4, 84.5), (2.0, 0.4, 0.9), solid(BLACK), "spine", hull=0)

# cropped glossy jacket, open at the front
gloss = solid(LEATHER)
def jacket():
    """One shell: open down the front along two straight zipper edges, and everywhere outside her chest."""
    Z0, Z1, NZ, NA = 68.4, 89.0, 56, 96
    base = ((68.4, 12.4, 7.4, 1.2), (74, 11.3, 7.3, 1.2), (80, 11.2, 7.2, 1.2), (86, 10.6, 6.2, 1.0), (89, 5.4, 4.6, 0.9))
    TOP, FOOT = Vector((5.4, -3.4, Z1)), Vector((14.6, 0.2, Z0))                       # her left front edge: one straight line
    edge = lambda z: FOOT.lerp(TOP, (z - Z0) / (Z1 - Z0))                              # behind her chest all the way down
    zs = [Z0 + (Z1 - Z0) * i / NZ for i in range(NZ + 1)]
    def radius(a, z):
        for lo, hi in zip(base, base[1:]):
            if z <= hi[0]:
                break
        t = min(1.0, max(0.0, (z - lo[0]) / (hi[0] - lo[0])))
        rx, ry, cy = (lo[j] + (hi[j] - lo[j]) * t for j in (1, 2, 3))
        d = Vector((math.cos(a), math.sin(a), 0)); c = Vector((0, -1.0, z))
        # distance from c to the plain jacket ellipse along d
        ux, uy, ox, oy = d.x / rx, d.y / ry, 0.0, (c.y - cy) / ry
        A, B2, C = ux * ux + uy * uy, 2 * (ox * ux + oy * uy), ox * ox + oy * oy - 1
        r = (-B2 + math.sqrt(max(0.0, B2 * B2 - 4 * A * C))) / (2 * A)
        for dz in (-1.2, -0.6, 0.0, 0.6, 1.2):                                         # the chest, with a margin above and below
            hit = CHEST.ray_cast(c + Vector((0, 0, dz)) + d * 40, -d)[0]
            if hit is not None:
                r = max(r, math.hypot(hit.x, hit.y - c.y) + 0.95)
        return r
    def point(a, z, r):
        return Vector((math.cos(a) * r, -1.0 + math.sin(a) * r, z))
    def chest_reach(a, z):
        c = Vector((0, -1.0, z)); d = Vector((math.cos(a), math.sin(a), 0))
        hit = CHEST.ray_cast(c + d * 40, -d)[0]
        return math.hypot(hit.x, hit.y - c.y) if hit is not None else 0.0
    ends, grid = [], []
    for z in zs:
        e = edge(z)
        a0 = 2 * math.pi + math.atan2(e.y + 1.0, e.x)
        a1 = 5 * math.pi - a0                                                          # round the back to the mirrored edge
        r0 = math.hypot(e.x, e.y + 1.0)
        row = []
        for j in range(NA + 1):
            a = a0 + (a1 - a0) * j / NA
            k = min(1.0, min(a - a0, a1 - a) / math.radians(38)); k = k * k * (3 - 2 * k)
            row.append(max(r0 + (radius(a, z) - r0) * k, chest_reach(a, z) + 0.35 if k > 0.05 else 0.0))
        ends.append(a0); grid.append(row)
    for _ in range(5):                                                                 # ease the folds, leaving the edges ruled straight
        soft = [[grid[i][j] if j in (0, NA) else sum(grid[min(max(i + u, 0), NZ)][min(max(j + v, 0), NA)] for u in (-1, 0, 1) for v in (-1, 0, 1)) / 9
                 for j in range(NA + 1)] for i in range(NZ + 1)]
        grid = [[max(soft[i][j], grid[i][j] - 0.12) for j in range(NA + 1)] for i in range(NZ + 1)]
    bm = bmesh.new()
    layers = []
    for inset in (0.0, 0.55):
        rows = []
        for i, (z, a0) in enumerate(zip(zs, ends)):
            a1 = 5 * math.pi - a0                                   # round the back to the mirrored edge
            rows.append([bm.verts.new(point(a0 + (a1 - a0) * j / NA, z, grid[i][j] - inset)) for j in range(NA + 1)])
        layers.append(rows)
    for rows in layers:
        for i in range(NZ):
            for j in range(NA):
                bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
    out_, in_ = layers
    for i in range(NZ):                                                                # close the two front edges
        for j in (0, NA):
            bm.faces.new((out_[i][j], out_[i + 1][j], in_[i + 1][j], in_[i][j]))
    for j in range(NA):                                                                # and the hem and neck
        for i in (0, NZ):
            bm.faces.new((out_[i][j], out_[i][j + 1], in_[i][j + 1], in_[i][j]))
    edges = [[tuple(v.co) for v in (out_[i][j] for i in range(NZ + 1))] for j in (0, NA)]
    hem = [tuple(out_[0][j].co) for j in range(0, NA + 1, 3)]
    global JACKET
    JACKET = BVHTree.FromBMesh(bm)
    finish(bm, "jacket", gloss, "spine", 0.3)
    for line in edges:                                                                 # zipper tapes, with a metal line
        loft(line[::2], [0.42] * len(line[::2]), solid(LEATHER_HI), "spine", hull=0.18, sides=10, steps=3)
        loft([(x, y - 0.42, z) for x, y, z in line[::2]], [0.13] * len(line[::2]), solid(METAL), "spine", hull=0.0, sides=8, steps=3)
    loft(hem, [0.42] * len(hem), solid(LEATHER_HI), "spine", hull=0.2, sides=10, steps=3)
    return edges

EDGES = jacket()
loft([EDGES[1][-1], (-4.8, 1.4, 90.2), (0, 3.9, 91.2), (4.8, 1.4, 90.2), EDGES[0][-1]], [(0.45, 0.45), (1.0, 0.6), (1.2, 0.65), (1.0, 0.6), (0.45, 0.45)], gloss, "neck", hull=0.3, sides=14, steps=10)     # collar
orb((9.7, -4.1, 83.0), (1.5, 0.5, 1.5), solid((246, 196, 216)), "spine", hull=0.2)        # pin

# ---- fitted knit: laid over the recorded body ------------------------------------------------
BODY = BVHTree.FromPolygons(*REC)
REC = None

def surface(a, z):
    """The point on the body at height z, looking in from angle a (270 degrees = straight ahead)."""
    out = Vector((math.cos(a), math.sin(a), 0))
    centre = Vector((0, 0.5, z))
    hit = BODY.ray_cast(centre + out * 30, -out)[0]
    return (hit if hit is not None else centre + out * 8), out

def clear(point, normal):
    """`point`, or the place further out along `normal` where the body reaches past it."""
    hit = BODY.ray_cast(point + normal * 1.6, -normal, 1.6)[0]
    return hit if hit is not None else point

def band(name, low, high, off, colour_of, N=240, M=28):
    """A closed shell of cloth all the way round between two heights that vary with x."""
    bm = bmesh.new(); grids, cols = [], []
    for layer in (1, 0):
        rows = []
        for i in range(M + 1):
            row = []
            for j in range(N):
                a = 2 * math.pi * j / N
                x = math.cos(a) * 9
                for _ in range(8):
                    lo, hi = low(x, math.sin(a)), high(x, math.sin(a))
                    z = lo + (hi - lo) * i / M
                    point, out = surface(a, z)
                    x = 0.5 * x + 0.5 * point.x
                lift, col = colour_of(point.x, z, i / M)
                row.append(bm.verts.new(clear(point, out) + out * (off + lift if layer else 0.05)))
                cols.append(col)
            rows.append(row)
        grids.append(rows)
    for rows in grids:
        for a, b in zip(rows, rows[1:]):
            for j in range(N):
                bm.faces.new((a[j], a[(j + 1) % N], b[(j + 1) % N], b[j]))
    for i in (0, M):
        for j in range(N):
            bm.faces.new((grids[0][i][j], grids[0][i][(j + 1) % N], grids[1][i][(j + 1) % N], grids[1][i][j]))
    it = iter(cols)
    finish(bm, name, lambda p: next(it), "hips", 0.28)

def waist(x, side):
    return 61.9 + (math.sqrt(x * x + 9.0) - 3.0) * 0.55                    # a soft V, no corners

def leg_line(x, side):
    front = 52.7 + (math.sqrt(x * x + 1.2) - 1.1) * 1.18
    if side > 0:                                                    # a little more cover behind
        front = 53.0 + (math.sqrt(x * x + 6.0) - 2.45) * 1.15
    return min(front, waist(x, side) - 1.3)

def panel_knit(x, z, t):
    c = math.cos(x * 2.4 + 0.2 * math.sin(z * 1.5))
    if t < 0.07:
        return 0.28, (214, 204, 198)                                # ribbed leg edge
    return 0.14 * max(0.0, c), ((214, 204, 198) if c < -0.92 else KNIT)

band("waistband", lambda x, side: waist(x, side) - 1.7, lambda x, side: waist(x, side) + 0.3, 0.8,
     lambda x, z, t: (0.15, (236, 230, 220)) if 0.12 < t < 0.88 else (0.0, (214, 204, 198)), M=8)

# the briefs: front, gusset and back as one welded shell, so there is no seam or step between the legs
def briefs():
    XS = [i * 0.25 for i in range(-20, 21)]                                  # columns cast straight on
    G, NC, NS, M = XS[-1], len(XS) - 1, 40, 24            # beyond G the columns are cast around the hip
    lo_c, hi_c = XS.index(-2.0), XS.index(2.0)            # the columns that carry on underneath
    base, out, faces = [], [], []
    def add(point, normal):
        base.append(point); out.append(normal); return len(base) - 1
    def height(x, side, t):
        lo = leg_line(x, side)
        return lo + (waist(x, side) - 1.2 - lo) * t
    def straight(x, side, t):                             # straight ahead (side -1) or straight from behind (+1)
        z = height(x, side, t)
        def depth(at):
            hit = BODY.ray_cast(Vector((at, 40 * side, z)), Vector((0, -side, 0)))[0]
            return hit.y * side if hit is not None else 0.0
        def span(h):                                      # how far out the hips reach beside the middle
            hits = [BODY.ray_cast(Vector((at, 40 * side, h)), Vector((0, -side, 0)))[0] for at in (-3.6, -2.4, -1.2, 0.0, 1.2, 2.4, 3.6)]
            return max((hit.y * side for hit in hits if hit is not None), default=0.0)
        flat = sum(span(z + d * 0.5) for d in range(-5, 6)) / 11   # flat across, and eased from waist to join
        flat = max(flat, span(z))
        return Vector((x, side * (flat if abs(x) <= 3.6 else max(depth(x), flat - (abs(x) - 3.6) * 0.9)), z))
    def around(a, t):
        x = math.cos(a) * 9
        for _ in range(12):
            z = height(x, math.sin(a), t)
            point, normal = surface(a, z)
            x = 0.5 * x + 0.5 * point.x
        return point, normal
    def angle_at(x, side, t):                             # the looking angle whose hit lies at this x
        lo, hi = 0.0, math.pi / 2
        for _ in range(24):
            mid = (lo + hi) / 2
            a = side * (math.pi / 2 - math.copysign(mid, x))
            if abs(around(a, t)[0].x) < abs(x):
                lo = mid
            else:
                hi = mid
        return side * (math.pi / 2 - math.copysign((lo + hi) / 2, x))
    panels, seam = {}, {}
    for side in (-1, 1):
        rows = []
        for i in range(M + 1):
            t = i / M
            row = []
            for x_end, end in ((-G, side * math.pi), (G, 0.0 if side > 0 else -2 * math.pi)):
                if side < 0:
                    end = -math.pi if x_end < 0 else 0.0
                a0 = angle_at(x_end, side, t)
                part = []
                for j in range(1, NS + 1):
                    a = a0 + (end - a0) * j / NS
                    if j == NS:                            # front and back share the column down each hip
                        key = (i, x_end > 0)
                        if key not in seam:
                            seam[key] = add(*around(end, t))
                        part.append(seam[key])
                    else:
                        part.append(add(*around(a, t)))
                row.append(part)
            centre = [add(straight(x, side, t), Vector((0, side, 0))) for x in XS]
            rows.append(list(reversed(row[0])) + centre + row[1])
        panels[side] = rows
        for a, b in zip(rows, rows[1:]):
            for j in range(len(a) - 1):
                faces.append((a[j], a[j + 1], b[j + 1], b[j]))
    # the gusset runs from the front's lower edge, under her, to the back's
    front, back = panels[-1][0][NS + lo_c:NS + hi_c + 1], panels[1][0][NS + lo_c:NS + hi_c + 1]
    NG = hi_c - lo_c
    K = 36
    rows = [front]
    for k in range(1, K):
        row = []
        for j in range(NG + 1):
            u = XS[lo_c + j] / XS[hi_c]
            f, b = base[front[j]], base[back[j]]
            path = [f, Vector((f.x * 0.9, f.y * 0.62, 52.1)), Vector((f.x * 0.85, 0.4, 51.7)), Vector((b.x * 0.9, b.y * 0.62, 52.3)), b]
            n = len(path) - 1
            i = min(int(k / K * n), n - 1); q = k / K * n - i
            p0, p1, p2, p3 = path[max(i - 1, 0)], path[i], path[i + 1], path[min(i + 2, n)]
            point = 0.5 * ((2 * p1) + (-p0 + p2) * q + (2 * p0 - 5 * p1 + 4 * p2 - p3) * q * q + (-p0 + 3 * p1 - 3 * p2 + p3) * q ** 3)
            row.append(add(point, Vector((0, point.y - 0.4, point.z - 58)).normalized()))
        rows.append(row)
    rows.append(back)
    for a, b in zip(rows, rows[1:]):
        for j in range(NG):
            faces.append((a[j], a[j + 1], b[j + 1], b[j]))
    bm = bmesh.new(); cols = []
    layers = []
    for lift in (0.72, 0.32):
        layer = []
        for point, normal in zip(base, out):
            c = math.cos(point.x * 2.4)
            raised = 0.0                                  # smooth cloth; the knit is painted
            layer.append(bm.verts.new(clear(point, normal) + normal * (lift + raised)))
            cols.append((220, 211, 204) if c < -0.86 else KNIT)
        layers.append(layer)
    edges = {}
    for f in faces:
        for layer in layers:
            try:
                bm.faces.new([layer[i] for i in f])
            except ValueError:                             # a flattened quad under the waistband
                pass
        for a, b in zip(f, f[1:] + f[:1]):
            edges[frozenset((a, b))] = edges.get(frozenset((a, b)), 0) + 1
    for edge_, used in edges.items():
        if used == 1:
            a, b = tuple(edge_)
            bm.faces.new((layers[0][a], layers[0][b], layers[1][b], layers[1][a]))
    outline = {}                                           # the two leg openings, as smooth piped edges
    for sign, col, pick in ((-1, 0, slice(0, NS + lo_c + 1)), (1, NG, slice(NS + hi_c, None))):
        front_run = panels[-1][0][pick]
        back_run = panels[1][0][pick]
        if sign > 0:                                       # order each opening: front hip, down, under, up to back hip
            front_run = front_run[::-1]
        else:
            back_run = back_run[::-1]                      # the back's left columns start at the hip
        run = front_run + [r[col] for r in rows[1:-1]] + back_run
        outline[sign] = [clear(base[i], out[i]) + out[i] * 0.45 for i in run]
    it = iter(cols)
    finish(bm, "briefs", lambda p: next(it), "hips", 0.26)
    return outline

panel_edges = briefs()
for run in panel_edges.values():
    run = [q for q in run if q.z < waist(q.x, -1) - 1.5]
    keep = [run[0]]
    for q in run[1:]:
        if (q - keep[-1]).length > 0.9:
            keep.append(q)
    loft(keep, [0.32] * len(keep), solid((236, 230, 220)), "hips", hull=0.17, sides=12, steps=3)

def taut(line):
    """A strap under tension: straight between the places where the leg pushes it out. line = [(z, forward)] from the top."""
    hull = []
    for z, f in line:
        while len(hull) > 1 and (hull[-1][0] - hull[-2][0]) * (f - hull[-2][1]) - (hull[-1][1] - hull[-2][1]) * (z - hull[-2][0]) <= 0:
            hull.pop()
        hull.append((z, f))
    out = []
    for z, _ in line:
        a, b = next((a, b) for a, b in zip(hull, hull[1:]) if a[0] >= z >= b[0])
        out.append((z, a[1] + (b[1] - a[1]) * (a[0] - z) / (a[0] - b[0])))
    return out

def ribbon(pts, half, to, tuck=None):
    """A flat strap through pts, facing forward, with a stitched line along each side."""
    bm = bmesh.new(); rows, cols = [], []
    across_u = [-1.0, -0.82, -0.72, -0.62, 0.0, 0.62, 0.72, 0.82, 1.0]
    for x, y, z in pts:
        def at(u, face):                                  # tuck = (z above which it lies on the skin, z below which it hangs free)
            w = 0.0 if tuck is None else min(1.0, max(0.0, (z - tuck[1]) / (tuck[0] - tuck[1])))
            px = x + u * half
            flat = y + face * 0.22
            if w == 0.0:
                return (px, flat, z)
            skin = on_front(px, z, 0.15)[1] + face * 0.1      # thin and close, so cloth laid over it hides it
            return (px, flat + (skin - flat) * w, z)
        front = [bm.verts.new(at(u, -1)) for u in across_u]
        back = [bm.verts.new(at(u, 1)) for u in reversed(across_u)]
        rows.append(front + back)
        cols.extend([(216, 207, 200) if abs(abs(u) - 0.72) < 0.02 else KNIT for u in across_u + across_u])
    N = len(rows[0])
    for a, b in zip(rows, rows[1:]):
        for j in range(N):
            bm.faces.new((a[j], a[(j + 1) % N], b[(j + 1) % N], b[j]))
    bm.faces.new(rows[0]); bm.faces.new(rows[-1])
    it = iter(cols)
    finish(bm, "strap", lambda p: next(it), to, 0.24)

def on_front(x, z, off):
    hit = BODY.ray_cast(Vector((x, -40, z)), Vector((0, 1, 0)))[0]
    return (x, (hit.y if hit is not None else -5.0) - off, z)

STITCH = lambda p: (222, 214, 206) if math.sin((p.z + p.x * 0.8) * 5.0) < -0.55 else KNIT
for s, n in ((-1, "r"), (1, "l")):
    # the two tails of her top, tucking under the waistband
    loft([(s * 6.8, -4.6, 68.0), (s * 6.6, on_front(s * 6.6, 66, 0.9)[1], 66), on_front(s * 6.3, 63.6, 0.05)], [(1.55, 0.45), (1.2, 0.45), (1.05, 0.4)], knit, "spine", hull=0.25, sides=24, steps=12)
    # a strap down each thigh: pulled tight from under the waistband to the warmer's point
    across = lambda z: s * (6.3 + 2.8 * max(0.0, (54.0 - z) / 23.8))
    top_z = waist(6.3, -1) - 2.6                          # begins hidden, inside the briefs
    edge_z = leg_line(6.3, -1)                            # comes out from under the leg opening
    heights = [top_z + (29.4 - top_z) * i / 40 for i in range(41)]
    line = [(z, -(on_front(across(z), z, 0.62 if z < edge_z - 2.0 else 0.15)[1] if z > 31 else -5.15)) for z in heights]
    pts = [(across(z), -f, z) for z, f in taut(line)]
    ribbon(pts, 1.05, "thigh_" + n, tuck=(edge_z - 1.8, edge_z - 4.5))
    cx, cy = across(51.4), min(pts, key=lambda q: abs(q[2] - 51.4))[1] - 0.5
    half = 1.55
    for a, b in (((-half, 49.6), (half, 49.6)), ((half, 49.6), (half, 53.2)), ((half, 53.2), (-half, 53.2)), ((-half, 53.2), (-half, 49.6)), ((-half, 51.4), (half, 51.4))):
        loft([(cx + a[0], cy, a[1]), (cx + b[0], cy, b[1])], [0.3, 0.3], solid(BLACK), "thigh_" + n, hull=0.15, sides=12, steps=2)

# ---- arms and hands ------------------------------------------------------------------------
for s, n in ((-1, "r"), (1, "l")):
    sh, el, wr = JOINT["shoulder_" + n], JOINT["elbow_" + n], JOINT["wrist_" + n]
    loft([(s * 7.6, 0.8, 85.5), sh.lerp(el, 0.3), sh.lerp(el, 0.7), el], [3.7, 3.9, 3.3, 3.1], gloss, "shoulder_" + n, hull=H, sides=36, steps=14)
    loft([el, el.lerp(wr, 0.45), el.lerp(wr, 0.86)], [3.1, 3.5, 2.5], gloss, "elbow_" + n, hull=H, sides=36, steps=14)
    loft([el.lerp(wr, 0.83), el.lerp(wr, 0.93)], [2.8, 2.7], solid(LEATHER_HI), "elbow_" + n, hull=0.25, sides=36)
    for joint_, from_, to_, at, r, tilt in (("shoulder_", sh, el, 0.82, 3.25, 0.05), ("elbow_", el, wr, 0.14, 3.4, -0.06), ("elbow_", el, wr, 0.62, 3.2, 0.07)):
        mid_ = from_.lerp(to_, at); axis = (to_ - from_).normalized(); lean = Vector((0, 0, tilt * 14))
        loft([mid_ - axis * 0.8 - lean * 0.3, mid_ + lean * 0.2, mid_ + axis * 0.8 + lean * 0.3], [r - 0.5, r + 0.28, r - 0.6], gloss, joint_ + n, hull=0.16, sides=36, steps=6)
    along = (wr - el).normalized()
    across = Vector((-along.z, 0, along.x)).normalized() * s
    Y = Vector((0, 1, 0))                                   # the palm faces back, the knuckles forward
    def at(run, side, deep=0.0):
        return wr + along * run + across * side + Y * deep
    def part(pts, radii, colour=PAW, hull=0.16, sides=16):
        loft([tuple(q) for q in pts], radii, solid(colour), "wrist_" + n, hull=hull, sides=sides, steps=8)
    part([el.lerp(wr, 0.8), at(-0.6, 0), at(0.4, 0)], [(1.7, 1.5), (1.4, 1.15), (1.5, 1.1)], sides=28)      # wrist, up into the sleeve
    part([at(0.0, 0), at(1.4, 0), at(2.7, 0.05), at(3.5, 0.1)], [(1.5, 1.1), (1.85, 1.0), (1.95, 0.8), (1.5, 0.55)], sides=28)
    # four long fingers, slightly spread and curled toward the palm, round at the tips, with small claws
    for off, long, splay in ((-1.42, 3.7, -0.75), (-0.48, 4.4, -0.24), (0.48, 4.3, 0.3), (1.4, 3.4, 0.95)):
        root, knuckle = at(2.8, off), at(3.0 + long * 0.45, off + splay * 0.45, 0.05)
        tip = at(3.0 + long, off + splay, 0.55)
        part([root, knuckle, knuckle.lerp(tip, 0.6), tip], [(0.55, 0.55), (0.48, 0.48), (0.4, 0.4), (0.36, 0.36)])
        orb(tuple(tip), (0.42, 0.42, 0.42), solid(PAW), "wrist_" + n, hull=0.16)
        claw = (tip - knuckle).normalized()
        part([tip + claw * 0.15 - Y * 0.1, tip + claw * 0.95 + Y * 0.12], [(0.2, 0.2), (0.03, 0.03)], CLAW, 0.07, 8)
        orb(tuple(tip + Y * 0.3 - claw * 0.15), (0.3, 0.2, 0.34), solid(PAD), "wrist_" + n, hull=0.06)
    # the thumb, lower and set apart
    root, joint_t, tip = at(0.9, -1.2), at(2.6, -2.55, 0.1), at(3.9, -3.15, 0.45)
    part([root, joint_t, tip], [(0.85, 0.75), (0.55, 0.55), (0.38, 0.38)])
    orb(tuple(tip), (0.44, 0.44, 0.44), solid(PAW), "wrist_" + n, hull=0.16)
    claw = (tip - joint_t).normalized()
    part([tip + claw * 0.2, tip + claw * 1.0], [(0.2, 0.2), (0.03, 0.03)], CLAW, 0.07, 8)
    orb(tuple(tip + Y * 0.32), (0.3, 0.2, 0.34), solid(PAD), "wrist_" + n, hull=0.06)
    # palm pad: one broad lobe under two small ones
    orb(tuple(at(1.7, 0.0, 0.82)), (1.05, 0.5, 0.95), solid(PAD), "wrist_" + n, hull=0.08)
    for side_ in (-0.62, 0.62):
        orb(tuple(at(2.45, side_, 0.72)), (0.6, 0.42, 0.6), solid(PAD), "wrist_" + n, hull=0.0)

# ---- head ----------------------------------------------------------------------------------
def fuse(parts, colour, to, hull, cut=None):
    bm = bmesh.new()
    for ob in parts:
        bm.from_mesh(ob.data)
        bpy.data.objects.remove(ob)
    me = bpy.data.meshes.new("tmp"); bm.to_mesh(me); bm.free()
    tmp = bpy.data.objects.new("tmp", me); bpy.context.scene.collection.objects.link(tmp)
    m = tmp.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = 0.2
    m = tmp.modifiers.new("s", "SMOOTH"); m.iterations = 90; m.factor = 0.6
    if cut:                                          # after the smoothing, so the lips keep a crisp edge
        cm = bpy.data.meshes.new("cut"); cut.to_mesh(cm)
        cutter = bpy.data.objects.new("cut", cm); bpy.context.scene.collection.objects.link(cutter)
        m = tmp.modifiers.new("b", "BOOLEAN"); m.operation = "DIFFERENCE"; m.solver = "EXACT"; m.object = cutter
    out = bmesh.new(); out.from_object(tmp, bpy.context.evaluated_depsgraph_get())
    bpy.data.objects.remove(tmp)
    if cut:
        bpy.data.objects.remove(cutter)
    return finish(out, "head", colour, to, hull)

# shaped to the doll: widest at the eyes, cheeks running in to a small rounded chin, a tapered muzzle with two puffs
parts = [
    loft([(0, -1.6, 91.4), (0, -1.0, 93.0), (0, -0.2, 95.8), (0, 0.2, 98.4), (0, 0.4, 102), (0, 0.5, 105), (0, 0.6, 107)],
         [(2.0, 2.2), (4.6, 4.2), (6.1, 5.7), (6.5, 6.2), (6.4, 6.4), (5.0, 5.2), (1.6, 1.6)], solid(FACE), "neck", hull=0, sides=64, steps=10),
    # traced from the doll's side photo: a swept bridge, a small upturned tip, a short lower jaw set back under it
    loft([(0, -2.6, 95.9), (0, -5.6, 95.0), (0, -7.0, 94.45), (0, -8.0, 94.35), (0, -8.8, 94.55), (0, -9.3, 94.7)],
         [(4.0, 2.2), (2.8, 1.6), (2.15, 1.25), (1.8, 1.2), (1.55, 1.3), (1.1, 1.05)],
         solid(FACE), "neck", hull=0, sides=48, steps=12),                                                # muzzle
    loft([(0, -2.2, 93.2), (0, -4.4, 92.55), (0, -6.0, 92.4), (0, -7.2, 92.6), (0, -7.8, 92.75)],
         [(4.0, 1.8), (3.0, 1.35), (2.4, 1.3), (1.75, 1.1), (1.1, 0.85)],
         solid(FACE), "neck", hull=0, sides=48, steps=12),                                                # chin
]
for s in (-1, 1):
    parts.append(orb((s * 3.1, -3.0, 96.0), (2.7, 2.6, 2.1), solid(FACE), "neck", hull=0))           # cheek, high under the eye
    parts.append(orb((s * 0.6, -7.8, 94.4), (1.1, 1.1, 0.8), solid(FACE), "neck", hull=0))        # muzzle puff
def scalp(p):
    """Hair colour under the hair, so no skin shows between locks at the temples, sides or crown."""
    hairline = 103.6 - 0.17 * p.x * p.x                                     # lower toward the temples
    temple = abs(p.x) > 5.0 and p.z > 104.0
    return HAIR(p) if (p.z > 93.4 and p.y > 1.2) or (p.z > 103.0 and p.y > -4.3 + max(0.0, 105.0 - p.z) * 1.3) or temple or p.z > max(hairline, 102.6) else FACE
LIPS = []
def mouth_cutter():
    """The open smile, seen from the front (x, z), pushed back into the muzzle: deepest in the middle."""
    upper = [(-2.5, 94.15), (-1.8, 93.67), (-1.14, 93.36), (-0.57, 93.35), (0, 93.68), (0.57, 93.35), (1.14, 93.36), (1.8, 93.67), (2.5, 94.15)]
    lower = [(1.8, 93.28), (1.1, 92.82), (0, 92.62), (-1.1, 92.82), (-1.8, 93.28)]
    ring = upper + lower
    LIPS[:] = [upper, [upper[-1]] + lower + [upper[0]]]
    bm = bmesh.new()
    front = [bm.verts.new((x, -12.0, z)) for x, z in ring]
    back = [bm.verts.new((x, -6.3 + 1.3 * (abs(x) / 2.5) ** 2, z)) for x, z in ring]
    for i in range(len(ring)):
        j = (i + 1) % len(ring)
        bm.faces.new((front[i], front[j], back[j], back[i]))
    ends = [bm.faces.new(front), bm.faces.new(list(reversed(back)))]
    bmesh.ops.triangulate(bm, faces=ends)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

MOUTH, TONGUE, TOOTH = (100, 32, 42), (224, 116, 118), (252, 246, 240)
cutter = mouth_cutter()
CUT = BVHTree.FromBMesh(cutter)
in_mouth = lambda p: CUT.find_nearest(p)[3] < 0.03
HEAD = fuse(parts, lambda p: MOUTH if in_mouth(p) else scalp(p), "neck", 0, cut=cutter)
cutter.free()
# the head's outline shell is built by hand, leaving out the mouth: a zero-thickness shell there would flicker through
bm = bmesh.new(); bm.from_mesh(HEAD.data); bm.normal_update()
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().y < -4.0 and CUT.find_nearest(f.calc_center_median())[3] < 0.45], context="FACES")
bm.normal_update()
for v, n in [(v, v.normal.copy()) for v in bm.verts]:
    v.co += n * 0.14
bmesh.ops.reverse_faces(bm, faces=bm.faces)
me = bpy.data.meshes.new("head_ink"); bm.to_mesh(me); bm.free()
me.materials.clear(); me.materials.append(HEAD.data.materials[-1] if len(HEAD.data.materials) > 1 else B.INK)
for f in me.polygons:
    f.material_index = 0
shell = bpy.data.objects.new("head_ink", me); bpy.context.scene.collection.objects.link(shell)
shell.parent = HEAD.parent; shell.matrix_local = HEAD.matrix_local.copy()
SKULL = BVHTree.FromPolygons([v.co.copy() for v in HEAD.data.vertices], [list(f.vertices) for f in HEAD.data.polygons])
for edge, out, thick in zip(LIPS, (0.07, -0.07), (0.1, 0.085)):     # a clean line round each lip
    pts = []
    for (x0, z0), (x1, z1) in zip(edge, edge[1:]):
        for k in range(4):
            x, z = x0 + (x1 - x0) * k / 4, z0 + (z1 - z0) * k / 4
            hit = SKULL.ray_cast(Vector((x, -15.0, z + out)), Vector((0, 1, 0)))[0]
            if hit:
                pts.append((x, hit.y + 0.02, z))
    loft(pts, [(thick, thick)] * len(pts), solid((52, 18, 26)), "neck", hull=0, sides=8, steps=3)
loft([(0, -5.9, 92.95), (0, -6.9, 92.9), (0, -7.7, 92.85), (0, -8.05, 92.8)], [(1.3, 0.3), (1.25, 0.34), (0.9, 0.26), (0.35, 0.14)],
     solid(TONGUE), "neck", hull=0, sides=24, steps=8)                                                    # tongue
for s in (-1, 1):                                                                                          # one tiny fang a side
    loft([(s * 1.2, -7.95, 93.42), (s * 1.19, -8.0, 93.27), (s * 1.18, -8.02, 93.13)], [(0.13, 0.11), (0.08, 0.07), (0.015, 0.015)],
         solid(TOOTH), "neck", hull=0, sides=10, steps=6)
def face(pts, r, colour, hull=0):
    loft(pts, [(v, v) if not isinstance(v, tuple) else v for v in (r if isinstance(r, list) else [r] * len(pts))], solid(colour), "neck", hull=hull, sides=12, steps=8)
# no separate nose: the painted one sits on the muzzle tip, flat like the doll's

def paint_face(ob):
    """Lays vixen_face.png over a head part from the front (see face_paint.py)."""
    uv = ob.data.uv_layers.new(name="face")
    back = JOINT["neck"]
    inside = {i for f in ob.data.polygons if in_mouth(f.center) for i in f.loop_indices}   # no decal inside the mouth
    for loop in ob.data.loops:
        co = ob.data.vertices[loop.vertex_index].co
        w = ob.matrix_world @ co
        front = w.y < -2.5 and loop.index not in inside
        uv.data[loop.index].uv = ((w.x + 15) / 30, (w.z - 82.5) / 30) if front else (0.0, 0.0)
    mat = ob.data.materials[0].copy()
    ob.data.materials[0] = mat
    nt = mat.node_tree
    ramp = next(n for n in nt.nodes if n.type == "VALTORGB").color_ramp.elements
    for e, c in zip(ramp, ((0.80, 0.63, 0.70), (0.94, 0.85, 0.87), (1.0, 1.0, 1.0), (1.01, 1.01, 1.01))):
        e.color = c + (1.0,)
    mix = next(n for n in nt.nodes if n.type == "MIX")
    att = next(n for n in nt.nodes if n.type == "ATTRIBUTE")
    coords = nt.nodes.new("ShaderNodeUVMap"); coords.uv_map = "face"
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.extension = "CLIP"
    tex.image = bpy.data.images.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "vixen_face.png"))
    tex.image.pack()                      # the saved .blend keeps her face wherever it is moved
    over = nt.nodes.new("ShaderNodeMix"); over.data_type = "RGBA"
    nt.links.new(coords.outputs["UV"], tex.inputs["Vector"])
    nt.links.new(tex.outputs["Alpha"], over.inputs["Factor"])
    nt.links.new(att.outputs["Color"], over.inputs["A"])
    nt.links.new(tex.outputs["Color"], over.inputs["B"])
    nt.links.new(over.outputs["Result"], mix.inputs["A"])

bpy.context.view_layer.update()
paint_face(HEAD)

def doll_ears():
    """Cupped ears leaning well out, built slice by slice between their two edges as seen from the front."""
    inner = [(2.7, 101.6), (3.2, 104.9), (4.4, 106.5), (6.3, 107.7), (8.4, 108.6), (10.4, 109.6)]
    outer = [(6.8, 98.6), (8.6, 100.8), (9.8, 103.2), (10.6, 105.7), (10.9, 107.8), (10.45, 109.6)]
    def smooth(pts, t):
        i = min(int(t), len(pts) - 2); t -= i
        p0, p1, p2, p3 = [Vector(pts[max(0, min(len(pts) - 1, i + k))]) for k in (-1, 0, 1, 2)]
        return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3)
    dark = lambda p: grad(p.z, [(101.5, (140, 92, 140)), (105.5, (86, 58, 86)), (110.0, (48, 30, 46))])
    tall = lambda pts: [(x if x < 5.0 else x * 1.05, z if z < 103.0 else 103.0 + (z - 103.0) * 1.42) for x, z in pts]
    inner, outer = tall(inner), tall(outer)
    rim_y = lambda h: -1.7 + 2.0 * h                    # the rim leads, the point ends a little further back
    cup = lambda h: 2.0 * (1.0 - h)                     # how deep the hollow of the ear goes
    spine = lambda h: 6.6 * (1.0 - h ** 1.5)            # how far the back of the ear bulges behind the rim
    for s in (-1, 1):
        def slab(name, rows_n, across, point, colour_of, hull):
            bm = bmesh.new(); rows = []
            for i in range(rows_n + 1):
                t = 5.0 * i / rows_n
                a, b = smooth(inner, t), smooth(outer, t)
                rows.append([bm.verts.new(point(t, a, b, j / across)) for j in range(across)])
            for i in range(rows_n):
                for j in range(across):
                    bm.faces.new((rows[i][j], rows[i][(j + 1) % across], rows[i + 1][(j + 1) % across], rows[i + 1][j]))
            bm.faces.new(rows[0]); bm.faces.new(rows[-1])
            ob = finish(bm, name, dark, "neck", hull)
            att = ob.data.color_attributes["col"].data
            for i in range(rows_n + 1):
                for j in range(across):
                    c = colour_of(5.0 * i / rows_n, j / across)
                    if c:
                        att[i * across + j].color = B.lin(c)
            ob["ear"] = True
            return ob
        def shell(t, a, b, q):
            ang = 2 * math.pi * q
            u = 0.5 - 0.5 * math.cos(ang)               # 0 inner edge .. 1 outer edge
            front = math.sin(ang) >= 0
            xz = a.lerp(b, u)
            h = min(1.0, t / 5.0)
            swell = max(0.0, math.sin(math.pi * u)) ** 0.7
            y = rim_y(h) + swell * (cup(h) if front else spine(h) * min(1.0, 0.25 + t / 1.4)) + (-0.25 if front else 0.25) * (1.0 - 0.7 * h)
            return Vector((s * xz.x, y, xz.y))
        slab("ear", 30, 48, shell, lambda t, q: None, H)
        def lining(lo, hi):
            def point(t, a, b, q):
                ang = 2 * math.pi * q
                k = lo + (hi - lo) * t / 5.0            # this patch covers part of the ear's length
                a2, b2 = smooth(inner, k), smooth(outer, k)
                lo_u, hi_u = 0.16 + 0.26 * (t / 5.0) ** 3, 0.78 - 0.2 * (t / 5.0) ** 3
                u = lo_u + (hi_u - lo_u) * (0.5 - 0.5 * math.cos(ang))
                xz = a2.lerp(b2, u)
                h = min(1.0, k / 5.0)
                y = rim_y(h) + max(0.0, math.sin(math.pi * u)) ** 0.7 * cup(h) - 0.42 - 0.22 * max(0.0, math.sin(ang))
                return Vector((s * xz.x, y, xz.y))
            return point
        ob = slab("ear_in", 24, 24, lining(0.5, 4.2), lambda t, q: None, 0)
        att = ob.data.color_attributes["col"].data
        for i, v in enumerate(ob.data.vertices):
            c = grad(v.co.z, [(103.0, (226, 168, 204)), (107.0, (240, 188, 214)), (109.0, (158, 160, 226)), (111.5, (116, 122, 196))])
            att[i].color = B.lin(c)
        for j, (bx, bz, tx, tz) in enumerate(((5.2, 103.0, 5.8, 106.6), (6.2, 102.6, 7.6, 105.9), (7.0, 102.0, 8.9, 104.5))):
            tuft = loft([(s * bx, -1.5 + j * 0.2, bz), (s * tx, -1.3 + j * 0.25, tz)], [(1.15, 0.4), (0.12, 0.12)], solid((230, 174, 208)), "neck", hull=0, sides=8)
            tuft["ear"] = True

for s in (-1, 1):
    if DOLL:
        continue
    # ears
    loft([(s * 4.6, 1.0, 101.8), (s * 8.7, 1.0, 106.4), (s * 11.1, 1.2, 111.6)], [(4.6, 2.2), (3.6, 1.6), (0.15, 0.15)], EAR, "neck", hull=H, sides=28, steps=10)
    loft([(s * 5.7, -1.5, 103.0), (s * 8.6, -1.0, 106.2), (s * 10.2, 0.1, 109.6)], [(2.9, 0.6), (2.2, 0.45), (0.1, 0.1)], EAR_IN, "neck", hull=0, sides=20, steps=10)
    for j, (dx, dz) in enumerate(((0, 0), (0.9, -1.0), (1.8, -1.8), (2.6, -2.2))):                                                                      # ear tufts
        loft([(s * (5.0 + dx), -2.0, 104.4 + dz), (s * (8.0 + dx * 1.3), -2.2, 107.0 + dz)], [(1.0, 0.45), (0.08, 0.08)], TUFT, "neck", hull=0, sides=8)

# hair
def lock(trace, ys, w, colour=HAIR, hull=0.13, thick=0.34):
    """A tapered blade of hair. trace: points in the sheet's head picture; ys: depth at each; w: half width in its pixels."""
    pts = [((X + 20) / 40 - 15, y, 112.5 - Y / 40) for (X, Y), y in zip(trace, ys)]
    shape = ((0, 0.62), (0.3, 1.0), (0.65, 0.7), (1.0, 0.03))
    radii = []
    for i in range(len(pts)):
        f = i / (len(pts) - 1)
        for (f0, k0), (f1, k1) in zip(shape, shape[1:]):
            if f0 <= f <= f1:
                k = k0 + (k1 - k0) * (f - f0) / (f1 - f0)
        radii.append((w / 40 * k, w / 40 * k * thick + 0.05))
    loft(pts, radii, colour, "neck", hull=hull, sides=20, steps=12, blade=True)

def pair(trace, ys, w, **kw):
    lock(trace, ys, w, **kw)
    lock([(1160 - X, Y) for X, Y in trace], ys, w, **kw)

def strand(pts, widths, colour=HAIR, thick=0.75, hull=0.1, groove=0.45, lift=0.0, steps=14, sides=24, rim=0.0):
    """One sculpted lock of the doll's hair: a grooved, tapering slab lying outward from her head."""
    P = [Vector(p) for p in pts]
    n = len(P); path, wid = [], []
    for i in range(n - 1):
        for k in range(steps):
            t = k / steps
            p0, p1, p2, p3 = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, n - 1)]
            path.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
            wid.append(widths[i] + (widths[i + 1] - widths[i]) * t)
    path.append(P[-1]); wid.append(widths[-1])
    bm = bmesh.new(); rows = []; side = None
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        if side is None:                                # lie flat against her head at the root, then carry that on: no twisting
            out = Vector((p.x, p.y - 1.0, max(0.0, p.z - 101.0) * 1.6)).normalized()
            u = t.cross(out).normalized()
        else:
            u = (side - t * side.dot(t)).normalized()
        side = u
        v = u.cross(t).normalized()
        w = wid[i]; th = thick * min(1.0, 0.25 + w / 1.6)
        ring = []
        for j in range(sides):
            a = 2 * math.pi * j / sides
            cu, sv = math.cos(a), math.sin(a)
            h = th * (1.0 - groove * math.exp(-((cu - 0.12) / 0.17) ** 2) - groove * 0.6 * math.exp(-((cu + 0.5) / 0.14) ** 2)) if sv > 0 else th * 0.6
            ring.append(bm.verts.new(p + u * cu * w + v * (sv * h + lift)))
        rows.append(ring)
    for i in range(len(rows) - 1):
        for j in range(sides):
            bm.faces.new((rows[i][j], rows[i][(j + 1) % sides], rows[i + 1][(j + 1) % sides], rows[i + 1][j]))
    bm.faces.new(rows[0]); bm.faces.new(rows[-1])
    ob = finish(bm, "strand", colour, "neck", hull)
    att = ob.data.color_attributes["col"].data
    for i in range(len(path)):
        for j in range(sides):
            a = 2 * math.pi * j / sides
            cu, sv = math.cos(a), math.sin(a)
            dip = math.exp(-((cu - 0.12) / 0.17) ** 2) + 0.7 * math.exp(-((cu + 0.5) / 0.14) ** 2)
            if sv > 0 and dip > 0.3:
                c = att[i * sides + j].color
                k = 1.0 - 0.3 * min(1.0, dip) * groove / 0.45
                att[i * sides + j].color = (c[0] * k, c[1] * k, c[2] * k, c[3])
            if rim and sv > -0.2 and abs(cu) > 0.8:
                c = att[i * sides + j].color
                att[i * sides + j].color = (c[0] * (1 - rim), c[1] * (1 - rim), c[2] * (1 - rim), c[3])
    ob["hair"] = True
    return ob

def doll_hair():
    BANG = lambda p: grad(p.z, [(96, (208, 92, 184)), (101, (228, 146, 212)), (108, (232, 164, 220))])
    # the cap, and a soft mass behind the neck so no gaps show between the back locks
    orb((0, 2.4, 101.4), (7.0, 6.6, 7.0), HAIR, "neck", hull=0.14)
    orb((0, 0.9, 105.0), (6.2, 6.2, 3.6), HAIR, "neck", hull=0.1)
    loft([(0, 3.2, 103), (0, 3.9, 97), (0, 4.0, 92), (0, 3.6, 88.5)], [(6.4, 4.4), (7.2, 4.8), (6.4, 4.2), (3.0, 2.0)], HAIR, "neck", hull=0.1, sides=32, steps=10)
    def on_cap(d, lift):                                # the outside of the two cap shapes along direction d
        c = Vector((0, 1.5, 101.0)); far = 0.0
        for centre, radii in ((Vector((0, 2.4, 101.4)), (7.0, 6.6, 7.0)), (Vector((0, 0.9, 105.0)), (6.2, 6.2, 3.6))):
            o = Vector([(c[i] - centre[i]) / radii[i] for i in range(3)]); v = Vector([d[i] / radii[i] for i in range(3)])
            a, b, k = v.dot(v), 2 * o.dot(v), o.dot(o) - 1
            if b * b - 4 * a * k > 0:
                far = max(far, (-b + math.sqrt(b * b - 4 * a * k)) / (2 * a))
        return c + d * (far + lift)
    swirl = Vector((0.02, 0.2, 0.98)).normalized()
    for i, az in enumerate((72, 108, 252, 288)):     # 0 = front, where the big middle lock lies
        a = math.radians(az); front = math.cos(a) > 0.4
        el = math.radians((34 if front else 6 if abs(math.sin(a)) > 0.75 else 14) + (i % 2) * 4)
        pts = []
        for u, lift in ((0.04, -0.3), (0.3, 0.1), (0.57, 0.3), (0.82, 0.3), (1.0, -0.05)):
            turn = a + 0.5 * (1.0 - u)
            end = Vector((math.sin(turn) * math.cos(el), -math.cos(turn) * math.cos(el), math.sin(el)))
            pts.append(on_cap(swirl.lerp(end, u).normalized(), lift + 0.18 * (i % 2)))
        wide = 0.62 if abs(math.sin(math.radians(az))) > 0.9 else 1.0
        strand(pts, [w * wide for w in (0.15, 1.6, 2.5, 2.1, 0.06)], thick=0.55, groove=0.4, hull=0.11, rim=0.2)

    # The back, traced from the photo of the doll from behind (40 px a unit, crown at x 640, y 500):
    # smooth locks running down from the crown over two ragged tiers that flick outward.
    def bell(z):
        zs = ((109.0, 1.0), (107.0, 4.6), (104.0, 6.8), (100.0, 7.8), (95.0, 8.2), (90.0, 8.1), (84.0, 7.4))
        for (z0, r0), (z1, r1) in zip(zs, zs[1:]):
            if z >= z1:
                return r0 + (r1 - r0) * max(0.0, z0 - z) / (z0 - z1)
        return zs[-1][1]
    def back(trace, lay, width, **kw):
        pts = []
        for px, py in trace:
            x, z = -(px - 640) / 40, 108.8 - (py - 500) / 40
            r = bell(z)
            pts.append((x, 1.8 + math.sqrt(max(r * r - x * x, (0.4 * r) ** 2)) + lay, z))
        shape = {3: (0.6, 1.0, 0.03), 4: (0.6, 1.0, 0.75, 0.03), 5: (0.3, 0.85, 1.0, 0.65, 0.03)}[len(pts)]
        widths = [width * k for k in shape]
        if lay >= 0:                                    # the upper locks start at the swirl, one unbroken sweep
            end = (Vector(pts[1]) - Vector((0, 1.5, 101.0))).normalized()
            pts = [on_cap(swirl, -0.3), on_cap(swirl.lerp(end, 0.4).normalized(), 0.15 + lay * 0.4)] + [Vector(q) for q in pts[1:]]
            widths = [0.15, width * 0.65] + widths[1:]
        if lay < 0:
            x, y, z = pts[0]
            pts, widths = [(x * 0.62, y * 0.72, z + 4.0)] + pts, [0.05] + widths
        strand(pts, widths, **kw)
    for trace, w in (([(330, 1000), (300, 1130), (230, 1205), (95, 1278)], 1.5), ([(385, 1070), (335, 1220), (265, 1312), (172, 1388)], 1.4),
                     ([(425, 1100), (375, 1290), (318, 1385), (252, 1442)], 1.5), ([(480, 1150), (442, 1340), (405, 1420), (350, 1478)], 1.6),
                     ([(540, 1150), (500, 1340), (505, 1420), (500, 1466)], 1.8), ([(615, 1180), (600, 1330), (620, 1415), (632, 1455)], 1.9),
                     ([(715, 1150), (700, 1320), (718, 1410), (738, 1445)], 1.8), ([(800, 1150), (815, 1290), (850, 1380), (862, 1435)], 1.6),
                     ([(850, 1080), (900, 1250), (940, 1330), (962, 1392)], 1.5), ([(880, 1090), (930, 1220), (992, 1310), (1088, 1345)], 1.4),
                     ([(900, 1040), (952, 1155), (1040, 1220), (1142, 1242)], 1.5)):
        back(trace, -0.5, w, thick=0.65)
    for trace, w, lay in (([(635, 548), (455, 660), (395, 840), (350, 990), (262, 1105)], 2.0, 0.75),
                          ([(645, 548), (868, 660), (920, 850), (985, 980), (1122, 1026)], 1.7, 0.05),
                          ([(640, 548), (520, 690), (462, 900), (480, 1130), (530, 1290)], 1.7, 0.4),
                          ([(640, 548), (590, 700), (545, 950), (560, 1170), (600, 1338)], 2.0, 0.7),
                          ([(640, 548), (665, 720), (668, 960), (660, 1150), (642, 1322)], 1.9, 0.9),
                          ([(642, 548), (725, 700), (758, 950), (740, 1170), (716, 1312)], 1.8, 0.6),
                          ([(648, 548), (800, 690), (840, 900), (870, 1040), (975, 1118)], 1.7, 0.1)):
        back(trace, lay, w)
    for s in (-1, 1):
        x = lambda pts: [(s * px, py, pz) for px, py, pz in pts]
        # the sides, traced from the profile photo (y back, z up); how far out they reach comes from the back photo
        for pts, w in (([(5.6, 0.6, 105.0), (8.8, 4.1, 100.5), (10.4, 6.1, 97.2), (11.6, 9.0, 95.8), (13.0, 11.6, 95.6)], 1.7),
                       ([(6.4, 1.3, 101.0), (8.6, 3.6, 96.5), (9.8, 5.3, 93.8), (10.6, 7.6, 92.6), (11.6, 9.6, 92.0)], 1.3),
                       ([(6.8, 2.1, 98.0), (8.8, 4.6, 92.2), (10.2, 7.4, 89.4), (11.4, 10.2, 87.7), (13.0, 13.2, 87.4)], 2.0),
                       ([(6.2, 3.1, 96.0), (7.8, 4.4, 91.6), (9.4, 6.4, 88.4), (10.4, 8.8, 86.2), (11.8, 11.4, 85.8)], 1.5)):
            px, py, pz = pts[0]
            strand(x([(px * 0.6, py * 0.8, min(pz + 2.5, 105.0))] + pts), [0.05, w * 0.75, w, w * 0.9, w * 0.55, 0.03])
        # down and forward, ahead of the ears
        strand(x([(5.6, 0.6, 104.0), (8.0, 0.6, 99.0), (8.3, 0.3, 95.4), (8.6, -0.4, 93.0), (9.0, -0.8, 92.4)]), [0.6, 1.3, 1.1, 0.7, 0.03], thick=0.6)
        strand(x([(6.0, 1.8, 101.0), (7.8, 2.0, 94.0), (8.4, 0.4, 89.6), (8.8, -1.4, 87.4), (9.8, -3.2, 86.2)]), [0.7, 1.6, 1.4, 0.85, 0.03])
        # the two long locks framing her face: they stay behind the jaw and only come forward at the tips
        strand(x([(3.2, -1.2, 107.6), (7.0, -0.8, 101.6), (7.6, 0.6, 95.0), (7.2, 0.0, 90.6), (7.0, -2.6, 87.2), (8.4, -4.8, 84.6)]), [0.8, 1.6, 1.3, 1.15, 0.8, 0.03])
        strand(x([(5.0, 0.0, 106.6), (7.0, -2.4, 102.6), (7.2, -2.7, 99.0), (6.9, -2.9, 96.0), (6.5, -3.5, 93.8)]), [0.2, 1.7, 1.9, 1.1, 0.03], thick=0.55)
        strand(x([(5.4, 1.6, 104.6), (7.4, -0.5, 100.4), (7.5, -0.9, 96.6), (7.0, -1.9, 93.6), (6.7, -3.2, 91.6)]), [0.2, 1.6, 1.8, 1.0, 0.03], thick=0.55)
        # fringe: a side piece past each eye and a short one over each brow
        strand(x([(0.2, 2.2, 108.5), (1.4, -2.0, 108.4), (4.1, -5.3, 105.6), (5.9, -5.0, 101.8), (6.7, -3.9, 98.2), (6.3, -3.6, 95.0)]), [0.1, 1.5, 2.5, 2.2, 1.2, 0.03], thick=0.6)
    # the big middle lock with its blue streak, falling between the eyes
    mid = [(0.1, 2.4, 108.5), (-0.3, -1.6, 108.4), (-0.5, -5.2, 106.0), (-0.1, -7.4, 102.0), (0.7, -7.7, 99.0), (1.1, -7.6, 97.6)]
    strand(mid, [0.15, 2.0, 3.2, 2.8, 1.5, 0.03], BANG, thick=0.7, groove=0.35, lift=0.6, rim=0.15)
    strand([(x + 0.55, y - 0.12, z) for x, y, z in mid[1:]], [0.05, 0.95, 0.9, 0.5, 0.03], solid(STREAK), thick=0.6, hull=0, groove=0.2, lift=0.9)

if DOLL:
    doll_hair()
    bpy.context.view_layer.update()
    for ob in list(bpy.context.scene.objects):
        if ob.type == "MESH" and ob.parent == NODE["neck"] and not ob.get("ear"):
            M = ob.matrix_world.copy(); back_ = M.inverted()
            for v in ob.data.vertices:
                w = M @ v.co
                if w.y > 3.0:                               # everything under the locks moves with them
                    deep = 0.72 + 0.28 * min(1.0, max(0.0, (96.0 - w.z) / 8.0))     # the low flicks keep their reach
                    w.y = 3.0 + (w.y - 3.0) * deep
                if w.z > 101.0:
                    w.z = 101.0 + (w.z - 101.0) * 0.64
                v.co = back_ @ w
    doll_ears()
else:                                             # the hair as drawn on the 3D sheet
    orb((-0.4, 2.6, 101.2), (7.0, 6.6, 7.0), HAIR, "neck", hull=0.2)
    orb((-0.4, 1.0, 105.2), (6.2, 6.2, 3.6), HAIR, "neck", hull=0.13)
    # back hair and the long pink flicks, spreading out over her shoulders
    lock([(580, 250), (585, 600), (575, 850), (590, 960)], [6.0, 7.0, 6.6, 6.0], 140)
    pair([(400, 450), (340, 640), (290, 800), (190, 900), (55, 935)], [3.0, 1.0, -1.0, -2.0, -2.4], 80)
    pair([(430, 560), (390, 760), (340, 900), (270, 975), (185, 1000)], [2.0, 0.0, -2.6, -3.6, -4.0], 62)
    pair([(470, 620), (450, 800), (420, 920), (380, 980), (322, 1015)], [1.0, -1.0, -3.0, -4.2, -4.6], 48)
    pair([(400, 420), (320, 570), (250, 690), (170, 725), (85, 700)], [2.0, 0.4, -0.6, -1.2, -1.4], 66)
    pair([(390, 520), (330, 700), (250, 800), (150, 812)], [2.6, 0.6, -0.8, -1.4], 56)
    # white flicks at the sides
    pair([(420, 300), (320, 420), (250, 500), (165, 522)], [2.0, -0.6, -1.6, -2.0], 56)
    pair([(410, 380), (330, 500), (270, 570), (190, 592)], [1.6, -1.0, -2.2, -2.4], 46)
    # the long locks framing her face
    pair([(450, 230), (340, 380), (310, 540), (335, 675), (405, 752), (478, 792)], [-1.0, -3.8, -4.8, -5.2, -5.4, -5.0], 48)
    pair([(440, 290), (370, 460), (340, 640), (330, 760), (270, 850)], [0.0, -2.6, -3.6, -4.2, -4.4], 42)
    # bangs
    lock([(540, 175), (425, 275), (350, 395), (322, 510), (336, 605)], [-1.0, -5.4, -6.8, -6.8, -6.4], 50, thick=0.22)
    lock([(560, 185), (492, 300), (480, 420), (500, 510), (538, 600)], [-1.6, -6.0, -7.3, -7.5, -7.2], 26, thick=0.22)
    lock([(610, 180), (740, 265), (825, 385), (850, 495), (836, 595)], [-1.0, -5.4, -6.8, -6.8, -6.4], 48, thick=0.22)
    lock([(600, 195), (670, 310), (696, 420), (680, 510), (646, 590)], [-1.6, -6.0, -7.2, -7.4, -7.2], 24, thick=0.22)
    lock([(550, 175), (536, 310), (560, 440), (610, 560), (642, 668)], [-2.0, -6.6, -7.7, -8.0, -7.8], 34, thick=0.2)        # the long middle strand
    lock([(570, 172), (540, 260), (532, 360), (560, 460), (600, 545)], [-2.6, -7.2, -8.2, -8.5, -8.3], 15, solid(STREAK), hull=0, thick=0.2)
    lock([(565, 180), (600, 290), (600, 390), (580, 470)], [-2.2, -6.4, -7.2, -7.3], 34, thick=0.2)
    # layers round the sides and back of the head, for every view but the front
    for deg, length, w in ((12, 14.0, 2.2), (32, 17.0, 2.8), (55, 18.5, 3.0), (78, 17.0, 3.2), (102, 19.0, 3.2), (125, 17.5, 3.0), (148, 17.0, 2.8), (168, 14.0, 2.2),
                           (22, 11.0, 2.4), (66, 11.5, 3.0), (114, 11.5, 3.0), (158, 11.0, 2.4)):
        c, n = math.cos(math.radians(deg)), math.sin(math.radians(deg))           # 0 = her left, 90 = straight back
        top = 106.5
        path = [(c * 3.0, 2.0 + n * 3.0, top), (c * 6.8, 2.2 + n * 6.4, top - length * 0.28), (c * 7.0, 2.4 + n * 6.6, top - length * 0.6),
                (c * 8.0, 2.4 + n * 6.4, top - length * 0.86), (c * 10.4, 2.4 + n * 7.6, top - length)]
        loft(path, [(w * 0.7, w * 0.55), (w, w * 0.7), (w * 0.95, w * 0.65), (w * 0.6, w * 0.4), (0.08, 0.08)], HAIR, "neck", hull=0.13, sides=20, steps=10)
    # rows of separate pointed locks over the back, each row lying on top of the one below
    for top, length, depth, n, spread, w in ((99.0, 15.0, 9.0, 6, 9.0, 1.7), (103.0, 14.0, 10.0, 7, 9.6, 1.6), (107.2, 12.0, 9.4, 5, 6.4, 1.7)):
        for i in range(n):
            u = i / (n - 1) * 2 - 1                                                   # -1 her right .. 1 her left
            x, y = u * spread * 0.72, depth - abs(u) ** 2 * 4.0
            lean = u * 2.8 + (0.6 if i % 2 else -0.6)
            end = top - length - (i % 2) * 2.0 + abs(u) * 1.5
            loft([(x * 0.35, y - 4.2, top), (x * 0.85, y, top - length * 0.32), (x + lean * 0.4, y + 0.5, top - length * 0.68), (x + lean, y + 1.8, end)],
                 [(w * 0.55, 0.45), (w, 0.8), (w * 0.72, 0.6), (0.04, 0.04)], HAIR, "neck", hull=0.2, sides=16, steps=12)
    # ahoge
    lock([(590, 175), (592, 95), (566, 56), (530, 75), (505, 118)], [-1.0, -1.4, -1.8, -2.0, -2.0], 27, solid(TIP), thick=0.3)

# ---- tail (hidden from the front on her sheet) ---------------------------------------------
# A big brush held straight out behind, as on her sheet: full in the middle, pointed, drooping at the dark tip.
TAIL = [(0, 8.0, 61), (0, 14, 61.8), (0, 21.5, 63.5), (0, 29.5, 66.2), (0, 36.5, 70), (0, 43.5, 73.5)]
TR = [3.0, 7.4, 8.8, 6.9, 3.5, 0.25]
def tail_col(p):
    u = (p.y - 8.0) * 0.941 + (p.z - 61) * 0.338                                     # distance out from the root
    u += 1.2 * math.sin(p.x * 1.5 + p.z * 0.25) + 0.8 * math.sin(p.x * 3.3)          # the colours streak into each other
    return grad(u, [(0, (232, 188, 214)), (12, (242, 212, 230)), (18, (228, 160, 206)), (21.5, (184, 56, 128)), (24.5, (112, 20, 78)), (28, (54, 16, 34)), (40, (40, 14, 26))])
tail_col.skin = True
loft(TAIL, TR, tail_col, "tail", hull=H, sides=64, steps=16)
rng = random.Random(4)
# overlapping locks of fur, shingled flat toward the tip: each follows the tail's surface and only its point lifts
def on_tail(t_, a, lift):
    k = min(int(t_), len(TAIL) - 2); f = t_ - k
    p0, p1 = Vector(TAIL[k]), Vector(TAIL[k + 1])
    right = Vector((1, 0, 0)); up = right.cross((p1 - p0).normalized())
    if up.z < 0: up = -up
    return p0.lerp(p1, f) + (right * math.cos(a) + up.normalized() * math.sin(a)) * (TR[k] + (TR[k + 1] - TR[k]) * f) * lift
for i, t_ in enumerate((0.8, 1.7, 2.6, 3.45)):
    count = (8, 9, 8, 6)[i]
    for j in range(count):
        a = 2 * math.pi * (j + 0.5 * (i % 2)) / count + rng.uniform(-0.1, 0.1)
        run = rng.uniform(1.1, 1.5)
        loft([on_tail(t_, a, 0.8), on_tail(t_ + run * 0.4, a, 0.96), on_tail(t_ + run * 0.75, a, 1.02), on_tail(min(4.95, t_ + run * 1.2), a, 1.3)],
             [(0.1, 0.1), (2.2, 2.2), (1.7, 1.7), (0.06, 0.06)], tail_col, "tail", hull=0.14, sides=14, steps=8)

# ---- renders (the front one is framed exactly like the sheet: 832 x 1216, straight on) ------
sc = B.sc
cam_data = bpy.data.cameras.new("cam"); cam_data.type = "ORTHO"
cam = bpy.data.objects.new("cam", cam_data); sc.collection.objects.link(cam); sc.camera = cam
sc.render.engine = "BLENDER_EEVEE_NEXT"
sc.render.filter_size = 1.0
sc.render.film_transparent = True
sc.render.image_settings.color_mode = "RGBA"
sc.view_settings.view_transform = "Standard"

def shoot(name, yaw, elev, mid, w=832, h=1216, scale=121.6):
    a, e = math.radians(yaw), math.radians(elev)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    cam.location = Vector(mid) + d * 600
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    cam_data.ortho_scale = scale
    sc.eevee.taa_render_samples = 16
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)

tail = [o for o in sc.objects if o.parent == NODE["tail"]]
for o in tail: o.hide_render = True
shoot("front", 0, 0, (-1.6, 0, 55.7))
for o in tail: o.hide_render = False
for name, yaw in (("quarter", 35), ("side", 90), ("back", 180)):
    shoot(name, yaw, 0, (-8, 3, 55.7), 1000, 1216)
for o in tail: o.hide_render = True
shoot("head", 0, 0, (-0.5, 0, 97.5), 1200, 1200, 30)
for name, yaw in (("turn", -40), ("profile", 90), ("rear", 180)):
    shoot("head_" + name, yaw, 4, (0, -1, 100), 1000, 1200, 30)
shoot("head_front", 0, 4, (0, -1, 100), 1000, 1200, 30)
for o in tail: o.hide_render = False
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "vixen.blend"))
print("DONE")
