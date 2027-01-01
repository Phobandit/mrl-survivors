"""The between-runs bedroom: battlestation, a glass cabinet holding every toy, and the bed, in an anime
fan's room (notes in bedroom_notes.md). Toys are built from GameData.RELICS; wall art comes from bedroom_posters.py.
Units are metres, +y is into the wall.
blender -b --factory-startup -P tools/stage_art/bedroom_blockout.py -- <out_dir> [save.blend] [peri|fida] [cold|sodium|toxic]
("peri" is the dark dystopian look; the last word picks its light.)"""
import bpy, sys, math, random, os, re, json
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]
STYLE = args[2] if len(args) > 2 else ""
LOW = bool(STYLE)
MOOD = args[3] if len(args) > 3 else "cold"
GRIM = STYLE == "peri"
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
R = random.Random(7)
MATS = {}


def mat(name, rgb, rough=0.65, glow=0.0, alpha=1.0, metal=0.0):
    if name not in MATS:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        col = [(c / 255.0) ** 2.2 for c in rgb] + [1.0]
        b.inputs["Base Color"].default_value = col
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        if glow:
            b.inputs["Emission Color"].default_value = col
            b.inputs["Emission Strength"].default_value = glow
        if alpha < 1.0:
            b.inputs["Alpha"].default_value = alpha
            m.surface_render_method = "BLENDED"
        MATS[name] = m
    return MATS[name]


def obj(mesh_op, loc, m, scale=(1, 1, 1), rot=(0, 0, 0), bevel=0.0, **kw):
    if LOW:
        bevel = 0.0
        if "major_radius" in kw:
            kw.update(major_segments=10, minor_segments=4)
        elif "radius1" in kw:
            kw["vertices"] = 7
    mesh_op(location=loc, rotation=rot, **kw)
    o = bpy.context.object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(m)
    if bevel:
        b = o.modifiers.new("bevel", "BEVEL")
        b.width, b.segments = bevel, 2
    return o


def box(x, y, z, w, d, h, m, rot=(0, 0, 0), bevel=0.006):
    return obj(bpy.ops.mesh.primitive_cube_add, (x, y, z), m, (w, d, h), rot, bevel, size=1)


def cyl(x, y, z, r, h, m, rot=(0, 0, 0), bevel=0.004):
    return obj(bpy.ops.mesh.primitive_cylinder_add, (x, y, z), m, rot=rot, bevel=bevel, radius=r, depth=h, vertices=8 if LOW else 24)


def ball(x, y, z, r, m, scale=(1, 1, 1)):
    o = obj(bpy.ops.mesh.primitive_uv_sphere_add, (x, y, z), m, scale, radius=r, segments=8 if LOW else 20, ring_count=5 if LOW else 10)
    if not LOW:
        bpy.ops.object.shade_smooth()
    return o


def light(kind, loc, rgb, power, size=0.3, rot=(0, 0, 0)):
    l = bpy.data.lights.new("l", kind)
    l.energy, l.color = power, [(c / 255.0) ** 2.2 for c in rgb]
    if kind == "AREA":
        l.size = size
    else:
        l.shadow_soft_size = size
    o = bpy.data.objects.new("l", l)
    o.location, o.rotation_euler = loc, rot
    sc.collection.objects.link(o)


wall = mat("wall", (62, 56, 76))
side = mat("side", (52, 46, 66))
black = mat("black", (26, 24, 34), 0.35)
frame = mat("frame", (34, 30, 44), 0.3, metal=0.4)
desk = mat("desk", (150, 112, 86), 0.5)
white = mat("white", (226, 222, 232), 0.5)
glass = mat("glass", (170, 210, 235), 0.05, alpha=0.10)
purple = mat("led_purple", (170, 90, 255), glow=4.0)
cyan = mat("led_cyan", (70, 220, 255), glow=3.0)
pink = mat("led_pink", (255, 80, 180), glow=3.0)
warm = mat("led_warm", (255, 196, 120), glow=3.0)
BRIGHT = [(236, 78, 140), (70, 190, 235), (255, 186, 60), (130, 214, 120), (170, 110, 240), (240, 90, 70), (236, 232, 244)]


def bright(i=None):
    c = BRIGHT[R.randrange(len(BRIGHT)) if i is None else i % len(BRIGHT)]
    return mat("c%d%d%d" % c, c, 0.5)


HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "bedroom_art")


