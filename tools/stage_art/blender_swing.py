"""Swing set as a 3D model, rendered as sprite frames. 1 Blender unit = 1 game pixel.
blender -b --factory-startup -P tools/stage_art/blender_swing.py -- <out_dir> [frames]
Writes frame_00.png ... (4x size, flat toon colours, transparent); blender_swing_pixel.py turns them into sprites."""
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]
FRAMES = int(sys.argv[sys.argv.index("--") + 2]) if len(sys.argv) > sys.argv.index("--") + 2 else 24
W, H, SS = 248, 176, 4                       # sprite size and supersampling
ELEV, YAW = math.radians(30), math.radians(0)
LIGHT = Vector((-0.55, -0.55, 0.63)).normalized()

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

def lin(c):
    return tuple((v / 255 / 12.92 if v / 255 <= 0.04045 else ((v / 255 + 0.055) / 1.055) ** 2.4) for v in c) + (1.0,)

def toon(name, ramp, patch=None, patch_scale=0.09, patch_at=0.6, stretch=(1, 1, 1)):
    """Unlit material that bands N.L into the ramp's colours; `patch` is a second ramp shown where noise is high (rust, grain)."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    dot = nt.nodes.new("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"; dot.inputs[1].default_value = LIGHT
    nt.links.new(geo.outputs["Normal"], dot.inputs[0])
    half = nt.nodes.new("ShaderNodeMath"); half.operation = "MULTIPLY_ADD"; half.inputs[1].default_value = 0.5; half.inputs[2].default_value = 0.5
    nt.links.new(dot.outputs["Value"], half.inputs[0])
    def bands(cols):
        r = nt.nodes.new("ShaderNodeValToRGB"); r.color_ramp.interpolation = "CONSTANT"
        stops = [0.0, 0.44, 0.66, 0.9]
        el = r.color_ramp.elements
        el[0].position, el[1].position = stops[0], stops[1]
        for s in stops[2:len(cols)]:
            el.new(s)
        for e, c in zip(el, cols):
            e.color = lin(c)
        nt.links.new(half.outputs[0], r.inputs[0])
        return r.outputs["Color"]
    col = bands(ramp)
    if patch:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch
        nt.links.new(tc.outputs["Object"], mp.inputs[0])
        nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = patch_scale; nz.inputs["Detail"].default_value = 3
        nt.links.new(mp.outputs[0], nz.inputs["Vector"])
        gt = nt.nodes.new("ShaderNodeMath"); gt.operation = "GREATER_THAN"; gt.inputs[1].default_value = patch_at
        nt.links.new(nz.outputs["Fac"], gt.inputs[0])
        mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"
        nt.links.new(gt.outputs[0], mix.inputs["Factor"])
        nt.links.new(col, mix.inputs["A"]); nt.links.new(bands(patch), mix.inputs["B"])
        col = mix.outputs["Result"]
    em = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(col, em.inputs["Color"]); nt.links.new(em.outputs[0], out.inputs["Surface"])
    return m

def flat(name, c):
    return toon(name, [c, c])

# colours match the hand-drawn kit after its moonlight dim
INK = flat("ink", (18, 11, 24)); INK.use_backface_culling = True
RED = toon("red", [(57, 23, 38), (102, 40, 49), (139, 65, 65), (170, 100, 94)], patch=[(68, 40, 36), (92, 58, 43), (116, 76, 52), (132, 92, 62)], patch_at=0.62)
WOOD = toon("wood", [(52, 34, 38), (88, 63, 56), (123, 93, 74), (151, 122, 96)], patch=[(40, 28, 34), (70, 48, 46), (102, 74, 60), (128, 100, 80)], patch_scale=0.16, patch_at=0.56, stretch=(0.3, 2.2, 2.2))
STEEL = toon("steel", [(40, 42, 62), (76, 84, 110), (114, 124, 150), (164, 176, 200)])
STONE = toon("stone", [(48, 48, 68), (76, 78, 98), (108, 110, 132), (134, 138, 160)])

root = bpy.data.objects.new("root", None); sc.collection.objects.link(root)
root.rotation_euler.z = YAW

def add(mesh_name, bm, mat, parent, matrix, hull=0.0, smooth=True):
    me = bpy.data.meshes.new(mesh_name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(mesh_name, me); sc.collection.objects.link(ob)
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = smooth
    ob.parent = parent; ob.matrix_local = matrix
    if hull:                                   # outline: a slightly larger, inside-out black shell
        me.materials.append(INK)
        s = ob.modifiers.new("hull", "SOLIDIFY")
        s.thickness, s.offset, s.use_flip_normals, s.material_offset, s.use_even_offset = hull, 1.0, True, 1, True
    return ob

def tube(a, b, r, mat=RED, parent=root, hull=1.3):
    a, b = Vector(a), Vector(b)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=r, radius2=r, depth=(b - a).length)
    m = Matrix.Translation((a + b) / 2) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4()
    return add("tube", bm, mat, parent, m, hull, smooth=True)

def ball(p, r, mat=RED, parent=root, hull=1.3):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r)
    return add("ball", bm, mat, parent, Matrix.Translation(p), hull)

def box(c, size, mat, parent=root, rot=None, hull=1.3, bevel=1.0):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect="EDGES")
    m = Matrix.Translation(c) @ (rot.to_matrix().to_4x4() if rot else Matrix())
    return add("box", bm, mat, parent, m, hull, smooth=False)

def chain(a, b, parent):
    """Real interlocked links, every other one turned a quarter."""
    a, b = Vector(a), Vector(b)
    n = max(1, int((b - a).length / 4.4))
    q = (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4()
    for i in range(n + 1):
        p = a.lerp(b, i / n)
        bm = bmesh.new()
        maj, mnr, U, V = 2.2, 0.62, 12, 6
        vs = [[bm.verts.new(((maj + mnr * math.cos(v)) * math.cos(u), mnr * math.sin(v), (maj + mnr * math.cos(v)) * math.sin(u) * 1.35))
               for v in [2 * math.pi * j / V for j in range(V)]] for u in [2 * math.pi * k / U for k in range(U)]]
        for k in range(U):
            for j in range(V):
                bm.faces.new((vs[k][j], vs[(k + 1) % U][j], vs[(k + 1) % U][(j + 1) % V], vs[k][(j + 1) % V]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        turn = Matrix.Rotation(math.radians(35 if i % 2 == 0 else 115), 4, "Z")
        add("link", bm, STEEL, parent, Matrix.Translation(p) @ q @ turn, 0.0)

HW, TOP, D = 82, 134, 32                       # half width, beam height, how far the legs splay front and back
tube((-HW - 10, 0, TOP), (HW + 10, 0, TOP), 5.2)
for x in (-HW, HW):
    for y in (-D, D):
        fx = x + (20 if y > 0 else -20)
        tube((x, 0, TOP), (fx, y, 3), 4.6)
        box((fx, y, 2), (15, 13, 5), STONE, bevel=2.0)
    k = 0.58
    tube((x - 20 * k, -D * k, TOP * (1 - k)), (x + 20 * k, D * k, TOP * (1 - k)), 2.6)
    ball((x, 0, TOP), 7.4)
    ball((x, -7.2, TOP), 1.7, STEEL, hull=0.5)
for x in (-56, -24, 14, 46):
    box((x, 0, TOP), (7, 13, 13), STEEL, bevel=2.0, hull=1.0)

def hanger(x):
    e = bpy.data.objects.new("hanger", None); sc.collection.objects.link(e)
    e.parent = root; e.location = (x, 0, TOP - 6)
    return e

# whole seat
good = hanger(-40)
for dx in (-16, 16):
    chain((dx, 0, 0), (dx, 0, -86), good)
box((0, 0, -92), (44, 17, 6), WOOD, good, bevel=1.5)
for dx in (-16, 16):
    ball((dx, -6, -88.6), 1.8, STEEL, good, 0.6)
# snapped seat: hangs from one chain, the other chain dangles
bad = hanger(14)
chain((0, 0, 0), (2, 0, -72), bad)
tilt = Matrix.Rotation(math.radians(47), 4, "Y").to_euler()
box((14, 0, -90), (42, 16, 6), WOOD, bad, rot=tilt, bevel=1.5)
ball((2.5, -6, -75), 1.8, STEEL, bad, 0.6)
loose = hanger(46)
chain((0, 0, 0), (0, 0, -40), loose)

cam_data = bpy.data.cameras.new("cam"); cam_data.type = "ORTHO"; cam_data.ortho_scale = W
cam = bpy.data.objects.new("cam", cam_data); sc.collection.objects.link(cam)
aim = Vector((0, 0, TOP * 0.5 + 2))
back = Vector((0, -math.cos(ELEV), math.sin(ELEV)))
cam.location = aim + back * 600
cam.rotation_euler = (-back).to_track_quat("-Z", "Y").to_euler()
sc.camera = cam
sc.render.engine = "BLENDER_EEVEE_NEXT"
sc.eevee.taa_render_samples = 1
sc.render.filter_size = 0.01
sc.render.resolution_x, sc.render.resolution_y = W * SS, H * SS
sc.render.film_transparent = True
sc.render.image_settings.color_mode = "RGBA"
sc.view_settings.view_transform = "Standard"

for f in range(FRAMES):
    ph = math.sin(2 * math.pi * f / FRAMES)
    good.rotation_euler.x = math.radians(3.0) * ph
    bad.rotation_euler.y = math.radians(1.5) * math.sin(2 * math.pi * f / FRAMES + 1.2)
    loose.rotation_euler.y = math.radians(2.5) * math.sin(2 * math.pi * f / FRAMES + 2.4)
    sc.render.filepath = os.path.join(OUT, "frame_%02d.png" % f)
    bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "swing.blend"))
print("DONE")
