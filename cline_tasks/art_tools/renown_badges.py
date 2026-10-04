"""Cut the 15 Renown rank badges out of the reference sheet into game icons.

python3 cline_tasks/art_tools/renown_badges.py <sheet.png>
Writes assets/ui/renown/rank_NN_<id>_{32,64,96}.png (transparent, nearest-friendly).
Re-run with a redrawn sheet (same 5 x 3 layout, black background) to replace them.
"""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

IDS = ["wood", "bronze", "silver", "gold", "crystal", "diamond", "emerald", "ruby", "sapphire",
       "obsidian", "void", "iron", "ascendant", "star", "crown"]
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "renown")


def remove_watermark(a):
    """The reference sheet has an orange crayon mark in its bottom-right corner."""
    h, w, _ = a.shape
    y0, x0 = int(h * 0.85), int(w * 0.915)
    reg = a[y0:, x0:].astype(int)
    r, g, b = reg[..., 0], reg[..., 1], reg[..., 2]
    crayon = (r > 90) & (b < 100) & (g < 0.62 * r)
    crayon = ndimage.binary_dilation(crayon, iterations=3)
    reg[crayon] = 0
    a[y0:, x0:] = reg
    return a


def main(sheet):
    a = np.asarray(Image.open(sheet).convert("RGB")).copy()
    a = remove_watermark(a)
    fg = a.max(axis=2) > 18
    lab, _ = ndimage.label(ndimage.binary_dilation(fg, iterations=6))
    boxes = [s for s in ndimage.find_objects(lab) if s[0].stop - s[0].start > 60 and s[1].stop - s[1].start > 60]
    boxes.sort(key=lambda s: (s[0].start // (a.shape[0] // 3), s[1].start))
    assert len(boxes) == 15, f"expected 15 badges, found {len(boxes)}"
    os.makedirs(OUT, exist_ok=True)
    for i, s in enumerate(boxes):
        crop = a[s].copy()
        alpha = (crop.max(axis=2) > 18).astype(np.uint8) * 255
        # keep only the biggest connected shape (drops stray specks)
        lab2, n = ndimage.label(alpha > 0)
        if n > 1:
            sizes = ndimage.sum(alpha > 0, lab2, range(1, n + 1))
            keep = np.isin(lab2, [k + 1 for k, v in enumerate(sizes) if v > 0.02 * sizes.max()])
            alpha = alpha * keep
        rgba = np.dstack([crop, alpha]).astype(np.uint8)
        img = Image.fromarray(rgba, "RGBA")
        side = max(img.size)
        sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        sq.paste(img, ((side - img.width) // 2, (side - img.height) // 2))
        for px in (32, 64, 96):
            small = sq.resize((px, px), Image.BOX)
            arr = np.asarray(small).copy()
            arr[..., 3] = np.where(arr[..., 3] > 110, 255, 0)
            rgb = Image.fromarray(arr[..., :3]).quantize(28, method=Image.MEDIANCUT).convert("RGB")
            out = np.dstack([np.asarray(rgb), arr[..., 3]]).astype(np.uint8)
            Image.fromarray(out, "RGBA").save(os.path.join(OUT, f"rank_{i + 1:02d}_{IDS[i]}_{px}.png"))
    print(f"wrote {15 * 3} badge files to {os.path.normpath(OUT)}")


if __name__ == "__main__":
    main(sys.argv[1])
