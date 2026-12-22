import sys, numpy as np; sys.path.insert(0, '/root/ui')
from sd import *
O = '/root/w/ui/'
def nz(p, k, seed): r = np.random.default_rng(seed); return np.asarray(Image.fromarray(r.random((k, k)).astype(np.float32)).resize((p.w * p.ss, p.h * p.ss), Image.BICUBIC)) - .5
def chamfer(x, y, hw, hh, c): return np.maximum(rbox(x, y, hw, hh, 0.), (np.abs(x) + np.abs(y) - (hw + hh - c)) / 1.41421)
def glass(p, d, top, low, seed=1, edge='7a2fc0'):
    t = np.clip(p.y / p.h, 0, 1)[..., None]; col = hexc(top) * (1 - t) + hexc(low) * t; col = col * (1 + .5 * nz(p, 7, seed) + .25 * nz(p, 24, seed + 1))[..., None]; col = col + hexc(edge) * (.35 * np.exp(np.minimum(d, 0) / 12))[..., None]; p.put(p.cov(d), np.clip(col, 0, 1))
def panel(name, S, top, low, orn=True, alpha=1.):
    p = Pic(S, S, 2); x, y = p.x - S / 2, p.y - S / 2; h = S / 2 - 10; d = chamfer(x, y, h, h, 22); p.put(.55 * np.exp(-np.maximum(d, 0) / 3.2), '05020c'); glass(p, d, top, low); p.a = p.a * alpha
    p.metal(np.abs(d + 1.6) - 1.7); p.metal(np.abs(d + 9) - .6, 'e8c890', '9a6a30', '5a3414')
    if orn:
        ax, ay = np.abs(x), np.abs(y); u, v = h - ax, h - ay # corner space: both grow inwards
        k = U(line(u, v, (11, 34), (11, 64), 1.6, .3), line(u, v, (34, 11), (64, 11), 1.6, .3)); cr = np.abs(circ(u - 23, v - 23, 9.5)) - 1.5; cr = cut(cr, (u + v - 40) * -1 - 0) if False else cr
        dm = (np.abs(u - 23) + np.abs(v - 23)) / 1.414 - 4.2; sp = U(line(u, v, (30, 30), (42, 42), 1.8, .3), line(u, v, (15, 23), (15, 40), 1.3, .3), line(u, v, (23, 15), (40, 15), 1.3, .3)); p.metal(U(k, cr, sp)); p.glow(dm, 'ff3df2', 3, .8); p.put(p.cov(dm), 'ff9af8')
    p.save(O + name)
panel('panel.png', 192, '2a1552', '0d0620'); panel('panel_soft.png', 192, '1c0f3a', '0a0518', False, .86)
def button(name, fill, low, rim, glow, k=1., gem='ff3df2'):
    W, H = 200, 72; p = Pic(W, H, 2); x, y = p.x, p.y; m = 7; t = 26; d = poly(x, y, [(m, H / 2), (m + t, m), (W - m - t, m), (W - m, H / 2), (W - m - t, H - m), (m + t, H - m)])
    if glow: p.glow(d, glow, 3.6, .95)
    p.put(.5 * np.exp(-np.maximum(d, 0) / 2.5), '05020c'); glass(p, d, fill, low, 3, rim[1]); p.add(.20 * k * sm(H * .5, m, y) * p.cov(d + 5) * (y < H * .47), 'ffffff')
    p.metal(np.abs(d + 1.3) - 1.4, *rim); p.put(p.cov(np.abs(d + 6.5) - .45) * .55, rim[1])
    for cx in (m + 17, W - m - 17): g = (np.abs(x - cx) + np.abs(y - H / 2)) / 1.414 - 3.6; p.glow(g, gem, 2.4, .7 * k); p.put(p.cov(g) * (.4 + .6 * k), gem)
    p.a *= (.55 + .45 * k); p.save(O + name)
