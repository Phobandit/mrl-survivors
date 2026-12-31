"""Shared helpers for the park models. 1 Blender unit = 1 game pixel; camera straight on, 30 degrees down."""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

ELEV = math.radians(30)
LIGHT = Vector((-0.55, -0.55, 0.63)).normalized()
SS = 4
sc = None
root = None

def reset():
    global sc, root, INK, RED, WOOD, STEEL, STONE
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    root = bpy.data.objects.new("root", None); sc.collection.objects.link(root)
    INK = flat("ink", (18, 11, 24)); INK.use_backface_culling = True
    RED = toon("red", [(57, 23, 38), (102, 40, 49), (139, 65, 65), (170, 100, 94)], patch=[(68, 40, 36), (92, 58, 43), (116, 76, 52), (132, 92, 62)], patch_at=0.62)
    WOOD = toon("wood", [(52, 34, 38), (88, 63, 56), (123, 93, 74), (151, 122, 96)], patch=[(40, 28, 34), (70, 48, 46), (102, 74, 60), (128, 100, 80)], patch_scale=0.16, patch_at=0.56, stretch=(0.3, 2.2, 2.2))
    STEEL = toon("steel", [(40, 42, 62), (76, 84, 110), (114, 124, 150), (164, 176, 200)])
    STONE = toon("stone", [(48, 48, 68), (76, 78, 98), (108, 110, 132), (134, 138, 160)])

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

def empty(loc=(0, 0, 0), parent=None):
    e = bpy.data.objects.new("pivot", None); sc.collection.objects.link(e)
    e.parent = parent or root; e.location = loc
    return e

def quad(pts, mat, parent=None, hull=0.0):
    bm = bmesh.new()
    bm.faces.new([bm.verts.new(p) for p in pts])
    return add("quad", bm, mat, parent, Matrix(), hull, smooth=False)

def ring(center, major, minor, mat, parent=None, hull=1.0, arc=(0, 360), seg=48):
    """A torus (or part of one) standing in the XZ plane, built from short tubes."""
    cx, cy, cz = center
    n = max(2, int(seg * (arc[1] - arc[0]) / 360))
    full = arc[1] - arc[0] >= 360
    pts = [(cx + major * math.cos(math.radians(arc[0] + (arc[1] - arc[0]) * i / n)), cy,
            cz + major * math.sin(math.radians(arc[0] + (arc[1] - arc[0]) * i / n))) for i in range(n if full else n + 1)]
    return sweep(pts, minor, mat, parent, hull, closed=full)

def sweep(points, radius, mat, parent=None, hull=1.0, sides=12, closed=False):
    """One smooth tube along a path (no seams between segments)."""
    pts = [Vector(p) for p in points]
    n = len(pts)
    bm = bmesh.new(); rows = []
    for i, p in enumerate(pts):
        a = pts[(i - 1) % n] if (closed or i > 0) else p
        b = pts[(i + 1) % n] if (closed or i < n - 1) else p
        t = (b - a).normalized()
        u = t.orthogonal() if i == 0 else (prev_u - t * prev_u.dot(t))
        u.normalize(); prev_u = u.copy(); v = t.cross(u)
        rows.append([bm.verts.new(p + (u * math.cos(2 * math.pi * k / sides) + v * math.sin(2 * math.pi * k / sides)) * radius) for k in range(sides)])
    for i in range(n if closed else n - 1):
        r0, r1 = rows[i], rows[(i + 1) % n]
        for k in range(sides):
            bm.faces.new((r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]))
    if not closed:
        bm.faces.new(rows[0]); bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return add("sweep", bm, mat, parent, Matrix(), hull)

def render(out, name, width, height, frames=1, update=None, below=14):
    cam_data = bpy.data.cameras.new("cam"); cam_data.type = "ORTHO"; cam_data.ortho_scale = max(width, height)
    cam = bpy.data.objects.new("cam", cam_data); sc.collection.objects.link(cam)
    back = Vector((0, -math.cos(ELEV), math.sin(ELEV)))
    cam.location = Vector((0, 0, height * 0.5 / math.cos(ELEV) - below)) + back * 900
    cam.rotation_euler = (-back).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.eevee.taa_render_samples = 1
    sc.render.filter_size = 0.01
    sc.render.resolution_x, sc.render.resolution_y = width * SS, height * SS
    sc.render.film_transparent = True
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    for f in range(frames):
        if update:
            update(f / frames)
        sc.render.filepath = os.path.join(out, "%s_%02d.png" % (name, f))
        bpy.ops.render.render(write_still=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, name + ".blend"))

def add(mesh_name, bm, mat, parent, matrix, hull=0.0, smooth=True):
    me = bpy.data.meshes.new(mesh_name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(mesh_name, me); sc.collection.objects.link(ob)
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = smooth
    ob.parent = parent or root; ob.matrix_local = matrix
    if hull:                                   # outline: a slightly larger, inside-out black shell
        me.materials.append(INK)
        s = ob.modifiers.new("hull", "SOLIDIFY")
        s.thickness, s.offset, s.use_flip_normals, s.material_offset, s.use_even_offset = hull, 1.0, True, 1, True
    return ob

def tube(a, b, r, mat=None, parent=None, hull=1.0):
    mat = mat or RED
    a, b = Vector(a), Vector(b)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=r, radius2=r, depth=(b - a).length)
    m = Matrix.Translation((a + b) / 2) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4()
    return add("tube", bm, mat, parent, m, hull, smooth=True)

def ball(p, r, mat=None, parent=None, hull=1.0):
    mat = mat or RED
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r)
    return add("ball", bm, mat, parent, Matrix.Translation(p), hull)

def box(c, size, mat, parent=None, rot=None, hull=1.0, bevel=1.0):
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

