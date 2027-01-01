"""Low-poly console-era looks for the bedroom ("peri": dark and dystopian, after Peripeteia; "fida": loud, after
Fida Puti Samurai). Imported by bedroom_blockout.py; only textures, lights and extra props live here."""
import bpy, math, random
import numpy as np
from mathutils import Vector


def _image(name, px):
    h, w = px.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True)
    rgba = np.ones((h, w, 4), np.float32)
    rgba[..., :3] = np.clip(px, 0, 1)
    img.pixels.foreach_set(rgba.ravel())
    img.pack()
    return img


def textures(style):
    """64x64 grey-ish tiles that get multiplied with each material's colour."""
    g = np.random.default_rng(3)
    n = 64

    def noise(cell, lo, hi):
        a = g.uniform(lo, hi, (n // cell, n // cell))
        return np.kron(a, np.ones((cell, cell)))

    def rgb(a, tint=(1, 1, 1)):
        return np.stack([a * t for t in tint], -1)

    y, x = np.mgrid[0:n, 0:n]
    t = {}
    wood = noise(1, .82, 1.0) * np.repeat(g.uniform(.72, 1.0, (8, 1)), 8, 0).repeat(n, 1)
    wood[::16] *= .55
    t["wood"] = rgb(wood)
    t["cloth"] = rgb(noise(2, .82, 1.0) * noise(1, .9, 1.0))
    if style == "peri":
        stain = noise(16, .6, 1.0) * noise(4, .75, 1.0) * noise(1, .8, 1.0)
        plaster = stain.copy()
        for _ in range(7):                       # cracks
            cx, cy = g.integers(0, n, 2)
            for _ in range(30):
                plaster[cy % n, cx % n] *= .45
                cx += g.integers(-1, 2)
                cy += 1
        t["wall"] = rgb(plaster, (1.0, .98, .9))
        panel = stain.copy()
        panel[::32] *= .45
        panel[:, ::32] *= .45
        t["ceil"] = rgb(panel, (1.0, .95, .8))
        t["floor"] = rgb(noise(1, .55, 1.0) * noise(8, .75, 1.0))
        metal = noise(8, .75, 1.0) * noise(1, .85, 1.0)
        metal[g.integers(0, n, 10)] *= 1.15
        t["metal"] = rgb(metal)
    else:
        row = y // 8
        brick = noise(2, .88, 1.0) * np.where((y % 8 == 0) | ((x + (row % 2) * 8) % 16 == 0), .45, 1.0)
        t["wall"] = rgb(brick)
        tile = np.where(((x // 32) + (y // 32)) % 2 == 0, 1.0, .42) * noise(2, .9, 1.0)
        t["floor"] = rgb(tile)
        panel = np.where((x % 16 == 0) | (y % 16 == 0), .6, 1.0) * noise(4, .9, 1.0)
        t["ceil"] = rgb(panel)
        t["metal"] = rgb(np.where(x % 8 < 4, 1.0, .82) * noise(2, .9, 1.0))
    return {k: _image("tex_" + k, v.astype(np.float32)) for k, v in t.items()}


KIND = {"wall": "wall", "dado": "wall", "side": "wall", "concrete": "wall", "rust": "metal", "floor": "floor", "ceil": "ceil", "desk": "wood", "bedframe": "wood",
        "black": "metal", "frame": "metal", "back": "metal", "mat": "cloth", "rug": "cloth", "bed": "cloth",
        "blanket": "cloth", "linen": "cloth", "throw": "cloth", "curtain": "cloth"}
TILE = {"wall": 0.9, "floor": 0.7, "ceil": 1.1, "wood": 0.6, "metal": 0.5, "cloth": 0.4}   # metres per tile
RECOLOUR = {
    "peri": {"wall": (112, 110, 92), "side": (94, 96, 86), "floor": (100, 98, 96), "ceil": (116, 104, 76), "desk": (112, 90, 66),
             "blanket": (74, 80, 56), "linen": (150, 142, 120), "throw": (108, 56, 40), "curtain": (80, 66, 44), "rug": (104, 60, 66), "black": (44, 46, 58),
             "mat": (44, 46, 50), "shade": (150, 120, 80), "ear": (120, 60, 60), "cup": (120, 60, 60), "floorcushion": (96, 70, 56),
             "white": (168, 162, 140), "bedframe": (66, 54, 44)},
    "fida": {"wall": (176, 82, 150), "side": (70, 150, 160), "floor": (220, 200, 226), "ceil": (120, 96, 170), "desk": (214, 128, 82),
             "blanket": (214, 60, 120), "linen": (250, 244, 255), "throw": (60, 200, 220), "curtain": (235, 60, 80), "rug": (90, 60, 190)},
}


# the three dystopian lights: wall paints, the sky outside, and the key / fill / accent colours
MOODS = {
    "sodium": {"upper": (122, 112, 86), "lower": (60, 84, 66), "side": (104, 96, 78), "sky": (150, 92, 40), "block": (38, 28, 24),
               "lit": (255, 196, 90), "key": (255, 176, 60), "fill": (70, 110, 210), "accent": (255, 80, 60)},
    "cold": {"upper": (96, 106, 118), "lower": (52, 66, 86), "side": (84, 94, 108), "sky": (96, 120, 142), "block": (28, 34, 46),
             "lit": (196, 226, 255), "key": (170, 205, 255), "fill": (60, 90, 200), "accent": (255, 60, 90)},
    "toxic": {"upper": (98, 106, 80), "lower": (44, 74, 60), "side": (76, 88, 68), "sky": (92, 128, 60), "block": (20, 32, 22),
              "lit": (196, 255, 120), "key": (150, 255, 110), "fill": (40, 140, 120), "accent": (255, 150, 40)},
}
GLOWS = {"led_purple": "key", "led_pink": "accent", "led_cyan": "fill", "neon": "accent"}


def restyle(style, mats, mood="cold"):
    """Swap in small unfiltered textures on every surface, project them at a fixed texel size and shrink the pictures."""
    tex = textures(style)
    if style == "peri":
        m = MOODS[mood]
        paint = MOODS["cold"]   # the walls stay as painted; a mood only changes the light
        RECOLOUR["peri"].update({"wall": paint["upper"], "dado": paint["lower"], "side": paint["side"]})
        for name, key in GLOWS.items():
            if name in mats:
                b = mats[name].node_tree.nodes["Principled BSDF"]
                col = [(c / 255) ** 2.2 for c in m[key]] + [1.0]
                b.inputs["Base Color"].default_value = col
                b.inputs["Emission Color"].default_value = col
                b.inputs["Emission Strength"].default_value = 2.5
    for name, m in mats.items():
        nt = m.node_tree
        b = nt.nodes["Principled BSDF"]
        if name.startswith("img_"):
            node = nt.nodes["Image Texture"]
            node.interpolation = "Closest"
            img = node.image
            w, h = img.size
            cap = 256 if name.startswith(("img_g_", "img_dakimakura")) else 128   # poster titles and the daki stay readable
            if max(w, h) > cap and name != "img_toy_vixen":   # a model's atlas must keep its size
                s = cap / max(w, h)
                img.scale(int(w * s), int(h * s))
            continue
        b.inputs["Roughness"].default_value = 1.0
        b.inputs["Specular IOR Level"].default_value = 0.1
        if name in RECOLOUR[style]:
            b.inputs["Base Color"].default_value = [(c / 255) ** 2.2 for c in RECOLOUR[style][name]] + [1.0]
        if b.inputs["Emission Strength"].default_value > 0 or b.inputs["Alpha"].default_value < 1:
            continue
        kind = KIND.get(name, "cloth")
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image, node.interpolation = tex[kind], "Closest"
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        col = list(b.inputs["Base Color"].default_value)
        mix.inputs[6].default_value = [min(c * 1.35, 1.0) for c in col[:3]] + [1.0]
        nt.links.new(node.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    bpy.context.view_layer.update()
    for o in bpy.context.scene.objects:
        if o.type != "MESH" or not o.data.materials or o.data.materials[0].name.startswith("img_"):
            continue
        size = TILE[KIND.get(o.data.materials[0].name, "cloth")]
        uv = o.data.uv_layers.active or o.data.uv_layers.new()
        mw = o.matrix_world
        for poly in o.data.polygons:
            nrm = mw.to_3x3() @ poly.normal
            axis = max(range(3), key=lambda i: abs(nrm[i]))
            a, c = [i for i in range(3) if i != axis]
            for li in poly.loop_indices:
                co = mw @ o.data.vertices[o.data.loops[li].vertex_index].co
                uv.data[li].uv = (co[a] / size, co[c] / size)


def extras(style, k):
    """Props only one style has. k holds the builder functions from the main script."""
    mat, box, cyl, light = k["mat"], k["box"], k["cyl"], k["light"]
    R = random.Random(11)
    if style == "peri":
        m = MOODS[k["mood"]]
        cable = mat("cable", (24, 22, 20))
        rust = mat("rust", (104, 66, 46), 0.8)
        concrete = mat("concrete", (112, 108, 100), 0.9)
        casing = mat("casing", (132, 124, 102))

        def wire(a, b, sag, r=0.008, stuff=cable):
            a, b = Vector(a), Vector(b)
            pts = [a.lerp(b, i / 8) - Vector((0, 0, sag * math.sin(math.pi * i / 8))) for i in range(9)]
            for p, q in zip(pts, pts[1:]):
                d = q - p
                cyl(*(p + d / 2), r, d.length * 1.05, stuff, d.to_track_quat("Z", "Y").to_euler())

        # two-tone painted walls, as in old apartment blocks
        dado = mat("dado", m["lower"])
        box(0.3, -0.001, 0.52, 3.9, 0.002, 1.04, dado)
        for x in (-1.649, 2.249):
            box(x, -1.3, 0.52, 0.002, 2.8, 1.04, dado)
        # pipes and a duct
        box(0.3, -0.13, 2.43, 3.9, 0.20, 0.10, concrete)
        for z, y, r in ((2.345, -0.05, 0.022), (2.40, -0.28, 0.015)):
            cyl(0.3, y, z, r, 3.9, rust, (0, math.pi / 2, 0))
        cyl(2.19, -0.07, 1.22, 0.035, 2.4, rust)
        for x in range(8):
            cyl(-1.55 + x * 0.52, -0.05, 2.345, 0.030, 0.04, cable, (0, math.pi / 2, 0))
        for x0, x1 in ((-1.5, -0.3), (-0.5, 0.9), (0.4, 2.1)):
            wire((x0, -0.5, 2.43), (x1, -0.06, 2.24), R.uniform(0.15, 0.3))
        wire((-0.3, -0.05, 2.1), (-0.5, -0.05, 0.8), -0.04, 0.006)
        wire((0.5, -0.1, 0.78), (0.9, -0.5, 0.03), 0.12)
        wire((0.9, -0.5, 0.03), (-0.9, -1.3, 0.03), 0.0)
        # radiator under the desk
        for i in range(9):
            box(-0.46 + i * 0.075, -0.07, 0.36, 0.05, 0.07, 0.46, casing)
        cyl(-0.16, -0.07, 0.15, 0.018, 0.74, rust, (0, math.pi / 2, 0))

        # the window: tower blocks in bad air, bars and broken blinds
        bx = 1.62
        box(bx, -0.030, 1.55, 0.78, 0.004, 0.66, mat("sky_g", m["sky"], glow=0.9))
        block, lit = mat("block_g", m["block"], glow=0.5), mat("lit_g", m["lit"], glow=2.5)
        for dx, w, h in ((-0.27, 0.22, 0.46), (-0.04, 0.17, 0.31), (0.16, 0.20, 0.55), (0.32, 0.13, 0.38)):
            box(bx + dx, -0.035, 1.22 + h / 2, w, 0.004, h, block)
            for i in range(int(w / 0.032)):
                for j in range(int(h / 0.045)):
                    if R.random() < 0.2:
                        box(bx + dx - w / 2 + 0.022 + i * 0.032, -0.038, 1.25 + j * 0.045, 0.012, 0.002, 0.018, lit)
        for i in range(26):   # rain
            box(bx + R.uniform(-0.38, 0.38), -0.041, R.uniform(1.25, 1.85), 0.003, 0.002, R.uniform(0.03, 0.08), mat("rain_g", (190, 200, 210), glow=0.6))
        for i in range(5):
            cyl(bx - 0.30 + i * 0.15, -0.06, 1.55, 0.008, 0.72, cable)
        for i in range(5):
            z, tilt = 1.86 - i * 0.052, R.uniform(-0.03, 0.03) + (0.16 if i == 4 else 0)
            box(bx + (0.04 if i == 4 else 0), -0.075, z, 0.82, 0.02, 0.03, casing, (0, tilt, 0))

        # ceiling lamp, junk on the floor
        box(1.0, -0.75, 2.42, 0.5, 0.3, 0.06, casing)
        box(1.0, -0.75, 2.385, 0.42, 0.22, 0.012, mat("tube_p", m["lit"], glow=3.0))
        for x, y in ((-0.98, -1.36), (-0.72, -1.58)):      # dead electronics
            box(x, y, 0.09, 0.3, 0.24, 0.16, casing, (0, 0, R.uniform(-0.5, 0.5)))
            box(x, y - 0.122, 0.11, 0.2, 0.004, 0.07, cable)
        crate = mat("crate", (90, 82, 52))
        box(0.80, -1.72, 0.15, 0.34, 0.30, 0.28, crate, (0, 0, 0.25))
        box(0.80, -1.72, 0.30, 0.36, 0.32, 0.025, cable, (0, 0, 0.25))
        cup, noodle = mat("noodlecup", (178, 168, 140)), mat("noodleband", (140, 44, 34))
        for x, y, z in ((-0.62, -0.20, 0.84), (-0.70, -0.40, 0.84), (0.80, -1.70, 0.36), (-0.35, -1.45, 0.06),
                        (0.35, -1.75, 0.06), (0.95, -0.9, 0.06), (-1.2, -1.75, 0.06)):
            cyl(x, y, z, 0.036, 0.085, cup)
            cyl(x, y, z, 0.038, 0.03, noodle)
        bottle = mat("bottle", (50, 86, 52), 0.2)
        for _ in range(9):
            x, y = R.uniform(-1.2, 0.9), R.uniform(-1.8, -0.75)
            cyl(x, y, 0.03, 0.028, 0.19, bottle, (math.pi / 2, 0, R.uniform(0, 3.1)))
        for _ in range(40):   # scraps of paper
            box(R.uniform(-1.5, 1.0), R.uniform(-2.0, -0.6), 0.012, R.uniform(0.04, 0.1), R.uniform(0.05, 0.12), 0.002,
                mat("paper", (140, 134, 116)), (0, 0, R.uniform(0, 3.1)))

        light("AREA", (bx, -0.3, 1.55), m["key"], 22.0, 0.8, (math.radians(-90), 0, 0))
        light("POINT", (1.0, -0.75, 2.25), m["lit"], 26.0, 0.05)
        light("POINT", (-0.2, -0.6, 1.25), m["fill"], 12.0, 0.05)
        light("POINT", (-1.4, -1.6, 0.6), m["fill"], 7.0, 0.05)
        light("POINT", (0.9, -0.5, 0.5), m["accent"], 3.0, 0.05)
        light("AREA", (0.1, -2.2, 1.5), m["fill"], 14.0, 2.0, (math.radians(62), 0, 0))   # lifts the floor and chair
    else:
        tube = mat("tube_f", (235, 245, 255), glow=4.0)
        for x in (-0.9, 0.9):
            box(x, -0.9, 2.43, 0.9, 0.07, 0.03, tube)
        pink, teal, yellow = (mat("neon_p", (255, 70, 170), glow=5.0), mat("neon_t", (60, 240, 230), glow=5.0),
                              mat("neon_y", (255, 220, 60), glow=4.0))
        bpy.ops.object.text_add(location=(1.62, -0.03, 2.26), rotation=(math.pi / 2, 0, 0))
        o = bpy.context.object
        o.data.body, o.data.size, o.data.extrude = "TOY CLUB", 0.15, 0.008
        o.data.align_x, o.data.align_y = "CENTER", "CENTER"
        o.data.materials.append(teal)
        for i in range(14):                      # cans and cups
            x, y = R.choice([(-0.62, -0.18), (0.62, -0.5), (0.0, -1.5), (0.9, -1.75), (-1.1, -1.3)])
            z = 0.84 if y > -0.6 else 0.07
            cyl(x + R.uniform(-0.1, 0.1), y + R.uniform(-0.04, 0.04), z, 0.028, 0.1,
                R.choice([yellow, mat("can_r", (230, 40, 60)), mat("can_g", (50, 210, 110))]))
        for s, rgb in ((-1, (60, 230, 255)), (1, (255, 60, 190))):
            light("AREA", (s * 1.2 + 0.3, -1.2, 2.2), rgb, 14.0, 0.8)
        light("AREA", (0.3, -2.0, 2.35), (255, 250, 245), 30.0, 2.0)
