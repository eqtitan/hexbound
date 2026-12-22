import sys, numpy as np; sys.path.insert(0, '/root/ui')
from sd import *
O = '/root/w/ui/'; pi = np.pi
def icon(name, fn, top, low, glow, S=128):
    p = Pic(S, S, 3, 1.12); r = fn(p); r = r if isinstance(r, tuple) else (r, None); d, inner = r; p.glow(d, glow, .07, .85); gy, gx = np.gradient(d); n = np.hypot(gx, gy) + 1e-6; l = (gx * .5 + gy * .86) / n * sm(-.10, 0, d); t = np.clip((p.y + .8) / 1.6, 0, 1)[..., None]; col = hexc(top) * (1 - t) + hexc(low) * t; col = np.clip(col * (1 - .45 * l)[..., None] + .25 * np.clip(-l, 0, 1)[..., None], 0, 1); p.put(p.cov(d - .02), hexc(low) * .25); p.put(p.cov(d), col)
    if inner is not None: p.put(p.cov(inner), hexc(low) * .22)
    p.save(O + 'ic_' + name + '.png')
def fire(p):
    x, y = p.x, p.y; f = poly(x, y, bez([((.05, -.86), (.10, -.45), (.42, -.18)), ((.42, -.18), (.72, .16), (.48, .54)), ((.48, .54), (.26, .84), (-.04, .82)), ((-.04, .82), (-.48, .80), (-.58, .38)), ((-.58, .38), (-.62, .02), (-.36, -.22)), ((-.36, -.22), (-.34, .02), (-.18, .06)), ((-.18, .06), (-.30, -.42), (.05, -.86))])); i = poly(x, y, bez([((.06, .02), (.10, .22), (.24, .36)), ((.24, .36), (.30, .62), (.0, .70)), ((.0, .70), (-.32, .64), (-.24, .36)), ((-.24, .36), (.02, .28), (.06, .02))])); return f, i
def frost(p):
    d = np.full(p.x.shape, 9.)
    for k in range(6):
        u, v = rot(p.x, p.y, k * pi / 3 + pi / 6); v = np.abs(v); d = U(d, line(u, v, (0, 0), (.80, 0), .055, .02), line(u, v, (.34, 0), (.54, .20), .042, .015), line(u, v, (.56, 0), (.70, .14), .036, .012))
    return U(d, poly(p.x, p.y, [(.2 * np.cos(k * pi / 3), .2 * np.sin(k * pi / 3)) for k in range(6)]))
def chain(p):
    P = [(-.70, -.46), (-.16, -.30), (-.34, .10), (.30, .02), (.10, .50), (.70, .52)]; d = np.full(p.x.shape, 9.)
    for a, b in zip(P, P[1:]): d = U(d, line(p.x, p.y, a, b, .055, .045))
    return U(d, star4(p.x + .70, p.y + .46, .30), star4(p.x - .30, p.y - .02, .24), star4(p.x - .70, p.y - .52, .30))
def jump(p):
    x = np.abs(p.x); return U(poly(x, p.y, [(-.01, -.80), (.42, -.26), (.42, -.02), (0, -.46), (-.01, -.46)]), poly(x, p.y, [(-.01, -.28), (.42, .26), (.42, .50), (0, .06), (-.01, .06)]), poly(x, p.y, [(-.01, .30), (.22, .58), (.22, .74), (0, .50), (-.01, .50)]))
def dodge(p):
    x, y = p.x, p.y; h = poly(x, y, [(.10, -.55), (.80, 0), (.10, .55), (.30, 0)]); return U(h, line(x, y, (.12, 0), (-.78, 0), .07, .01), line(x, y, (-.02, -.30), (-.62, -.30), .055, .01), line(x, y, (-.02, .30), (-.50, .30), .055, .01))
def lock(p):
    r = np.hypot(p.x, p.y); d = np.abs(r - .52) - .055
    for k in range(4): u, v = rot(p.x, p.y, k * pi / 2); d = U(d, poly(u, v, [(.34, 0), (.52, -.07), (.88, 0), (.52, .07)]))
    return U(d, star4(p.x, p.y, .22, .4))
def flask(p):
    x, y = np.abs(p.x), p.y; b = U(circ(p.x, y - .26, .50), rbox(p.x, y + .36, .15, .36, .02)); rim = rbox(p.x, y + .66, .25, .07, .04); liq = np.maximum(circ(p.x, y - .26, .38), -(y - .12 - .05 * np.sin(p.x * 9))); return U(b, rim), np.maximum(circ(p.x, y - .26, .39), (y - .12 - .05 * np.sin(p.x * 9)))
def eye(p):
    a = np.maximum(circ(p.x, p.y - .62, 1.02), circ(p.x, p.y + .62, 1.02)); d = cut(a, a + .13); r = np.hypot(p.x, p.y); return U(d, cut(circ(p.x, p.y, .27), star4(p.x, p.y, .20, .35)))
