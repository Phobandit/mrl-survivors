"""Game-size sprite from a render: crisp pixel reduction, then her face drawn by hand at the points the
model reports (<name>_face.json), since a shrunken painting turns a face to noise."""
import json, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "stage_art")); sys.dont_write_bytecode = True
from PIL import Image, ImageDraw
import kit

COL = {"K": (38, 10, 52), "V": (156, 84, 236), "D": (72, 22, 124), "W": (255, 255, 255), "N": (64, 16, 74), "M": (96, 26, 92), "L": (196, 160, 226)}
FUR, MUZZLE, SHADE = (222, 204, 240), (249, 244, 253), (192, 168, 222)
# drawn as her right eye (viewer's left): the lash flicks up and out
EYE = ["K.....",
       "KKKKKK",
       ".WWVVK",
       ".WVDDK",
       ".VVDDL",
       "..VVV."]
EYE_FAR = ["KKKK",
           "WVVK",
           "WDDK",
           "VDDL",
           ".VV."]
MOUTH = ["M.....M",
         ".MM.MM.",
         "...M..."]

def stamp(im, rows, cx, cy, flip=False):
    w, h = len(rows[0]), len(rows)
    for y, row in enumerate(rows):
        row = row[::-1] if flip else row
        for x, c in enumerate(row):
            if c != ".":
                px, py = cx - w // 2 + x, cy - h // 2 + y
                if 0 <= px < im.width and 0 <= py < im.height and im.getpixel((px, py))[3]:
                    im.putpixel((px, py), COL[c] + (255,))

def face(im, pts):
    eyes = {k: (round(v[0]), round(v[1])) for k, v in pts.items() if k.startswith("eye")}
    if not eyes:
        return
    nose, mouth = [(round(pts[k][0]), round(pts[k][1])) for k in ("nose", "mouth")]
    skin = Image.new("RGBA", im.size)
    d = ImageDraw.Draw(skin)
    xs = [p[0] for p in eyes.values()] + [nose[0]]
    top = min(p[1] for p in eyes.values()) - 2
    left, right = min(xs) - 3, max(xs) + 3
    d.polygon([(left, top), (right, top), (right + 1, top + 5), (nose[0] + 3, mouth[1] + 2), (nose[0] - 3, mouth[1] + 2), (left - 1, top + 5)], fill=FUR + (255,))
    d.ellipse([nose[0] - 4, nose[1] - 1, nose[0] + 4, mouth[1] + 2], fill=MUZZLE + (255,))
    d.line([(nose[0] - 3, mouth[1] + 3), (nose[0] + 3, mouth[1] + 3)], fill=SHADE + (255,))
    mask = im.getchannel("A")                                   # never beyond her own outline
    im.paste(skin, (0, 0), Image.composite(skin.getchannel("A"), Image.new("L", im.size), mask))
    mid = (min(xs) + max(xs)) / 2
    for name, (x, y) in eyes.items():
        far = pts[name][2] < 0.75                               # turned away: narrower
        stamp(im, EYE_FAR if far else EYE, x, y, flip=name == "eye_l")
    d = ImageDraw.Draw(im)
    d.line([(nose[0] - 1, nose[1]), (nose[0] + 1, nose[1])], fill=COL["N"] + (255,))
    im.putpixel((nose[0], nose[1] + 1), COL["N"] + (255,))
    stamp(im, MOUTH, mouth[0], mouth[1] + 1)

def despeckle(im):
    """A pixel unlike everything around it takes its neighbours' commonest colour (outlines stay)."""
    src, out = im.load(), im.copy()
    near = lambda a, b: sum(abs(a[i] - b[i]) for i in range(3)) < 60
    for y in range(1, im.height - 1):
        for x in range(1, im.width - 1):
            c = src[x, y]
            if not c[3]:
                continue
            around = [src[x + dx, y + dy] for dx in (-1, 0, 1) for dy in (-1, 0, 1) if (dx or dy) and src[x + dx, y + dy][3]]
            if around and sum(near(c, n) for n in around) <= 1:
                out.putpixel((x, y), max(around, key=lambda a: sum(near(a, b) for b in around)))
    return out

def sprite(render_dir, name, draw_face=True):
    im = despeckle(despeckle(kit.pixel(os.path.join(render_dir, name + "_game.png"))))
    pts = os.path.join(render_dir, name + "_face.json")
    if draw_face and os.path.exists(pts):
        face(im, json.load(open(pts)))
    out = kit.rim(im)
    return out.crop(out.getbbox())
