import numpy as np
from PIL import Image, ImageFilter, ImageDraw


p = "assets/"
y, x = np.mgrid[0:2160, 0:3840].astype("f") / 2160
rng = np.random.default_rng(22)
a = np.zeros((*y.shape, 3), "f") + np.array([4, 7, 14], dtype="f")


def add(m, c):
    for j, k in enumerate(c):
        a[:, :, j] += k * m


add(np.exp(-((x - 1.43) ** 2 + (y - 0.25) ** 2) * 2.7), [32, 66, 121])
add(np.exp(-((x - 0.35) ** 2 + (y - 1.1) ** 2) * 3.2), [10, 82, 59])
for h, s, c, b in [
    (0.1, 0.4, [62, 85, 165], 0.24),
    (0.23, 0.52, [13, 41, 65], 0.06),
    (0.51, 0.26, [41, 137, 99], 0.19),
    (0.68, 0.34, [38, 97, 92], 0.07),
]:
    d = y - h - s * np.sin(x * 2.24 - 0.56)
    add(np.exp(-abs(d) / b) / (1 + np.exp(np.clip(-d * 250, -60, 60))), c)
    add(
        np.exp(-abs(d) / 0.16) / (1 + np.exp(np.clip(d * 180, -60, 60))), [-7, -13, -17]
    )
a *= 0.86
add(rng.normal(0, 1, y.shape), [1, 1, 1])
im = Image.fromarray(np.uint8(np.clip(a, 0, 255)))
im.save(p + "wall.jpg", quality=97)
for name, wh in [("wide", (2700, 1784)), ("panel", (1250, 1420))]:
    i = Image.new("RGBA", (wh[0] + 600, wh[1] + 600))
    ImageDraw.Draw(i).rounded_rectangle(
        (300, 340, wh[0] + 300, wh[1] + 340), 68, (0, 0, 0, 198)
    )
    i.filter(ImageFilter.GaussianBlur(85)).save(p + name + ".png")