G = ('fff0c0', 'd9a04a', '6a3c12')
button('btn_normal.png', '4a2288', '1b0b3a', G, None); button('btn_hover.png', '6a30b8', '26104e', G, '7a2fff'); button('btn_pressed.png', 'ff5df5', '8a1290', ('ffffff', 'ffb0f8', 'a02098'), 'ff3df2', 1., 'ffffff'); button('btn_disabled.png', '2a2040', '14101f', ('9a8fb0', '5a5070', '2a2438'), None, .25, '6a6080')
button('btn_selected.png', '1d6f90', '0c2a48', ('e0fdff', '3de1ff', '0e5a78'), '3de1ff', 1., '9ff4ff')
# item slot: pale, so the rarity colour can tint it
for nm, sel in (('slot.png', 0), ('slot_sel.png', 1)):
    S = 96; p = Pic(S, S, 2); x, y = p.x - S / 2, p.y - S / 2; d = chamfer(x, y, 40, 40, 11)
    if sel: p.glow(d, 'ffffff', 3., 1.)
    r = np.clip(np.hypot(x, y) / 56, 0, 1)[..., None]; p.put(p.cov(d), (hexc('6a6478') * (1 - r) + hexc('14101e') * r) * (1.25 if sel else .9)); p.metal(np.abs(d + 1.8) - 1.9, 'ffffff', 'c8c4d0', '4a4658'); p.put(p.cov(np.abs(d + 7) - .5) * .5, 'ffffff')
    for sx in (-1, 1):
        for sy in (-1, 1): p.metal((np.abs(x - sx * 34.5) + np.abs(y - sy * 34.5)) / 1.414 - 3.2, 'ffffff', 'e8e4f0', '6a6678')
    p.save(O + nm)
# bars: dark groove with a gold edge; pale glossy fill to tint
def shape(x, y, W, H, m, t): return poly(x, y, [(m, H / 2), (m + t, m), (W - m - t, m), (W - m, H / 2), (W - m - t, H - m), (m + t, H - m)])
W, H = 128, 32; p = Pic(W, H, 3); d = shape(p.x, p.y, W, H, 2.5, 11); p.put(.6 * np.exp(-np.maximum(d, 0) / 1.5), '05020c'); t = (p.y / H)[..., None]; p.put(p.cov(d), hexc('07030f') * (1 - t) + hexc('2a1845') * t); p.metal(np.abs(d + 1.2) - 1.3); p.save(O + 'bar_frame.png')
p = Pic(W, H, 3); d = shape(p.x, p.y, W, H, 5.4, 9); t = p.y / H; col = .50 + .50 * sm(.95, .30, t) ; col = col + .35 * sm(.10, .28, t) * sm(.48, .34, t); p.put(p.cov(d), np.dstack([np.clip(col, 0, 1)] * 3)); p.save(O + 'bar_fill.png')
# boss bar: wide frame with horns and a skull-like gem
W, H = 640, 96; p = Pic(W, H, 2); x, y = p.x - W / 2, p.y; ax = np.abs(x); d = poly(ax, y, [(-20, 50), (272, 50), (290, 63), (272, 76), (-20, 76)]); p.put(.6 * np.exp(-np.maximum(d, 0) / 2.5), '05020c'); p.put(p.cov(d), '0c0518'); p.metal(np.abs(d) - 1.7)
w = poly(ax, y, bez([((288, 63), (306, 50), (312, 22)), ((312, 22), (300, 44), (272, 47)), ((272, 47), (282, 54), (288, 63))])); w2 = poly(ax, y, bez([((288, 63), (300, 72), (302, 90)), ((302, 90), (292, 80), (272, 79)), ((272, 79), (282, 72), (288, 63))])); w3 = U(line(ax, y, (30, 44), (150, 44), 1.3, .3), line(ax, y, (30, 81), (120, 81), 1.2, .3)); p.metal(U(w, w2, w3))
g = (ax + np.abs(y - 81)) / 1.414 - 7; p.metal(np.abs(g) - 1.6); p.glow(g + 1, 'ff3d5a', 4, .7); p.put(p.cov(g + 1.5), 'ff7a8a'); p.save(O + 'boss_frame.png')
# banner: dark brush with gold lines that fade out
W, H = 1024, 160; p = Pic(W, H, 1); x, y = np.abs(p.x - W / 2) / (W / 2), p.y; fade = sm(1., .25, x); p.put(.72 * fade * np.exp(-((y - 80) / 46) ** 4), '0c0520')
for yy in (30, 130): p.put(sm(1., .1, x) * p.cov(np.abs(y - yy) - 1.1), 'e8bc70'); p.put(.6 * sm(.8, 0., x) * p.cov(np.abs(y - yy - (6 if yy < 80 else -6)) - .5), 'e8bc70')
for yy in (30, 130): g = (np.abs(p.x - W / 2) + np.abs(y - yy)) / 1.414 - 6; p.glow(g, 'ff3df2', 5, .8); p.metal(g); p.put(p.cov(g + 2.6), 'ff9af8')
p.save(O + 'banner.png')
# divider under headings
W, H = 512, 32; p = Pic(W, H, 2); ax = np.abs(p.x - W / 2); p.metal(line(ax, p.y, (22, 16), (250, 16), 1.5, .15)); p.metal(line(ax, p.y, (26, 20.5), (150, 20.5), .8, .1)); g = (ax + np.abs(p.y - 16)) / 1.414 - 6; p.glow(g, 'ff3df2', 3.5, .8); p.metal(np.abs(g) - 1.4); p.put(p.cov(g + 1.8), 'ffb0fa'); g = (np.abs(ax - 18) + np.abs(p.y - 16)) / 1.414 - 2.4; p.metal(g); p.save(O + 'divider.png')
# round frames: touch buttons and the portrait
def ring(name, S, rim, fill, low, orn):
    p = Pic(S, S, 2, 1.); r = np.hypot(p.x, p.y); R = .84; d = r - R; p.put(.6 * np.exp(-np.maximum(d, 0) / .03), '05020c')
    if fill: t = np.clip(r / R, 0, 1)[..., None]; p.put(p.cov(d), hexc(fill) * (1 - t ** 1.5) + hexc(low) * t ** 1.5); p.put(.16 * p.cov(circ(p.x, p.y + .32, .55)) * sm(.1, -.75, p.y), 'ffffff')
    p.metal(np.abs(d + .015) - .035, *rim); p.put(p.cov(np.abs(d + .10) - .006) * .7, rim[1]); a = np.arctan2(p.y, p.x)
    if orn:
        for i in range(orn):
            b = 2 * np.pi * i / orn - np.pi / 2; u, v = rot(p.x, p.y, b); g = poly(u, v, [(R - .10, 0), (R, -.055), (R + .13, 0), (R, .055)]); p.metal(g, *rim); 
            for s_ in (-1, 1): uu, vv = rot(p.x, p.y, b + s_ * .13); p.metal(circ(uu - R - .015, vv, .022), *rim)
    p.save(O + name)
