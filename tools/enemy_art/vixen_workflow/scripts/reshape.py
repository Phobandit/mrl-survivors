"""Compact build: enlarge the head and shorten the legs of a finished full-body generation (832x1216, flat background),
then redraw it lightly (img2img, denoise ~0.45) to clean the seams. The head box and hip row are read off each image
by eye: a pose skeleton does not say where the model actually drew the head."""
from PIL import Image, ImageDraw, ImageFilter, ImageChops

def reshape(im, x0, top_y, x1, chin, hip, head_k=1.35, torso_k=0.9, leg_k=0.72):
    W, H = im.size
    bg = im.getpixel((5, 5))
    top = im.crop((0, 0, W, chin))
    torso = im.crop((0, chin, W, hip))
    legs = im.crop((0, hip, W, H))
    torso = torso.resize((W, int(torso.height * torso_k)), Image.NEAREST)
    legs = legs.resize((W, int(legs.height * leg_k)), Image.NEAREST)
    body = Image.new("RGB", (W, chin + torso.height + legs.height), bg)
    for part, y in ((top, 0), (torso, chin), (legs, chin + torso.height)):
        body.paste(part, (0, y))
    head = im.crop((x0, top_y, x1, chin + 8))
    mask = Image.new("L", head.size, 0)
    ImageDraw.Draw(mask).ellipse([2, -10, head.width - 2, head.height + 4], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(4))
    size = (int(head.width * head_k), int(head.height * head_k))
    head, mask = head.resize(size, Image.NEAREST), mask.resize(size)
    pad = 200
    canvas = Image.new("RGB", (W, body.height + pad), bg)
    canvas.paste(body, (0, pad))
    canvas.paste(head, (int((x0 + x1) / 2 - size[0] / 2), pad + chin + 14 - size[1]), mask)
    diff = ImageChops.difference(canvas, Image.new("RGB", canvas.size, bg)).convert("L")
    fig = canvas.crop(diff.point(lambda v: 255 if v > 30 else 0).filter(ImageFilter.MedianFilter(5)).getbbox())
    s = min(800 / fig.width, 1100 / fig.height)
    fig = fig.resize((int(fig.width * s), int(fig.height * s)), Image.LANCZOS)
    out = Image.new("RGB", (832, 1216), bg)
    out.paste(fig, ((832 - fig.width) // 2, 1216 - fig.height - 55))
    return out
