"""Small signed-distance painter: crisp shapes, bevels and glows for the interface art."""
import numpy as np
from PIL import Image
def hexc(h): return np.array([int(h[i:i+2], 16) / 255 for i in (0, 2, 4)])
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
class Pic:
    def __init__(s, w, h, ss=2, span=None): # span: half-height in shape units; None = pixels
        s.w, s.h, s.ss = w, h, ss; y, x = np.mgrid[0:h * ss, 0:w * ss].astype(np.float32); x = (x + .5) / ss; y = (y + .5) / ss; s.u = 1.
        if span: s.u = 2 * span / h; x = (x - w / 2) * s.u; y = (y - h / 2) * s.u
        s.x, s.y = x, y; s.c = np.zeros((h * ss, w * ss, 3)); s.a = np.zeros((h * ss, w * ss))
    def cov(s, d): return np.clip(.5 - d / (s.u / s.ss), 0, 1) # d in shape units
    def put(s, m, col): # normal blending, col rgb or HxWx3
        m = np.clip(m, 0, 1); col = hexc(col) if isinstance(col, str) else col; a = m + s.a * (1 - m); s.c = np.where(a[..., None] > 1e-5, (col * m[..., None] + s.c * (s.a * (1 - m))[..., None]) / np.maximum(a, 1e-5)[..., None], s.c); s.a = a
    def add(s, m, col): col = hexc(col) if isinstance(col, str) else col; s.c = np.clip(s.c + col * m[..., None], 0, 1)
    def glow(s, d, col, r, k=.8): s.put(k * np.exp(-np.maximum(d, 0) / r) * (d < r * 5), col)
    def metal(s, d, top='fff0c0', mid='d9a04a', low='6a3c12', ph=0.): # bevelled gold inside d<0
        gy, gx = np.gradient(d); n = np.hypot(gx, gy) + 1e-6; l = np.clip(-(gx * -.5 + gy * -.86) / n * sm(-6 * s.u, 0, d) * -1, -1, 1); t = .5 + .5 * l * 1 + .10 * np.sin((s.x + s.y * .6) / s.u * .06 + ph); t = np.clip(t, 0, 1)[..., None]
        col = np.where(t > .5, hexc(mid) + (hexc(top) - hexc(mid)) * (t - .5) * 2, hexc(low) + (hexc(mid) - hexc(low)) * t * 2); s.put(s.cov(d), col)
    def save(s, f):
        k = s.ss; a = s.a.reshape(s.h, k, s.w, k).mean((1, 3)); c = (s.c * s.a[..., None]).reshape(s.h, k, s.w, k, 3).mean((1, 3)) / np.maximum(a, 1e-4)[..., None]; Image.fromarray((np.clip(np.dstack([c, a]), 0, 1) * 255 + .5).astype(np.uint8)).save(f)
def circ(x, y, r): return np.hypot(x, y) - r
def poly(x, y, P):
    P = np.asarray(P, float); d = np.full(x.shape, 1e9); s = np.ones(x.shape); j = len(P) - 1
    for i in range(len(P)):
        ex, ey = P[j] - P[i]; wx, wy = x - P[i][0], y - P[i][1]; t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey + 1e-12), 0, 1); d = np.minimum(d, (wx - ex * t) ** 2 + (wy - ey * t) ** 2)
        c1, c2, c3 = y >= P[i][1], y < P[j][1], ex * wy > ey * wx; s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s); j = i
    return s * np.sqrt(d)
def line(x, y, a, b, r0, r1=None):
    r1 = r0 if r1 is None else r1; ex, ey = b[0] - a[0], b[1] - a[1]; t = np.clip(((x - a[0]) * ex + (y - a[1]) * ey) / (ex * ex + ey * ey + 1e-12), 0, 1); return np.hypot(x - a[0] - ex * t, y - a[1] - ey * t) - (r0 + (r1 - r0) * t)
def rbox(x, y, hw, hh, r): qx, qy = np.abs(x) - hw + r, np.abs(y) - hh + r; return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
def cut(a, b): return np.maximum(a, -b)
U = lambda *d: np.minimum.reduce(d)
def rot(x, y, a): c, s = np.cos(a), np.sin(a); return x * c + y * s, -x * s + y * c
def bez(p, n=14):
    out = []
    for a, b, c in p:
        for t in np.linspace(0, 1, n, endpoint=False): out.append(tuple(np.array(a) * (1 - t) ** 2 + 2 * np.array(b) * t * (1 - t) + np.array(c) * t * t))
    return out
def crescent(x, y, r, off=.45, k=.86, a=0.): u, v = rot(x, y, a); return cut(circ(u, v, r), circ(u - off * r, v, r * k))
def star4(x, y, r, w=.28): return poly(x, y, [(r * (1 if i % 2 == 0 else w) * np.cos(i * np.pi / 4), r * (1 if i % 2 == 0 else w) * np.sin(i * np.pi / 4)) for i in range(8)])
