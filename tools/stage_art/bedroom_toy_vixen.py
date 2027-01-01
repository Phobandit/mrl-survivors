"""Turns the dressed Vixen model into a low-poly collectible: one mesh, one small texture.
blender -b --factory-startup -P tools/stage_art/bedroom_toy_vixen.py -- blend/vixen_full.blend out.blend [tris]
Saves an object "toy_vixen", 1 unit tall, feet on the origin, facing -y. The source file is only read."""
import bpy, sys
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = args[0], args[1]
TRIS = int(args[2]) if len(args) > 2 else 7000
bpy.ops.wm.open_mainfile(filepath=SRC)
sc = bpy.context.scene


def flat(mat):
    """Re-wire a toon material to show its plain paint (no shading bands), ready for baking."""
    nt = mat.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    emit = nt.nodes.new("ShaderNodeEmission")
    col = nt.nodes.new("ShaderNodeAttribute")
    col.attribute_name = "col"
    paint = col.outputs["Color"]
    tex = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None)
    if tex:
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        nt.links.new(tex.outputs["Alpha"], mix.inputs["Factor"])
        nt.links.new(paint, mix.inputs[6])
        nt.links.new(tex.outputs["Color"], mix.inputs[7])
        paint = mix.outputs[2]
    nt.links.new(paint, emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])


# strip the outline shells, then freeze every visible part into plain meshes
parts = []
for o in list(sc.objects):
    if o.type != "MESH" or o.hide_render:
        continue
    for m in list(o.modifiers):
        if m.type == "SOLIDIFY" and m.use_flip_normals:
            o.modifiers.remove(m)
dg = bpy.context.evaluated_depsgraph_get()
for o in list(sc.objects):
    if o.type != "MESH" or o.hide_render:
        continue
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    n = bpy.data.objects.new("part", me)
    n.matrix_world = o.matrix_world.copy()
    sc.collection.objects.link(n)
    parts.append(n)
for m in bpy.data.materials:
    if m.node_tree and m.name != "ink":
        flat(m)
for o in list(sc.objects):
    if o not in parts:
        bpy.data.objects.remove(o)


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    objs[0].name = name
    return objs[0]


high = join(parts, "high")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
low = high.copy()
low.data = high.data.copy()
low.name = "toy_vixen"
sc.collection.objects.link(low)
bpy.ops.object.select_all(action="DESELECT")
low.select_set(True)
bpy.context.view_layer.objects.active = low
low.data.calc_loop_triangles()
dec = low.modifiers.new("d", "DECIMATE")
dec.ratio = TRIS / len(low.data.loop_triangles)
bpy.ops.object.modifier_apply(modifier="d")
while low.data.uv_layers:
    low.data.uv_layers.remove(low.data.uv_layers[0])
low.data.uv_layers.new(name="UVMap")
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004)
bpy.ops.object.mode_set(mode="OBJECT")

img = bpy.data.images.new("toy_vixen_tex", 512, 512, alpha=True)
m = bpy.data.materials.new("toy_vixen")
m.use_nodes = True
target = m.node_tree.nodes.new("ShaderNodeTexImage")
target.image, target.interpolation = img, "Closest"
m.node_tree.nodes.active = target
low.data.materials.clear()
low.data.materials.append(m)
for p in low.data.polygons:
    p.material_index = 0
    p.use_smooth = False

sc.render.engine = "CYCLES"
sc.cycles.samples = 4
bk = sc.render.bake
bk.use_selected_to_active, bk.cage_extrusion, bk.max_ray_distance, bk.margin = True, 0.5, 2.0, 4
bpy.ops.object.select_all(action="DESELECT")
high.select_set(True)
low.select_set(True)
bpy.context.view_layer.objects.active = low
bpy.ops.object.bake(type="EMIT")
img.pack()
b = m.node_tree.nodes["Principled BSDF"]
b.inputs["Roughness"].default_value = 1.0
b.inputs["Specular IOR Level"].default_value = 0.1
m.node_tree.links.new(target.outputs["Color"], b.inputs["Base Color"])
m.node_tree.links.new(target.outputs["Color"], b.inputs["Emission Color"])
b.inputs["Emission Strength"].default_value = 0.35

bpy.data.objects.remove(high)
zs = [v.co.z for v in low.data.vertices]
k = 1.0 / (max(zs) - min(zs))
feet = [v.co for v in low.data.vertices if v.co.z < min(zs) + 3]
mid = sum(feet, Vector()) / len(feet)
low.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation((-mid.x, -mid.y, -min(zs))))
low.data.calc_loop_triangles()
print("TOY tris", len(low.data.loop_triangles))
bpy.data.libraries.write(OUT, {low}, fake_user=True)