def pause(p): return U(poly(p.x, p.y, [(-.42, -.62), (-.12, -.46), (-.12, .62), (-.42, .46)]), poly(p.x, p.y, [(.12, -.62), (.42, -.46), (.42, .62), (.12, .46)]))
def coin(p): r = circ(p.x, p.y, .78); return r, U(np.abs(circ(p.x, p.y, .62)) - .03, crescent(p.x + .06, p.y, .40, .42, .86))
def scroll(p):
    b = poly(p.x, p.y, [(-.46, -.62), (.46, -.62), (.46, .62), (-.46, .62)]); e = U(rbox(p.x, p.y + .66, .62, .12, .12), rbox(p.x, p.y - .66, .62, .12, .12)); return U(b, e), U(poly(p.x, p.y, [(-.10, -.42), (.10, -.42), (.05, .10), (-.05, .10)]), circ(p.x, p.y - .30, .09))
def hatp(p):
    c = poly(p.x, p.y, bez([((-.42, .34), (-.24, -.30), (.02, -.62)), ((.02, -.62), (.24, -.92), (.62, -.62)), ((.62, -.62), (.30, -.58), (.26, -.40)), ((.26, -.40), (.36, .0), (.44, .34)), ((.44, .34), (0, .46), (-.42, .34))])); b = np.hypot(p.x / .92, (p.y - .44) / .24); return U(c, (b - 1) * .24), poly(p.x, p.y, [(-.40, .16), (.40, .16), (.44, .32), (-.44, .32)])
def book(p):
    x = np.abs(p.x); pg = poly(x, p.y, bez([((-.01, -.46), (.34, -.70), (.84, -.52)), ((.84, -.52), (.84, 0), (.84, .50)), ((.84, .50), (.34, .32), (-.01, .58)), ((-.01, .58), (-.01, 0), (-.01, -.46))])); return pg, U(np.maximum(x - .025, np.abs(p.y - .06) - .50), star4(x - .44, p.y + .04, .24, .3))
def cog(p):
    r = np.hypot(p.x, p.y); d = circ(p.x, p.y, .54)
    for k in range(8): u, v = rot(p.x, p.y, k * pi / 4); d = U(d, poly(u, v, [(.40, -.15), (.80, -.08), (.80, .08), (.40, .15)]))
    return cut(d, circ(p.x, p.y, .26))
def house(p): return U(poly(p.x, p.y, [(-.82, .02), (0, -.76), (.82, .02), (.66, .10), (0, -.50), (-.66, .10)]), poly(p.x, p.y, [(-.54, .10), (0, -.38), (.54, .10), (.54, .72), (-.54, .72)])), poly(p.x, p.y, [(-.14, .72), (-.14, .26), (0, .12), (.14, .26), (.14, .72)])
def door(p): return U(cut(rbox(p.x + .16, p.y, .52, .76, .05), rbox(p.x + .16, p.y, .38, .62, .03)), line(p.x, p.y, (-.20, 0), (.50, 0), .07), poly(p.x, p.y, [(.42, -.28), (.86, 0), (.42, .28)]))
def play_(p): return poly(p.x, p.y, [(-.42, -.66), (.70, 0), (-.42, .66), (-.22, 0)])
def skull(p):
    x = np.abs(p.x); h = U(circ(p.x, p.y + .16, .58), rbox(p.x, p.y - .44, .32, .26, .08)); return h, U(circ(x - .24, p.y + .08, .16), poly(x, p.y, [(-.01, .14), (.08, .30), (-.01, .30)]), np.maximum(np.abs(x - .11) - .022, np.abs(p.y - .56) - .13))
def moon(p): return U(crescent(p.x, p.y, .74, .46, .84, 0.), star4(p.x - .36, p.y, .26, .3))
def pip(p): return (np.abs(p.x) + np.abs(p.y)) / 1.414 - .46
W_ = ('ffffff', 'cdb8ff', '7a3dff')
for a in (('fire', fire, 'fff3b0', 'ff4a1c', 'ff5a1c'), ('nova', frost, 'ffffff', '5ad8ff', '3de1ff'), ('chain', chain, 'ffe0ff', 'e04aff', 'ff3df2'), ('jump', jump, *W_), ('dodge', dodge, 'ffffff', 'b8ffe0', '2fe0a0'), ('lock', lock, 'fff3d0', 'ffb84a', 'ff9f1c'), ('potion', flask, 'ffd0dc', 'ff3d6a', 'ff2050'), ('view', eye, *W_), ('pause', pause, *W_), ('gold', coin, 'fff0b0', 'e09a28', 'b06a10'),
          ('quest', scroll, 'fff0d0', 'd9a05a', 'ff9f1c'), ('gear', hatp, 'f0d8ff', 'a04aff', 'a02aff'), ('book', book, 'fff0d8', 'd8a868', 'ff3df2'), ('settings', cog, 'ffffff', 'a8b8e0', '3d7aff'), ('village', house, 'fff0d0', 'ffb060', 'ff9f1c'), ('exit', door, 'ffffff', 'ff9ab0', 'ff3d6a'), ('play', play_, 'ffffff', '9ff4ff', '3de1ff'), ('skull', skull, 'ffffff', 'e0b8c8', 'ff2a55'), ('moon', moon, 'fff6d8', 'f0b850', 'ff9f1c')): icon(*a)
icon('pip_on', pip, 'ffd0ff', 'ff3df2', 'ff3df2', 40)
p = Pic(40, 40, 3, 1.); d = pip(p); p.put(p.cov(d), '180a30'); p.metal(np.abs(d + .06) - .06); p.save(O + 'ic_pip_off.png')
