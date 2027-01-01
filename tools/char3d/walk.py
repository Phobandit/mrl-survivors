"""Eight-frame walk from the same drawing as the idle: each shin and foot lifts in turn, the body bobs and leans over
the planted leg, the tail swings. python -I tools/char3d/walk.py <frame_dir>   (after idle_comfy.py and idle3d.py)"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = sys.argv[1]
# the painted key drawing split into body and tail, as idle_steady.py does it
exec(open(os.path.join(HERE, "idle_steady.py"), encoding="utf-8").read().split("ground = Image.open")[0])

knee = round((862 - box[1]) * k)                               # rows of the drawing, in sprite pixels
split = round((500 - box[0]) * k)
upper = body.crop((0, 0, W0, knee + 1))
OVER = 4                                                        # shins reach up under the thighs
shins = [body.crop((0, knee - OVER, split, H0)), body.crop((split, knee - OVER, W0, H0))]

LIFT = ((0, 0), (3, 0), (6, 0), (3, 0), (0, 0), (0, 3), (0, 6), (0, 3))   # (viewer's left, right) foot, pixels
BOB = (0, 1, 2, 1, 0, 1, 2, 1)                                  # highest as a foot passes
LEAN = (0, 1, 1, 1, 0, -1, -1, -1)                              # over the planted leg
SWAY = (0, .7, 1, .7, 0, -.7, -1, -.7)
PAD = 10
under = tail.copy()                                             # the tail runs on under her hip, so no seam opens
for y in range(H0):
    row = [x for x in range(W0 - 6) if tail.getpixel((x, y))[3]]
    if row and any(body.getpixel((row[-1] + i, y))[3] for i in (1, 2, 3)):
        for i in range(1, 6):
            under.putpixel((row[-1] + i, y), tail.getpixel((row[-1], y)))
tail, reach = under, root + 5
sprites = []
for t in range(8):
    im = Image.new("RGBA", (W0 + 8, H0 + PAD))
    for x in range(tip, reach + 1):
        col = tail.crop((x, 0, x + 1, H0))
        y = PAD - 4 - BOB[t] // 2 - round(3 * SWAY[t] * max(0, root - x) / (root - tip))
        im.alpha_composite(col, (x + 4, y))
    for i, shin in enumerate(shins):                            # a planted foot stays on the ground
        im.alpha_composite(shin, (4 + i * split, PAD - 4 + knee - OVER - LIFT[t][i]))
    for i, (x0, x1) in enumerate(((0, split), (split, W0))):    # thighs over the shin tops
        half = upper.crop((x0, 0, x1, knee + 1 - LIFT[t][i]))
        im.alpha_composite(half, (4 + x0 + LEAN[t], PAD - 4 - BOB[t]))
    sprites.append(kit.rim(im))

ground = Image.open(os.path.join(HERE, "..", "..", "assets", "stages", "meadow", "ground.png")).convert("RGBA")
tile = Image.new("RGBA", (130, 144 * 3))
for y in range(0, tile.height, ground.height):
    for x in range(0, 130, ground.width):
        tile.alpha_composite(ground, (x, y))
frames = []
for t, im in enumerate(sprites):
    cell = tile.crop((0, t * 6, 130, t * 6 + 150))              # the ground runs up: she walks toward us
    cell.alpha_composite(im, ((130 - im.width) // 2, 150 - 2 - im.height))
    frames.append(cell.convert("RGB").resize((650, 750), Image.NEAREST))
frames[0].save("shots/art_vixen_walk.gif", save_all=True, append_images=frames[1:], duration=110, loop=0)
sheet = Image.new("RGB", (650 * 4, 750 * 2))
for t, f in enumerate(frames):
    sheet.paste(f, ((t % 4) * 650, (t // 4) * 750))
sheet.save(os.path.join(src, "walk.png"))
