"""Slozi plany/foto_<id>.png po ctyrech na archy 1024x648 (plany/arch_1.png ...). Poradi = dilky.txt."""
import os, sys
import bpy, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nastroje as T
from ikony import uloz
V = os.path.join(T.KOREN, "plany"); ids = [r[1:].split("|")[0] for r in open(os.path.join(V, "dilky.txt"), encoding="utf-8") if r.startswith("#")]
for n in range(0, len(ids), 4):
    A = np.zeros((648, 1024, 3), np.uint8)
    for i, id in enumerate(ids[n:n + 4]):
        im = bpy.data.images.load(os.path.join(V, f"foto_{id}.png")); im.scale(512, 324); a = np.empty(512 * 324 * 4, np.float32); im.pixels.foreach_get(a); A[i // 2 * 324:i // 2 * 324 + 324, i % 2 * 512:i % 2 * 512 + 512] = np.clip(np.round(a.reshape(324, 512, 4)[::-1, :, :3] * 255), 0, 255)
    uloz(os.path.join(V, f"arch_{n // 4 + 1}.png"), A)
print("ARCHY", len(ids))
