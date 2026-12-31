"""把文生图返回的“伪透明”原图抠成真透明 PNG。

用法：
    python tools/matte.py <mode> <src> <dst> [--height 420]

mode:
    green  青色/绿色噪点底（模型最常见的“透明底”）
    white  白色底 + 噪点
    alpha  自带 alpha 通道（只需清理边缘与杂点）
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi


def _finish(a, char_mask, dst, height, grow_done=0):
    """char_mask: 前景布尔掩码（True=保留）。羽化 alpha、回填边缘颜色并缩放保存。"""
    alpha = ndi.gaussian_filter(char_mask.astype(np.float32), sigma=1.0)
    alpha = np.clip((alpha - 0.18) / 0.78, 0.0, 1.0)
    core = alpha > 0.55
    idx = ndi.distance_transform_edt(~core, return_distances=False, return_indices=True)
    fg = a[idx[0], idx[1]]
    rgba = np.dstack([fg, alpha * 255.0]).round().astype(np.uint8)
    out = Image.fromarray(rgba, "RGBA")
    ab = out.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox()
    if ab is not None:
        out = out.crop(ab)
    nh = height
    nw = max(1, round(out.width * nh / out.height))
    out = out.resize((nw, nh), Image.LANCZOS)
    out.save(dst)
    print("saved %s  %s" % (dst, out.size))


def _keep_main(char_mask, min_ratio=0.004, min_px=600):
    lab, n = ndi.label(char_mask)
    if n == 0:
        return char_mask
    sizes = ndi.sum(char_mask, lab, index=np.arange(1, n + 1))
    total = char_mask.size
    keep = np.zeros(n + 1, bool)
    keep[1:] = (sizes >= max(min_px, total * min_ratio))
    return keep[lab]


def matte_green(src, dst, height, pad=0):
    im = Image.open(src).convert("RGB")
    w0, h0 = im.size
    im = im.crop((pad, pad, w0 - pad, h0 - pad))
    a = np.array(im).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    bg = (g >= 240) & (r <= 185)
    black = (r <= 20) & (g <= 20) & (b <= 20)
    bg2 = ndi.binary_propagation(bg, mask=bg | black)
    bg2 = ndi.binary_dilation(bg2, iterations=2)
    char = ~bg2
    char = _keep_main(char)
    _finish(a, char, dst, height)


def matte_white(src, dst, height, thresh=230, spread=30, grow=2):
    a = np.array(Image.open(src).convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mn = np.minimum(np.minimum(r, g), b)
    mx = np.maximum(np.maximum(r, g), b)
    white = (mn >= thresh) & (mx - mn <= spread)
    seed = np.zeros_like(white)
    seed[:4, :] = seed[-4:, :] = seed[:, :4] = seed[:, -4:] = True
    bg = ndi.binary_propagation(seed & white, mask=white)
    # 白底图边缘常残留一圈绿幕抖动色（纯青 / 亮绿），一并抠掉
    dither = (g >= 240) & (r <= 180)
    bg = bg | dither
    bg = ndi.binary_dilation(bg, iterations=grow)
    char = ~bg
    char = _keep_main(char)
    _finish(a, char, dst, height)


def matte_alpha(src, dst, height, cut=0.06, grow=1):
    im = Image.open(src).convert("RGBA")
    arr = np.array(im).astype(np.float32)
    a = arr[..., :3]
    al = arr[..., 3] / 255.0
    char = al > cut
    # 清掉孤立杂点，再按掩码重新羽化
    char = _keep_main(char, min_ratio=0.0008, min_px=200)
    if grow:
        char = ndi.binary_erosion(char, iterations=grow)
    _finish(a, char, dst, height)


def main():
    args = sys.argv[1:]
    if len(args) < 3:
        print(__doc__)
        return
    mode, src, dst = args[0], args[1], args[2]
    height = 420
    pad = 0
    i = 3
    while i < len(args):
        if args[i] == "--height":
            height = int(args[i + 1])
            i += 2
        elif args[i] == "--pad":
            pad = int(args[i + 1])
            i += 2
        else:
            i += 1
    if mode == "green":
        matte_green(src, dst, height, pad)
    elif mode == "white":
        matte_white(src, dst, height)
    elif mode == "alpha":
        matte_alpha(src, dst, height)
    else:
        print("unknown mode", mode)


if __name__ == "__main__":
    main()
