# Nareze strom/pozadi.png na 8 dilu 1024 px a slozi dily pro hru na dva obrazky. Spustit po blender/strom.py: python blender/strom_dily.py
from PIL import Image, ImageFilter
import numpy as np
b = Image.open("strom/pozadi.png").convert("RGB")
for r in range(2):
    for c in range(4): b.crop((c * 1024, r * 1024, c * 1024 + 1024, r * 1024 + 1024)).save(f"strom/dil_{r + 1}_{c + 1}.png")
def solid(im): # barva i pod pruhlednymi okraji, jinak maji dily tmavy lem
    a = np.asarray(im.convert("RGBA")).astype(float); w = a[..., 3:] / 255; pre = Image.fromarray((a[..., :3] * w).clip(0, 255).astype("uint8")); al = Image.fromarray(a[..., 3].astype("uint8"))
    q = np.asarray(pre.filter(ImageFilter.GaussianBlur(6))).astype(float) / (np.asarray(al.filter(ImageFilter.GaussianBlur(6))).astype(float)[..., None] / 255 + 1e-3)
    a[..., :3] = np.where(w > 0.02, a[..., :3], q.clip(0, 255)); return Image.fromarray(a.astype("uint8"))
def sheet(names, out):
    s = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    for i, n in enumerate(names):
        if n == "zare": # mekka bila zare, barvi ji hra
            y, x = np.mgrid[0:512, 0:512]; d = np.hypot(x - 255.5, y - 255.5) / 250; g = np.full((512, 512, 4), 255, "uint8"); g[..., 3] = (255 * np.clip(1 - d, 0, 1) ** 2.2).astype("uint8"); im = Image.fromarray(g)
        else: im = solid(Image.open(f"strom/listy/{n}.png"))
        s.paste(im, (i % 2 * 512, i // 2 * 512))
    s.save(out)
sheet(["listi1", "listi2", "houby", "zare"], "strom/dily_1.png")
sheet(["deska", "obruc", "obruc_velka"], "strom/dily_2.png")
