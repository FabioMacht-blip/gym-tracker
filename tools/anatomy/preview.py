import sys, struct, zlib, numpy as np
from PIL import Image
data = zlib.decompress(open(sys.argv[1],'rb').read(), -15)
assert data[:4] == b'ANAT'
ver, n = struct.unpack_from('<HH', data, 4); off = 8; groups = {}
for _ in range(n):
    L = data[off]; off += 1; name = data[off:off+L].decode(); off += L
    v, t = struct.unpack_from('<II', data, off); off += 8
    pos = np.frombuffer(data, '<f4', v*3, off).reshape(-1,3); off += v*12
    nrm = np.frombuffer(data, 'i1', v*4, off).reshape(-1,4)[:, :3] / 127.0; off += v*4
    it = '<u2' if v < 65536 else '<u4'; sz = 2 if v < 65536 else 4
    idx = np.frombuffer(data, it, t*3, off).reshape(-1,3).astype(np.int64); off += t*3*sz
    groups[name] = (pos, nrm, idx)
assert off == len(data), (off, len(data))
hi = set(sys.argv[3].split(',')) if len(sys.argv) > 3 else set()
W, H = 420, 900
def render(back):
    img = np.zeros((H, W, 3)) + np.array([11, 11, 15]) / 255; zb = np.full((H, W), -1e9)
    light = np.array([0.3, 0.5, 1.0]); light /= np.linalg.norm(light)
    for name, (pos, nrm, idx) in groups.items():
        if name == 'skin': continue
        p = pos.copy(); nn = nrm.copy()
        if back: p[:, [0, 2]] *= -1; nn[:, [0, 2]] *= -1
        base = {'bone': (0.85, 0.82, 0.72), 'muscle': (0.55, 0.22, 0.2)}.get(name, (0.62, 0.24, 0.22))
        if name in hi: base = (0.78, 1.0, 0.24)
        sx = (p[:, 0] / 0.9 + 0.5) * W; sy = (0.5 - p[:, 1] / 1.85) * H * 0.98 + 8
        shade = np.clip(nn @ light, 0, 1) * 0.8 + 0.2
        for a, b, c in idx:
            xs = sx[[a, b, c]]; ys = sy[[a, b, c]]
            x0, x1 = int(max(xs.min(), 0)), int(min(xs.max() + 1, W)); y0, y1 = int(max(ys.min(), 0)), int(min(ys.max() + 1, H))
            if x0 >= x1 or y0 >= y1: continue
            gx, gy = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
            d = (ys[1]-ys[2])*(xs[0]-xs[2]) + (xs[2]-xs[1])*(ys[0]-ys[2])
            if abs(d) < 1e-9: continue
            w0 = ((ys[1]-ys[2])*(gx-xs[2]) + (xs[2]-xs[1])*(gy-ys[2])) / d
            w1 = ((ys[2]-ys[0])*(gx-xs[2]) + (xs[0]-xs[2])*(gy-ys[2])) / d
            w2 = 1 - w0 - w1
            m = (w0 >= 0) & (w1 >= 0) & (w2 >= 0)
            if not m.any(): continue
            z = w0*p[a, 2] + w1*p[b, 2] + w2*p[c, 2]
            s = w0*shade[a] + w1*shade[b] + w2*shade[c]
            sub = zb[y0:y1, x0:x1]; upd = m & (z > sub)
            sub[upd] = z[upd]; img[y0:y1, x0:x1][upd] = np.outer(s[upd], base)
    return (np.clip(img, 0, 1) * 255).astype(np.uint8)
Image.fromarray(np.concatenate([render(False), render(True)], axis=1)).save(sys.argv[2])
print({k: len(v[2]) for k, v in groups.items()})