def picture(name, glow):
    if GRIM and os.path.exists(os.path.join(ART, "d_" + name + ".png")):
        name = "d_" + name
    key = "img_%s_%s" % (name, glow)
    if key not in MATS:
        m = bpy.data.materials.new(key)
        m.use_nodes = True
        nt = m.node_tree
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(os.path.join(ART, name + ".png"), check_existing=True)
        b = nt.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value = 0.75
        nt.links.new(tex.outputs["Color"], b.inputs["Base Color"])
        nt.links.new(tex.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = glow
        MATS[key] = m
    return MATS[key]


def art(name, x, y, z, w, h, face="front", glow=0.28, turn=0.0):
    """A picture on a flat plane, cropped to the plane's shape. face: front, left, right, up, down."""
    rot = {"front": (math.pi / 2, 0, turn), "left": (math.pi / 2, 0, math.pi / 2), "right": (math.pi / 2, 0, -math.pi / 2),
           "up": (0, 0, turn), "down": (math.pi, 0, turn)}[face]
    m = picture(name, glow)
    o = obj(bpy.ops.mesh.primitive_plane_add, (x, y, z), m, (w, h, 1), rot, size=1)
    iw, ih = m.node_tree.nodes["Image Texture"].image.size
    ratio = (w / h) / (iw / ih)
    for d in o.data.uv_layers.active.data:
        if ratio < 1:
            d.uv[0] = 0.5 + (d.uv[0] - 0.5) * ratio
        else:
            d.uv[1] = 0.5 + (d.uv[1] - 0.5) / ratio
    return o


def daki(name, loc, w, length, thick, lean):
    """A puffed body pillow with the print on its upper face, its head end raised by `lean`."""
    nx, ny = 10, 24
    front, back = picture(name, 0.12), mat("daki", (236, 234, 240), 0.95)
    iw, ih = front.node_tree.nodes["Image Texture"].image.size
    ratio = (w / length) / (iw / ih)
    verts, faces, uvs, side = [], [], [], []
    for face, sign in enumerate((1, -1)):
        start = len(verts)
        for j in range(ny + 1):
            v = math.sin((j / ny * 2 - 1) * math.pi / 2)          # rows bunch up at the ends, where it curves
            for i in range(nx + 1):
                u = math.sin((i / nx * 2 - 1) * math.pi / 2)
                puff = max(0.0, (1 - abs(u) ** 2.6) * (1 - abs(v) ** 6)) ** 0.5
                waist = 1 - 0.07 * (1 - v * v) ** 0.5 * u * u * u * u   # the sides draw in between the corners
                verts.append((u * w / 2 * waist * (1 - 0.06 * v ** 8), v * length / 2 * (1 - 0.03 * u ** 8),
                              sign * (thick / 2 * puff + 0.006)))
        for j in range(ny):
            for i in range(nx):
                q = [start + j * (nx + 1) + i + d for d in (0, 1, nx + 2, nx + 1)]
                faces.append(q if sign > 0 else q[::-1])
                side.append(face)
    for j in range(ny + 1):
        for i in range(nx + 1):
            x, y = verts[j * (nx + 1) + i][:2]
            uvs.append((0.5 + x / w * min(ratio, 1), 0.5 + y / length / max(ratio, 1)))
    edge = [i for i in range(nx + 1)] + [j * (nx + 1) + nx for j in range(1, ny + 1)] \
         + [ny * (nx + 1) + i for i in range(nx - 1, -1, -1)] + [j * (nx + 1) for j in range(ny - 1, 0, -1)]
    n = (nx + 1) * (ny + 1)
    for a, c in zip(edge, edge[1:] + edge[:1]):                   # the seam round the edge
        faces.append((a, a + n, c + n, c))
        side.append(1)
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.materials.append(front)
    me.materials.append(back)
    layer = me.uv_layers.new()
    for poly, which in zip(me.polygons, side):
        poly.material_index = which
        poly.use_smooth = True                                    # facets would draw as lines across the print
        for li in poly.loop_indices:
            layer.data[li].uv = uvs[me.loops[li].vertex_index % n]
    o = bpy.data.objects.new(name, me)
    o.location, o.rotation_euler = loc, (lean, 0, 0)
    bpy.context.collection.objects.link(o)
    return o


def load_toys():
    src = open(os.path.join(HERE, "..", "..", "scripts", "autoload", "game_data.gd"), encoding="utf-8").read()
    block = src[src.index("var RELICS := {"):]
    block = block[:block.index("\n}\n")]
    out = []
    for m in re.finditer(r'"rarity": (\d).*?"look": (\{.*?\})\}', block, re.S):
        out.append((int(m.group(1)), json.loads(m.group(2))))
    return out


TOYS = load_toys()
print("TOYS", len(TOYS), [sum(1 for t in TOYS if t[0] == r) for r in range(3)])


def tint(h, glow=0.0):
    h = "ff8ee6" if h == "rainbow" else h
    rgb = tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
    return mat("h%s_%s" % (h, glow), rgb, 0.5, glow)


def cone(x, y, z, r1, r2, h, m, rot=(0, 0, 0)):
    return obj(bpy.ops.mesh.primitive_cone_add, (x, y, z), m, rot=rot, radius1=r1, radius2=r2, depth=h, vertices=20)


def face(x, y, z, r, eyes):
    for sx in (-1, 1):
        ball(x + sx * r * 0.36, y - r * 0.93, z - r * 0.08, r * 0.17, tint(eyes, 0.35), (1, 0.5, 1.25))


def figure(x, y, z, k, look):
    """An anime figure about 0.19*k tall, on a round base."""
    hair, outfit, accent = tint(look["hair"]), tint(look["outfit"]), tint(look["accent"])
    hair2 = tint(look.get("hair2", look["hair"]))
    skin = mat("skin", (250, 214, 196), 0.6)
    extra = look.get("extra", "")
    cyl(x, y, z + 0.006 * k, 0.042 * k, 0.012 * k, black)
    if extra == "golem":
        ball(x, y, z + 0.055 * k, 0.048 * k, outfit)
        ball(x, y, z + 0.115 * k, 0.034 * k, outfit)
        face(x, y, z + 0.115 * k, 0.034 * k, look["eyes"])
        for sx in (-1, 1):
            ball(x + sx * 0.052 * k, y, z + 0.05 * k, 0.018 * k, accent)
        return
    if extra == "naga":
        for i, rr in enumerate((0.036, 0.028)):
            obj(bpy.ops.mesh.primitive_torus_add, (x, y, z + (0.022 + i * 0.022) * k), outfit, major_radius=rr * k, minor_radius=0.014 * k)
    else:
        for sx in (-1, 1):
            cyl(x + sx * 0.012 * k, y, z + 0.034 * k, 0.008 * k, 0.050 * k, skin)
            ball(x + sx * 0.012 * k, y - 0.004 * k, z + 0.015 * k, 0.010 * k, accent, (1, 1.4, 0.8))
    cone(x, y, z + 0.068 * k, 0.038 * k, 0.012 * k, 0.046 * k, outfit)          # skirt or coat hem
    cone(x, y, z + 0.098 * k, 0.013 * k, 0.019 * k, 0.036 * k, outfit)          # body
    obj(bpy.ops.mesh.primitive_torus_add, (x, y, z + 0.084 * k), accent, major_radius=0.015 * k, minor_radius=0.004 * k)
    for sx in (-1, 1):
        cone(x + sx * 0.027 * k, y, z + 0.094 * k, 0.006 * k, 0.007 * k, 0.046 * k, outfit, (0, sx * 0.75, 0))
        ball(x + sx * 0.043 * k, y, z + 0.077 * k, 0.0065 * k, skin)
    hz, r = z + 0.142 * k, 0.029 * k
    ball(x, y, hz, r, skin)
    ball(x, y + r * 0.30, hz + r * 0.18, r * 1.10, hair, (1.05, 0.95, 1.05))
    for i in range(5):                                                          # bangs
        a = (i - 2) * 0.42
        cone(x + math.sin(a) * r * 0.9, y - math.cos(a) * r * 0.82, hz + r * 0.52, r * 0.26, 0.001, r * 0.75, hair, (math.pi, 0, a))
    for sx in (-1, 1):                                                          # side locks
        cone(x + sx * r * 0.98, y - r * 0.15, hz - r * 0.5, 0.001, r * 0.30, r * 1.9, hair2 if sx > 0 else hair)
    face(x, y, hz, r, look["eyes"])
    if extra in ("twintails", "twins"):
        for sx in (-1, 1):
            cone(x + sx * r * 1.55, y, hz - r * 0.7, 0.001, r * 0.55, r * 2.8, hair2 if sx > 0 else hair, (0, -sx * 0.35, 0))
    elif k > 1.2:                                                               # long doll hair
        cone(x, y + r * 0.75, hz - r * 1.4, r * 1.15, r * 0.7, r * 2.6, hair)
    if extra in ("ears_cat", "ears_wolf", "horns"):
        m = accent if extra == "horns" else hair
        for sx in (-1, 1):
            cone(x + sx * r * 0.65, y, hz + r * 1.35, r * 0.34, 0.001, r * (1.1 if extra == "horns" else 0.85), m, (0, sx * 0.35, 0))
    if extra in ("witch_hat", "tricorn", "helmet", "beak_hood"):
        if extra == "witch_hat":
            cyl(x, y, hz + r * 0.95, r * 1.7, r * 0.14, outfit)
            cone(x, y, hz + r * 1.9, r * 0.95, 0.001, r * 2.0, outfit, (0, 0.18, 0))
        elif extra == "tricorn":
            cyl(x, y, hz + r * 1.05, r * 1.45, r * 0.3, black)
            ball(x, y, hz + r * 1.15, r * 0.75, black)
        elif extra == "helmet":
            ball(x, y, hz + r * 0.6, r * 1.15, accent, (1, 1, 0.75))
            ball(x, y - r * 1.05, hz + r * 0.85, r * 0.22, tint("fff4b0", 2.0))
        else:
            ball(x, y + r * 0.2, hz + r * 0.3, r * 1.3, black)
            cone(x, y - r * 1.4, hz - r * 0.15, r * 0.4, 0.001, r * 1.2, accent, (math.pi / 2, 0, 0))
    if extra.startswith("wings"):
        m = tint(look["accent"], 0.6 if extra == "wings_flame" else 0.0)
        for sx in (-1, 1):
            for i in range(3):
                cone(x + sx * (0.036 + i * 0.008) * k, y + 0.022 * k, z + (0.12 - i * 0.022) * k, 0.012 * k, 0.001, 0.055 * k, m, (0, sx * (0.9 + i * 0.4), 0))
    if extra == "cape":
        cone(x, y + 0.018 * k, z + 0.082 * k, 0.040 * k, 0.014 * k, 0.075 * k, accent)
    if extra == "glasses":
        for sx in (-1, 1):
            obj(bpy.ops.mesh.primitive_torus_add, (x + sx * r * 0.38, y - r * 1.02, hz - r * 0.08), black, rot=(math.pi / 2, 0, 0), major_radius=r * 0.27, minor_radius=r * 0.04)
    prop = look.get("prop", "")
    px = x + 0.052 * k
    if prop == "sword":
        box(px, y - 0.01, z + 0.115 * k, 0.007 * k, 0.004 * k, 0.105 * k, mat("steel", (220, 230, 245), 0.2, 0.25), (0, 0.5, 0))
    elif prop in ("shield", "coin", "hourglass", "moon", "buckle"):
        cyl(px, y - 0.014, z + 0.085 * k, 0.018 * k, 0.007 * k, tint("e0b04a"), (math.pi / 2, 0, 0))
    elif prop in ("magnet", "monocle", "lens", "hook"):
        obj(bpy.ops.mesh.primitive_torus_add, (px, y - 0.012, z + 0.095 * k), accent, rot=(math.pi / 2, 0, 0), major_radius=0.016 * k, minor_radius=0.005 * k)
    elif prop in ("heart_wand", "star", "arrow"):
        cyl(px, y - 0.008, z + 0.095 * k, 0.003 * k, 0.075 * k, tint("f2ead8"))
        ball(px, y - 0.008, z + 0.14 * k, 0.012 * k, tint("ff5a8a", 0.8))
    elif prop in ("vial", "censer", "brazier", "chalice", "geode", "bloodstone", "dragon_eye", "tinderbox", "knuckles"):
        ball(px, y - 0.012, z + 0.082 * k, 0.014 * k, tint(look["eyes"], 0.9))


def merch(x, y, z, look):
    """Flat goods and plush: the common tier."""
    hair, outfit, accent = tint(look["hair"]), tint(look["outfit"]), tint(look["accent"])
    skin = mat("skin", (250, 214, 196), 0.6)
    item = look.get("item", "stand")
    cyl(x, y, z + 0.005, 0.036, 0.01, black)
    if item == "plush":
        ball(x, y, z + 0.05, 0.044, outfit, (1, 0.85, 0.95))
        ball(x, y + 0.006, z + 0.092, 0.033, hair)
        ball(x, y - 0.012, z + 0.086, 0.028, skin)
        face(x, y - 0.012, z + 0.086, 0.028, look["eyes"])
        for sx in (-1, 1):
            cone(x + sx * 0.052, y, z + 0.062, 0.02, 0.001, 0.055, accent, (0, sx * 1.2, 0))
        return
    zc = z + 0.068
    if item == "stand":
        box(x, y + 0.006, zc, 0.078, 0.005, 0.115, glass, bevel=0.002)
    else:
        cyl(x, y + 0.004, zc, 0.045, 0.009, accent if item != "badge" else white, (math.pi / 2, 0, 0))
        if item in ("strap", "keychain"):
            obj(bpy.ops.mesh.primitive_torus_add, (x, y, zc + 0.058), mat("ring", (215, 220, 230), 0.2, metal=1.0), rot=(math.pi / 2, 0, 0), major_radius=0.012, minor_radius=0.003)
    ball(x, y - 0.002, zc + 0.012, 0.030, hair, (1.05, 0.2, 1.05))
    ball(x, y - 0.008, zc + 0.006, 0.022, skin, (1, 0.2, 1))
    for sx in (-1, 1):
        ball(x + sx * 0.008, y - 0.013, zc + 0.006, 0.0045, tint(look["eyes"], 0.5), (1, 0.4, 1.3))
    cone(x, y - 0.004, zc - 0.028, 0.026, 0.008, 0.03, outfit)


# --- the shell: back wall, side walls, floor, ceiling
W, H = 3.3, 2.45
LEFT, RIGHT = -1.65, 2.25
MID, SPAN = (LEFT + RIGHT) / 2, RIGHT - LEFT
box(MID, 0.05, H / 2, SPAN, 0.1, H, wall)
box(LEFT - 0.05, -1.3, H / 2, 0.1, 2.8, H, side)
box(RIGHT + 0.05, -1.3, H / 2, 0.1, 2.8, H, side)
box(MID, -1.3, -0.05, SPAN, 2.8, 0.1, mat("floor", (86, 62, 60), 0.6))
box(MID, -1.3, H + 0.05, SPAN, 2.8, 0.1, mat("ceil", (44, 40, 54)))
box(0.05, -1.1, 0.005, 1.9, 1.5, 0.01, mat("rug", (104, 52, 100), 0.95))


# --- posters and wall scrolls, edge to edge
def poster(name, x, z, w, h, tilt=0.0):
    box(x, -0.004, z, w + 0.022, 0.008, h + 0.022, white, (0, tilt, 0), 0.001)
    o = art(name, x, -0.0095, z, w, h)
    o.rotation_euler = (math.pi / 2, tilt, 0)


def scroll(name, side_sign, y, z, w, h):
    x = LEFT + 0.012 if side_sign < 0 else RIGHT - 0.012
    art(name, x, y, z, w, h, "left" if side_sign < 0 else "right")
    for zz in (z + h / 2 + 0.012, z - h / 2 - 0.012):
        cyl(x - side_sign * 0.004, y, zz, 0.012, w + 0.04, black, (math.pi / 2, 0, 0))


for name, x in (("g_iron_vesper", -0.66), ("g_tideglass", -0.23), ("g_ember_court", 0.20), ("g_null_choir", 0.63)):
    poster(name, x, 2.09, 0.40, 0.62)   # the four big ones, over the desk
poster("g_rustwake", 0.99, 1.74, 0.22, 0.34, 0.025)
poster("p_sky", 0.99, 1.36, 0.22, 0.34, -0.02)
poster("p_pilot", 2.09, 2.05, 0.24, 0.36, 0.03)
for i, (name, y) in enumerate((("p_samurai", -0.62), ("p_miko", -1.14), ("p_wolf", -1.66))):
    scroll(name, -1, y, 1.52, 0.44, 1.0)
for i, (name, y) in enumerate((("p_mage", -0.52), ("p_knight", -1.04), ("p_idol", -1.56))):
    scroll(name, 1, y, 1.66, 0.44, 0.86)
art("p_mage", -0.35, -0.75, H - 0.004, 0.62, 0.9, "down")
art("p_sky", RIGHT - 0.55, -0.95, H - 0.004, 0.62, 0.9, "down")

# --- desk and the battlestation
box(0, -0.36, 0.76, 1.72, 0.70, 0.045, desk, bevel=0.012)
for s in (-1, 1):
    box(s * 0.80, -0.36, 0.37, 0.05, 0.60, 0.74, black)
box(0, -0.43, 0.786, 1.15, 0.46, 0.006, mat("mat", (58, 40, 96), 0.9))
art("w_mat", 0, -0.43, 0.7905, 1.13, 0.44, "up", 0.15)


def monitor(x, y, z, w, h, yaw, name):
    box(x, y, z, w, 0.035, h, black, (0, 0, yaw))
    off = Vector((math.sin(yaw) * 0.022, -math.cos(yaw) * 0.022, 0))
    art(name, x + off.x, y + off.y, z, w - 0.028, h - 0.028, glow=1.0, turn=yaw)
    if STYLE == "peri":
        case = mat("casing", (132, 124, 102))
        fwd = Vector((math.sin(yaw), -math.cos(yaw), 0))
        side = Vector((math.cos(yaw), math.sin(yaw), 0))
        for sx in (-1, 1):
            box(*(Vector((x, y, z)) + side * sx * (w / 2) + fwd * 0.02), 0.04, 0.05, h + 0.05, case, (0, 0, yaw))
            box(*(Vector((x, y, z + sx * h / 2)) + fwd * 0.02), w + 0.04, 0.05, 0.04, case, (0, 0, yaw))
        box(*(Vector((x, y, z)) - fwd * 0.07), w * 0.8, 0.12, h * 0.8, case, (0, 0, yaw))


monitor(0, -0.17, 1.14, 0.72, 0.41, 0, "w_wall")
monitor(-0.60, -0.24, 1.10, 0.44, 0.27, math.radians(24), "w_side")
monitor(0.58, -0.25, 1.14, 0.27, 0.46, math.radians(-24), "p_wolf")  # the tall side screen
for i in range(4):
    box(-0.31, -0.197, 1.29 - i * 0.07, 0.036, 0.003, 0.036, bright(i), bevel=0.004)
for x, y in ((0, -0.12), (-0.60, -0.20), (0.58, -0.21)):
    cyl(x, y, 0.86, 0.018, 0.16, frame)
    box(x, y - 0.02, 0.79, 0.17, 0.12, 0.012, frame)
box(-0.06, -0.52, 0.80, 0.42, 0.14, 0.025, black)
for i in range(13):
    for j in range(4):
        box(-0.25 + i * 0.031, -0.565 + j * 0.031, 0.817, 0.024, 0.024, 0.008, (purple if (i + j) % 5 == 0 else frame), bevel=0.002)
ball(0.27, -0.52, 0.805, 0.035, black, (1, 1.5, 0.6))
for s in (-1, 1):  # speakers
    box(s * 0.79, -0.22, 0.91, 0.11, 0.12, 0.24, black, (0, 0, -s * 0.35), 0.015)
    cyl(s * 0.77, -0.29, 0.90, 0.032, 0.01, frame, (math.pi / 2, 0, -s * 0.35))
cyl(-0.46, -0.52, 0.83, 0.042, 0.095, bright(0))  # mug
cyl(0.46, -0.50, 0.93, 0.008, 0.30, frame)        # headphone stand
obj(bpy.ops.mesh.primitive_torus_add, (0.46, -0.50, 1.04), black, rot=(math.pi / 2, 0, 0), major_radius=0.075, minor_radius=0.016)
for s in (-1, 1):
    box(0.46 + s * 0.075, -0.50, 1.00, 0.035, 0.07, 0.09, mat("cup", (236, 78, 140), 0.4), bevel=0.014)
    obj(bpy.ops.mesh.primitive_cone_add, (0.46 + s * 0.05, -0.50, 1.13), mat("ear", (236, 78, 140), 0.4), rot=(0, s * 0.5, 0), radius1=0.03, radius2=0.002, depth=0.055)
box(0.0, -0.06, 0.80, 1.5, 0.015, 0.012, purple, bevel=0)   # bias light behind the desk
light("AREA", (0, -0.05, 0.95), (170, 90, 255), 7.0, 1.2, (math.radians(-90), 0, 0))
light("AREA", (0, -0.34, 1.12), (110, 160, 255), 3.0, 0.6, (math.radians(90), 0, 0))


# --- shelves above the monitors: prize figures and boxed ones
LOOKS = [t[1] for t in TOYS]


def boxed(x, y, z, look):
    box(x, y + 0.025, z + 0.078, 0.088, 0.006, 0.156, tint(look["accent"]), bevel=0.002)
    figure(x, y - 0.004, z, 0.74, look)
    box(x, y - 0.012, z + 0.142, 0.092, 0.07, 0.03, tint(look["outfit"]), bevel=0.002)
    for sx in (-1, 1):
        box(x + sx * 0.045, y - 0.012, z + 0.07, 0.004, 0.07, 0.14, white, bevel=0.001)


for row, (z, x0, x1) in enumerate(((1.50, -0.86, 0.86),)):   # one shelf: the posters have the wall above (156)
    box((x0 + x1) / 2, -0.11, z, x1 - x0, 0.20, 0.028, desk)
    box((x0 + x1) / 2, -0.03, z - 0.02, x1 - x0 - 0.04, 0.012, 0.012, pink if row else cyan, bevel=0)
    light("AREA", ((x0 + x1) / 2, -0.10, z - 0.03), (255, 110, 200) if row else (90, 220, 255), 2.0, 1.4)
    for i in range(15):
        x = x0 + 0.08 + i * (x1 - x0 - 0.16) / 14
        look = LOOKS[(i * 5 + row * 11) % len(LOOKS)]
        if (i + row) % 4 == 2:
            boxed(x, -0.12, z + 0.014, look)
        else:
            figure(x, -0.12 + R.uniform(-0.02, 0.02), z + 0.014, R.uniform(0.85, 1.05), look)


# --- MRL products: the Vixen doll, an acrylic standee and a keychain
def doll_vixen(x, y, z, h):
    path = os.path.join(HERE, "blend", "toy_vixen.blend")   # made by bedroom_toy_vixen.py
    with bpy.data.libraries.load(path) as (src, dst):
        dst.objects = ["toy_vixen"]
    o = dst.objects[0]
    sc.collection.objects.link(o)
    o.location, o.scale = (x, y, z + 0.018), (h, h, h)
    o.data.materials[0].name = "img_toy_vixen"   # "img_" keeps restyle off its UVs
    MATS["img_toy_vixen"] = o.data.materials[0]
    cyl(x, y, z + 0.009, h * 0.17, 0.018, black)


def sprite():
    if "img_vix_sprite" not in MATS:
        m = bpy.data.materials.new("img_vix_sprite")
        m.use_nodes = True
        m.surface_render_method = "DITHERED"
        tex = m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.name, tex.interpolation = "Image Texture", "Closest"
        tex.image = bpy.data.images.load(os.path.join(HERE, "..", "..", "assets", "heroes", "vixen_voss_c.png"))
        b = m.node_tree.nodes["Principled BSDF"]
        for a, c in (("Color", "Base Color"), ("Color", "Emission Color"), ("Alpha", "Alpha")):
            m.node_tree.links.new(tex.outputs[a], b.inputs[c])
        b.inputs["Emission Strength"].default_value = 0.4
        MATS["img_vix_sprite"] = m
    return MATS["img_vix_sprite"]


def printed(x, y, z, h):
    obj(bpy.ops.mesh.primitive_plane_add, (x, y, z), sprite(), (h * 63 / 92, h, 1), (math.pi / 2, 0, 0), size=1)


def standee(x, y, z):
    cyl(x, y, z + 0.006, 0.045, 0.012, black)
    box(x, y + 0.006, z + 0.087, 0.09, 0.004, 0.15, glass, bevel=0.001)
    printed(x, y, z + 0.084, 0.14)


def keychain(x, y, z):
    ring = mat("ring", (215, 220, 230), 0.2, metal=1.0)
    cyl(x, y, z + 0.004, 0.03, 0.008, black)
    box(x, y + 0.012, z + 0.07, 0.004, 0.004, 0.13, frame)                   # little hanger post
    obj(bpy.ops.mesh.primitive_torus_add, (x, y, z + 0.128), ring, rot=(math.pi / 2, 0, 0), major_radius=0.015, minor_radius=0.003)
    box(x, y + 0.004, z + 0.066, 0.066, 0.005, 0.09, white, bevel=0.01)
    printed(x, y, z + 0.066, 0.082)


# --- the glass cabinet: every toy, dolls at the bottom, figures in the middle, merch on top
def cabinet(cx, rows):
    w, d, y = 0.70, 0.36, -0.24
    z = 0.30
    top = z + sum(h for h, _ in rows) + 0.03
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(cx + sx * w / 2, y + sy * d / 2, top / 2, 0.026, 0.026, top, frame)
    box(cx, y - 0.005, 0.15, w + 0.02, d + 0.02, 0.28, black, bevel=0.012)
    box(cx, y - d / 2 - 0.022, 0.15, w - 0.06, 0.012, 0.20, frame)
    box(cx, y - d / 2 - 0.032, 0.15, 0.14, 0.012, 0.018, white)
    box(cx, y, top, w + 0.03, d + 0.03, 0.05, frame)
    box(cx, y + d / 2 - 0.006, top / 2, w, 0.006, top, mat("back", (74, 66, 104), 0.3))
    for s in (-1, 1):
        box(cx + s * w / 2, y, top / 2, 0.004, d, top, glass, bevel=0)
    for h, toys in rows:
        box(cx, y, z, w - 0.01, d - 0.01, 0.01, mat("shelfglass", (150, 200, 230), 0.05, alpha=0.45))
        box(cx, y - d / 2 + 0.02, z + h - 0.014, w - 0.05, 0.012, 0.007, mat("tube_c", (200, 225, 255), glow=3.0) if GRIM else warm, bevel=0)
        light("AREA", (cx, y - 0.10, z + h - 0.03), (215, 235, 255) if GRIM else (255, 228, 205), 3.2 if GRIM else 0.9, 0.5)
        for i, (rarity, look) in enumerate(toys):
            x = cx + (i - (len(toys) - 1) / 2) * (w - 0.04) / max(len(toys), 4)
            if rarity == "vixen":
                doll_vixen(x, y, z + 0.006, 0.29)
            elif rarity == "standee":
                standee(x, y, z + 0.006)
            elif rarity == "keychain":
                keychain(x, y, z + 0.006)
            elif rarity == 0:
                merch(x, y, z + 0.006, look)
            else:
                figure(x, y, z + 0.006, 1.6 if rarity == 2 else 1.1, look)
        z += h


merch_toys, figs, dolls = ([t for t in TOYS if t[0] == r] for r in range(3))
cabinet(-1.24, [(0.34, dolls[:4]), (0.34, [dolls[4], ("vixen", None), dolls[5], dolls[6]]), (0.24, figs[:5]),
                (0.24, [("keychain", None)] + figs[5:9] + [("standee", None)]), (0.24, figs[9:]), (0.21, merch_toys)])
for i, name in enumerate(("p_mech", "p_idol", "p_knight")):   # figure boxes stacked on top
    x, hh = -1.46 + i * 0.22, (0.24, 0.29, 0.23)[i]
    box(x, -0.22, 2.01 + hh / 2, 0.20, 0.22, hh, bright(i * 2))
    art(name, x, -0.332, 2.01 + hh / 2, 0.17, hh - 0.035)

# --- the bed fills the right side, head to the back wall
BX = 1.62
duvet = mat("blanket", (128, 78, 170), 0.95)
linen = mat("linen", (232, 226, 240), 0.95)
wood = mat("bedframe", (74, 54, 66), 0.5)
if GRIM:                                                                    # iron bed head
    iron = mat("frame", (34, 30, 44), 0.3, metal=0.4)
    for i in range(7):
        cyl(BX - 0.54 + i * 0.18, -0.05, 0.66, 0.016, 0.70, iron)
    for z in (0.74, 1.01):
        cyl(BX, -0.05, z, 0.024, 1.14, iron, (0, math.pi / 2, 0))
else:
    box(BX, -0.04, 0.62, 1.16, 0.09, 0.82, wood, bevel=0.03)                # headboard
box(BX, -1.02, 0.22, 1.14, 1.92, 0.24, wood, bevel=0.03)                    # frame
box(BX, -1.01, 0.43, 1.08, 1.86, 0.20, linen, bevel=0.08)                   # mattress
box(BX, -1.30, 0.55, 1.16, 1.36, 0.12, duvet, bevel=0.055)                  # duvet
box(BX, -0.64, 0.61, 1.17, 0.20, 0.07, linen, bevel=0.03)                   # its turned-down edge
box(BX, -1.72, 0.625, 1.18, 0.36, 0.045, mat("throw", (236, 78, 140), 0.95), bevel=0.02)
for dx, tilt in ((-0.27, 0.12), (0.28, -0.08)):
    box(BX + dx, -0.27, 0.66, 0.48, 0.30, 0.17, linen, (math.radians(22), 0, tilt), 0.08)


def plush(x, y, z, r, rgb, kind):
    m = mat("pl%d%d%d" % rgb, rgb, 0.95)
    ball(x, y, z, r, m, (1.15, 1, 0.9))
    for sx in (-1, 1):
        ball(x + sx * r * 0.38, y - r * 0.96, z + r * 0.08, r * 0.11, black, (1, 0.5, 1.4))
        ball(x + sx * r * 0.62, y - r * 0.86, z - r * 0.16, r * 0.13, mat("blush", (255, 130, 160), 0.9), (1.3, 0.3, 0.7))
        if kind == "cat":
            cone(x + sx * r * 0.65, y, z + r * 0.88, r * 0.34, 0.001, r * 0.6, m, (0, sx * 0.45, 0))
        elif kind == "bunny":
            ball(x + sx * r * 0.42, y, z + r * 1.35, r * 0.24, m, (1, 0.8, 2.6))
    if kind == "slime":
        cone(x, y, z + r * 1.0, r * 0.4, 0.001, r * 0.6, m)


plush(BX - 0.24, -0.47, 0.73, 0.14, (110, 210, 140), "slime")
if os.path.exists(os.path.join(ART, "dakimakura.png")):   # the chosen print on the right side, head on the pillow; the left is for getting in and out
    daki("dakimakura", (BX + 0.27, -0.74, 0.72), 0.36, 0.90, 0.13, math.radians(11))
if not GRIM:
    art("w_side", BX, -1.30, 0.6125, 0.74, 0.62, "up", 0.08)                # printed blanket

# a manga shelf on the right wall, and a sword stand along the top of the headboard
mx = RIGHT - 0.09
box(mx, -0.50, 0.90, 0.17, 0.62, 0.022, wood)
y = -0.79
while y < -0.22:
    t, h = R.uniform(0.018, 0.03), R.uniform(0.17, 0.21)
    box(mx, y + t / 2, 0.911 + h / 2, 0.13, t - 0.002, h, bright(int((y + 1) * 60) // 3), bevel=0.002)
    box(mx - 0.067, y + t / 2, 0.911 + h * 0.78, 0.003, t - 0.006, 0.018, white)
    y += t
for sx in (-0.24, 0.24):
    box(BX + sx, -0.055, 1.065, 0.022, 0.05, 0.07, black)
box(BX + 0.07, -0.062, 1.10, 0.56, 0.018, 0.028, mat("saya", (160, 30, 50), 0.2))
box(BX - 0.31, -0.062, 1.10, 0.17, 0.020, 0.022, mat("grip", (232, 222, 190), 0.6))
cyl(BX - 0.217, -0.062, 1.10, 0.024, 0.009, tint("e0b04a"), (0, math.pi / 2, 0))
# neon cat sign on the back wall, left of the window
neon = mat("neon", (255, 90, 190), glow=6.0)
obj(bpy.ops.mesh.primitive_torus_add, (1.00, -0.02, 2.17), neon, rot=(math.pi / 2, 0, 0), major_radius=0.085, minor_radius=0.008)
for sx in (-1, 1):
    for a, b in (((0.085, 0.02), (0.075, 0.125)), ((0.075, 0.125), (0.022, 0.082))):
        dx, dz = (b[0] - a[0]) * sx, b[1] - a[1]
        cyl(1.00 + sx * a[0] + dx / 2, -0.02, 2.17 + a[1] + dz / 2, 0.008, math.hypot(dx, dz), neon, (0, math.atan2(dx, dz), 0))
    ball(1.00 + sx * 0.032, -0.02, 2.18, 0.012, neon)

# a night window over the bed, with curtains
box(BX, -0.012, 1.55, 0.86, 0.02, 0.74, white)
box(BX, -0.024, 1.55, 0.78, 0.006, 0.66, mat("night", (34, 52, 118), glow=1.0), bevel=0)
if not GRIM:
    for _ in range(38):  # far-off city lights
        box(BX + R.uniform(-0.37, 0.37), -0.029, 1.24 + R.random() ** 2 * 0.30, 0.014, 0.002, 0.014, warm if R.random() < 0.7 else cyan, bevel=0)
    ball(BX + 0.20, -0.028, 1.76, 0.055, mat("moon", (246, 244, 220), glow=2.5), (1, 0.08, 1))
    box(BX, -0.034, 1.55, 0.022, 0.008, 0.66, white)
    box(BX, -0.034, 1.55, 0.78, 0.008, 0.022, white)
    cyl(BX, -0.07, 1.97, 0.012, 1.14, frame, (0, math.pi / 2, 0))
    for sx in (-1, 1):
        for k in range(3):
            cyl(BX + sx * (0.46 + k * 0.045), -0.07 - (k % 2) * 0.02, 1.44, 0.032, 1.04, mat("curtain", (160, 70, 130), 0.95))
    for i in range(22):  # fairy lights sagging over the window
        x = BX - 0.58 + i * 1.16 / 21
        ball(x, -0.09, 2.09 - 0.07 * math.sin((i % 11) / 10 * math.pi), 0.013, warm)
light("AREA", (BX, -0.25, 1.55), (120, 150, 255), 5.0, 0.7, (math.radians(-90), 0, 0))
for sx in (-1, 1):  # lamps on the headboard
    cyl(BX + sx * 0.46, -0.08, 1.09, 0.012, 0.12, frame)
    cyl(BX + sx * 0.46, -0.08, 1.18, 0.062, 0.10, mat("shade", (255, 190, 120), 0.8, glow=2.6), bevel=0.01)
    light("POINT", (BX + sx * 0.46, -0.22, 1.16), (255, 176, 100), 7.0, 0.07)

# --- chair swung to the left, tower under the desk, things on the floor
cx, cy = -0.24, -1.02
turn = math.radians(-32)
cyl(cx, cy, 0.46, 0.22, 0.08, black, bevel=0.03)
bx, by = cx + math.sin(turn) * 0.20, cy - math.cos(turn) * 0.20
box(bx, by, 0.72, 0.40, 0.09, 0.48, black, (math.radians(8), 0, turn), 0.04)
box(bx + math.sin(turn) * 0.05, by - math.cos(turn) * 0.05, 0.73, 0.085, 0.012, 0.38, mat("tape", (112, 50, 40), 0.9) if GRIM else pink, (math.radians(8), 0, turn))
cyl(cx, cy, 0.26, 0.035, 0.36, frame)
for i in range(5):
    a = i * math.tau / 5
    box(cx + math.cos(a) * 0.14, cy + math.sin(a) * 0.14, 0.06, 0.28, 0.045, 0.035, frame, (0, 0, a))
box(0.56, -0.36, 0.25, 0.24, 0.46, 0.48, black, bevel=0.015)                # PC tower
for z in (0.14, 0.28, 0.42):
    obj(bpy.ops.mesh.primitive_torus_add, (0.56, -0.60, z), purple, rot=(math.pi / 2, 0, 0), major_radius=0.052, minor_radius=0.008)
box(-0.10, -0.30, 0.12, 0.34, 0.26, 0.22, bright(2), (0, 0, 0.2))
box(-0.07, -0.31, 0.29, 0.28, 0.22, 0.12, bright(4), (0, 0, -0.15))
ball(0.42, -1.38, 0.10, 0.20, mat("floorcushion", (236, 78, 140), 0.95), (1.1, 1, 0.5))
def stack(x, y, n):
    z = 0.01
    for i in range(n):
        h = R.uniform(0.022, 0.034)
        box(x, y, z + h / 2, 0.15, 0.20, h - 0.003, bright(i + n), (0, 0, R.uniform(-0.25, 0.25)), 0.002)
        z += h


stack(-0.72, -0.30, 9)
stack(-0.55, -0.34, 6)
stack(0.90, -0.42, 7)
plush(-1.42, -1.05, 0.14, 0.14, (140, 190, 255), "cat")
light("AREA", (0.3, -1.6, H - 0.06), (255, 206, 160), 26.0, 1.8)
light("AREA", (0.2, -3.0, 1.6), (200, 180, 225), 16.0, 2.5, (math.radians(90), 0, 0))

if LOW:
    import bedroom_retro
    bedroom_retro.extras(STYLE, {"mat": mat, "box": box, "cyl": cyl, "light": light, "mood": MOOD})
    bedroom_retro.restyle(STYLE, MATS, MOOD)

world = bpy.data.worlds.new("w")
sc.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.012, 0.01, 0.02, 1)

sc.render.engine = "BLENDER_EEVEE_NEXT"
sc.eevee.taa_render_samples = 64
sc.eevee.use_raytracing = True
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = 0.75


if LOW:   # flat, crunchy, low resolution; the sheet script scales it up and dithers it
    sc.eevee.taa_render_samples = 16
    sc.eevee.use_raytracing = False
    sc.render.filter_size = 0.0
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.view_settings.exposure = {"peri": 0.4, "fida": 0.1}[STYLE]
    keep = {"peri": 0.6, "fida": 0.8}[STYLE]
    for o in sc.objects:
        if o.type == "LIGHT":
            o.data.energy *= keep
    node = world.node_tree.nodes["Background"]
    node.inputs["Color"].default_value = {"peri": (0.010, 0.012, 0.014, 1), "fida": (0.18, 0.12, 0.26, 1)}[STYLE]


def camera(name, at, to, lens):
    c = bpy.data.cameras.new(name)
    c.lens = lens
    o = bpy.data.objects.new(name, c)
    sc.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    return o


VIEWS = {  # the three stops the game would move between
    "room": camera("room", (0.30, -4.25, 2.02), (0.30, -0.4, 1.12), 32),
    "shelf": camera("shelf", (-0.90, -3.25, 1.19), (-0.94, -0.24, 1.17), 37),
    "pc": camera("pc", (0, -1.42, 1.30), (0, -0.2, 1.10), 34),
    "mrl": camera("mrl", (-1.24, -2.35, 1.07), (-1.24, -0.24, 1.05), 50),
}
for name, cam in VIEWS.items():
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = (480, 270) if LOW else (1280, 720)
    sc.render.filepath = OUT + "/bedroom_%s%s.png" % (name, "_" + (MOOD if GRIM else STYLE) if STYLE else "")
    bpy.ops.render.render(write_still=True)
sc.camera = VIEWS["room"]
if len(args) > 1:
    bpy.ops.wm.save_as_mainfile(filepath=args[1])
