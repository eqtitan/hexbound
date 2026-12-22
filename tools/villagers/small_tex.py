"""small_tex.py TEXDIR: eyes, lashes, Pip's scarf and Mirelle's shawl, all drawn here."""
import sys, os, numpy as np; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from face import noise2, srgb, tosrgb, sm, CAST
from PIL import Image; from scipy.ndimage import gaussian_filter
T = sys.argv[1] + '/'; N = 512; y, x = np.mgrid[0:N, 0:N] / N * 2 - 1 + 1 / N; r = np.hypot(x, y); a = np.arctan2(y, x)
def save(c, f): Image.fromarray((np.clip(tosrgb(c), 0, 1) * 255).astype(np.uint8)).save(T + f)
rg = np.random.default_rng(3)
for who, s in CAST.items():
    ir = srgb(s['iris']); c = np.ones((N, N, 3)) * srgb('e9e2e4'); c *= (1 - .30 * sm(.45, 1., r))[..., None]; c[..., 1:] *= (1 - .12 * sm(.5, .95, r))[..., None]
    v = np.abs(np.sin(a * 23 + 5 * noise2((N, N), 6, 4))) ; c[..., 1:] *= (1 - .22 * sm(.06, .0, v) * sm(.50, .85, r))[..., None]
    R = .40; k = sm(R + .015, R - .015, r); fib = .5 + .5 * np.sin(a * 60 + 6 * noise2((N, N), 16, 8) + r * 14); fib = .55 * fib + .45 * (.5 + .5 * np.sin(a * 113 + 9 * noise2((N, N), 24, 9)))
    t = r / R; col = ir[None, None] * (.30 + 1.0 * fib * (1 - .5 * t) + .35 * np.exp(-((t - .52) / .10) ** 2))[..., None]; col = col + srgb('ffd9a0') * (.22 * np.exp(-((t - .44) / .09) ** 2) * fib)[..., None]; col *= (1 - .85 * sm(.80, 1.0, t))[..., None]; col *= (1 - .45 * sm(.2, -.9, -y / R * -1) * 0 - .35 * sm(-.1, -1., y / R))[..., None]
    c = c * (1 - k[..., None]) + col * k[..., None]; p = sm(.150, .135, r); c = c * (1 - p[..., None]) + .002 * p[..., None]
    save(np.asarray(Image.fromarray((np.clip(c, 0, 1) * 65535).astype(np.uint16)[..., 0])) [..., None] * 0 + c, f'eye_{who}.png')
W, H = 512, 128; im = np.zeros((H, W)); 
for i in range(75): # lash strokes, root at the bottom of the picture
    x0 = (i + rg.uniform(0, .8)) / 75; L = (.55 + .4 * np.sin(np.pi * min(1, x0 * 1.05))) * rg.uniform(.75, 1.05); lean = (x0 - .5) * .10 + rg.normal(0, .008)
    for q in np.linspace(0, 1, 160): X = int((x0 + lean * q ** 1.6) * W); Y = H - 1 - int(q * L * (H - 2)); w = 3.2 * (1 - q) + .7; lo = int(max(0, X - w)); im[Y, lo:int(X + w) + 1] = 1
Image.fromarray(np.dstack([np.full((H, W, 3), 12, np.uint8), (gaussian_filter(im, .6) * 255).clip(0, 255).astype(np.uint8)])).save(T + 'lash.png')
u, v = np.meshgrid(np.arange(256) / 256, np.arange(256) / 256); knit = .72 + .28 * np.abs(np.sin(u * np.pi * 16)) * (.6 + .4 * np.sin((v * 16 + np.abs((u * 16) % 1 - .5)) * 2 * np.pi)); st = (v % .5) < .25; c = np.where(st[..., None], srgb('e8801c'), srgb('2a5a3c')); th = np.abs((v * 4 + .5) % 1 - .5) < .07; c = np.where(th[..., None], srgb('f0d9a8'), c); save(c * knit[..., None] * (1 + .15 * noise2((256, 256), 8, 5))[..., None], 'scarf.png')
u, v = np.meshgrid((np.arange(N) + .5) / N, (np.arange(N) + .5) / N); c = np.ones((N, N, 3)) * srgb('5b1480'); gold = srgb('f0a52c'); red = srgb('c21e56'); teal = srgb('1b8f8f')
def put(m, col): global c; m = np.clip(m, 0, 1)[..., None]; c = c * (1 - m) + col * m
for ox, oy in ((0, 0), (.5, .5)): # medallions on a half-drop repeat
    X = (u - ox + .5) % 1 - .5; Y = (v - oy + .5) % 1 - .5; R = np.hypot(X, Y); A = np.arctan2(Y, X); f = lambda w: sm(.006, .002, np.abs(w))
    pet = .20 + .045 * np.cos(A * 8); put(sm(.004, 0, R - pet), red); put(f(R - pet), gold); put(f(R - pet - .022), gold); p2 = .115 + .03 * np.cos(A * 8 + np.pi); put(sm(.004, 0, R - p2), teal); put(f(R - p2), gold); put(sm(.045, .040, R), gold); put(sm(.026, .022, R), red)
    for q in range(16): b = q * np.pi / 8; put(sm(.011, .007, np.hypot(X - .275 * np.cos(b), Y - .275 * np.sin(b))), gold)
g2 = np.minimum(np.abs(((u + v) * 8) % 1 - .5), np.abs(((u - v) * 8) % 1 - .5)); base = (np.abs(c - srgb('5b1480')).sum(2) < .01); put(base * sm(.05, .02, g2) * .35, gold)
weave = .82 + .18 * np.sin(u * N * np.pi / 2) * np.sin(v * N * np.pi / 2); save(c * weave[..., None] * (1 + .2 * noise2((N, N), 6, 6))[..., None], 'shawl.png')
