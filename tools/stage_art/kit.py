"""The park's finishing pass for a 3D render: detail repaint in ComfyUI, then the shared colour grade."""
import os
import numpy as np
from PIL import Image, ImageFilter
from kit_blockout import furry, IN, BASE
from kit_detail import textured

def grade(c):
    y = (c @ np.array([0.299, 0.587, 0.114]))[..., None]
    c = y + (c - y) * 0.84
    dark = np.clip(1 - y / 110.0, 0, 1)
    c = c * (1 - 0.45 * dark) + np.array([34, 16, 34]) * 0.45 * dark
    return (c * np.array([0.97, 1.01, 0.95])).clip(0, 255)

def paint(sprite, prompt, denoise, colours=32):
    """sprite (pixel-art RGBA) -> the same outline and size with painted surfaces."""
    k = 896 // max(sprite.size)
    big = sprite.resize((sprite.width * k, sprite.height * k), Image.NEAREST)
    at = ((1024 - big.width) // 2, (1024 - big.height) // 2)
    card = Image.new("RGB", (1024, 1024), (118, 120, 128))
    card.paste(big, at, big)
    src = "mrl_item_paint.png"
    card.save(os.path.join(IN, src))
    textured(os.path.join(IN, src), 7).save(os.path.join(IN, src))
    res = furry.run(BASE.replace("clean dark outline, crisp shading, ", "crisp clusters, detailed layered shading, rich texture, weathered, moss, muted colors, ") + prompt,
                    3317, src=src, denoise=denoise, n=1, lora=0.75, steps=30, cfg=5.0)[0].convert("RGB")
    res = res.resize((1024, 1024)).crop((at[0], at[1], at[0] + big.width, at[1] + big.height))
    a = np.array(res.resize(sprite.size, Image.BOX)).astype(float)
    a = np.dstack([grade(a), np.array(sprite.getchannel("A"))]).astype(np.uint8)
    q = Image.fromarray(a[..., :3]).quantize(colours, dither=Image.Dither.NONE).convert("RGB")
    out = q.convert("RGBA")
    out.putalpha(sprite.getchannel("A"))
    return out


INK = (18, 10, 28, 255)

def pixel(path, ss=4):
    a = np.array(Image.open(path).convert("RGBA")).astype(np.int64)
    h, w = a.shape[0] // ss, a.shape[1] // ss
    blocks = a.reshape(h, ss, w, ss, 4).transpose(0, 2, 1, 3, 4).reshape(h, w, ss * ss, 4)
    solid = blocks[..., 3] > 127
    key = np.where(solid, blocks[..., 0] * 65536 + blocks[..., 1] * 256 + blocks[..., 2], -1)
    votes = np.zeros(key.shape, np.int16)
    for i in range(ss * ss):
        votes[..., i] = ((key == key[..., i:i + 1]) & solid).sum(-1) * solid[..., i]
    best = np.take_along_axis(blocks, votes.argmax(-1)[..., None, None], 2)[:, :, 0]
    cover = solid.sum(-1) >= 6
    out = np.zeros((h, w, 4), np.uint8)
    out[cover] = best[cover]
    out[cover, 3] = 255
    return Image.fromarray(out)

def rim(im, pad=1):
    big = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2))
    big.paste(im, (pad, pad))
    edge = big.getchannel("A").filter(ImageFilter.MaxFilter(3))
    out = Image.new("RGBA", big.size, INK)
    out.putalpha(edge)
    out.alpha_composite(big)
    return out