ring('round.png', 160, G, '4a2590', '12072a', 4); ring('round_on.png', 160, ('ffffff', 'ffb0f8', 'a02098'), 'ff6df6', '7a1088', 4); ring('portrait_ring.png', 224, G, None, None, 8); ring('stick.png', 224, G, '1c0f3a', '0a0518', 8)
S = 64; p = Pic(S, S, 3, 1.); r = np.hypot(p.x, p.y) - .72; p.put(.5 * np.exp(-np.maximum(r, 0) / .05), '05020c'); p.put(p.cov(r), '2a1250'); p.metal(np.abs(r) - .09); p.save(O + 'badge.png')
# low health: blood at the edges of the screen
W, H = 512, 288; p = Pic(W, H, 1); n = nz(p, 30, 9); d = np.maximum(np.abs(p.x / W * 2 - 1) ** 2.2, np.abs(p.y / H * 2 - 1) ** 2.2); q = sm(.45, 1.08, np.hypot((p.x / W * 2 - 1) ** 2, (p.y / H * 2 - 1) ** 2) + .22 * n); p.put(q, hexc('c00a35') * np.ones((H, W, 3))); p.save(O + 'vignette.png')
S = 44; p = Pic(S, S, 3, 1.); r = np.hypot(p.x, p.y); d = r - .80; p.glow(d, '3de1ff', .07, .8); t = np.clip(r / .8, 0, 1)[..., None]; p.put(p.cov(d), hexc('d8fbff') * (1 - t) + hexc('1680a8') * t); p.metal(np.abs(d + .05) - .09); p.save(O + 'knob_small.png')
ring('knob.png', 96, ('e0fdff', '3de1ff', '0e5a78'), '8af2ff', '1680a8', 0)
