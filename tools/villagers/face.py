"""Faces for the villagers: MakeHuman's CC0 head mesh and sculpting targets, posed on the witch's skeleton,
with skin painted here (lips, brows, freckles, wrinkles) as a colour map and a normal map."""
import numpy as np, os
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt
D = os.environ.get('MH', '/home/user/makehumancommunity/makehuman/makehuman/data/')
S = .1035
def srgb(h):
    c = np.array([int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]); return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def tosrgb(c): c = np.clip(c, 0, 1); return np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
V0, UV, FACES = [], [], {}
g = None
for l in open(D + '3dobjs/base.obj'):
    p = l.split()
    if not p: continue
    if p[0] == 'v': V0.append([float(q) for q in p[1:4]])
    elif p[0] == 'vt': UV.append([float(q) for q in p[1:3]])
    elif p[0] == 'g': g = p[1]
    elif p[0] == 'f': FACES.setdefault(g, []).append([tuple(int(k or 0) - 1 for k in (q.split('/') + ['0'])[:2]) for q in p[1:]])
V0 = np.array(V0); UV = np.array(UV)
_t = {}
def target(path):
    if path not in _t:
        d = np.zeros_like(V0)
        for l in open(D + 'targets/' + path + '.target'):
            if l[0] == '#' or not l.strip(): continue
            i, x, y, z = l.split(); d[int(i)] = float(x), float(y), float(z)
        _t[path] = d
    return _t[path]
def both(path): # left and right versions of one target
    a, b = path.rsplit('/', 1); return target(f'{a}/l-{b}') + target(f'{a}/r-{b}')
X = 'expression/units/caucasian/'
KEYS = {'blink': [(X+'eye-left-closure', 1), (X+'eye-right-closure', 1)], 'open': [(X+'mouth-open', .45), (X+'mouth-part-later', .25)],
        'smile': [(X+'mouth-corner-puller', .55)],
        'brows': [(X+'eyebrows-left-up', .7), (X+'eyebrows-right-up', .7)], 'frown': [(X+'eyebrows-left-down', .7), (X+'eyebrows-right-down', .7)]}

def sculpt(spec):
    """MakeHuman-space vertices, the map from there to metres on the skeleton, and expression offsets."""
    v = V0.copy()
    for k, w in spec['shape'].items(): v = v + w * (both(k[2:]) if k.startswith('b:') else target(k))
    le = np.unique([q[0] for f in FACES['helper-l-eye'] for q in f]); re = np.unique([q[0] for f in FACES['helper-r-eye'] for q in f])
    cl, cr = v[le].mean(0), v[re].mean(0); c = (cl + cr) / 2; s = S * spec.get('scale', 1)
    def m(p): p = np.asarray(p) - c; return np.stack([p[..., 0] * s, -p[..., 2] * s - .068, p[..., 1] * s + 1.664], -1)
    r = np.linalg.norm(v[le] - cl, axis=1).max()
    ex = {k: np.stack([d[:, 0], -d[:, 2], d[:, 1]], 1) * s for k, d in ((k, sum(w * target(t) for t, w in l)) for k, l in KEYS.items())}
    return m(v), ex, m(cl), m(cr), r * s

def head_faces(P, groups=('body',), zmin=1.475, xmax=.066):
    out = []
    for gname in groups:
        for f in FACES[gname]:
            q = P[[a for a, _ in f]]
            if q[:, 2].min() > zmin and np.abs(q[:, 0]).max() < (.13 if q[:, 2].min() > 1.56 else xmax): out.append(f)
    return out

def noise2(shape, oct0, seed, n=4, fall=.5):
    r = np.random.default_rng(seed); out = 0; a = 1
    for k in range(n):
        o = oct0 * 2 ** k; im = Image.fromarray(r.random((o, o)).astype(np.float32)); out = out + a * (np.array(im.resize(shape[::-1], Image.BICUBIC)) - .5); a *= fall
    return out

def raster(uv, F, attrs, N):
    """Fills per-vertex attributes over the UV layout. uv, attrs per corner; F triangles."""
    k = attrs.shape[1]; out = np.zeros((N, N, k), np.float32); cov = np.zeros((N, N), bool)
    for t in F:
        a = uv[t] * N; lo = np.maximum(np.floor(a.min(0)).astype(int), 0); hi = np.minimum(np.ceil(a.max(0)).astype(int) + 1, N)
        if (hi <= lo).any(): continue
        x, y = np.meshgrid(np.arange(lo[0], hi[0]) + .5, np.arange(lo[1], hi[1]) + .5)
        d = (a[1, 1] - a[2, 1]) * (a[0, 0] - a[2, 0]) + (a[2, 0] - a[1, 0]) * (a[0, 1] - a[2, 1])
        if abs(d) < 1e-12: continue
        w0 = ((a[1, 1] - a[2, 1]) * (x - a[2, 0]) + (a[2, 0] - a[1, 0]) * (y - a[2, 1])) / d; w1 = ((a[2, 1] - a[0, 1]) * (x - a[2, 0]) + (a[0, 0] - a[2, 0]) * (y - a[2, 1])) / d; w2 = 1 - w0 - w1
        m = (w0 >= -.01) & (w1 >= -.01) & (w2 >= -.01)
        if not m.any(): continue
        ys, xs = np.nonzero(m); W = np.stack([w0[m], w1[m], w2[m]], 1); out[ys + lo[1], xs + lo[0]] = W @ attrs[t]; cov[ys + lo[1], xs + lo[0]] = True
    i = distance_transform_edt(~cov, return_distances=False, return_indices=True); return out[i[0], i[1]], cov

def paint(spec, P, corners, uv, F, el, er, N=1024):
    """Skin colour and normal maps. corners: base vertex of each corner; uv: 0..1 per corner; F: triangles of corners."""
    mag = lambda *t: np.linalg.norm(sum(np.abs(target(q)) for q in t), axis=1)
    lip = mag('mouth/mouth-upperlip-volume-incr') / mag('mouth/mouth-upperlip-volume-incr').max() + mag('mouth/mouth-lowerlip-volume-incr') / mag('mouth/mouth-lowerlip-volume-incr').max()
    nose = mag('nose/nose-volume-incr'); nose /= nose.max(); ear = mag('ears/l-ear-scale-incr', 'ears/r-ear-scale-incr'); ear /= ear.max()
    lid = mag(X+'eye-left-closure', X+'eye-right-closure'); lid /= lid.max()
    A = np.concatenate([P, lip[:, None], nose[:, None], ear[:, None], lid[:, None]], 1)[corners]
    I, cov = raster(uv, F, A, N); x, y, z, lip, nose, ear, lid = [I[..., i] for i in range(7)]; ax = np.abs(x); front = sm(-.01, -.045, y)
    k = spec['skin']; base = srgb(k['base']); red = srgb(k['red']); C = np.ones((N, N, 3)) * base; H = np.zeros((N, N))
    n1, n2, n3 = noise2((N, N), 8, 1), noise2((N, N), 40, 2), noise2((N, N), 200, 3, 2)
    C *= (1 + .16 * n1 + .14 * n2 + .05 * n3)[..., None]
    def mixin(col, m): nonlocal C; m = np.clip(m, 0, 1)[..., None]; C = C * (1 - m) + (srgb(col) if isinstance(col, str) else col) * m
    ex, ez = abs(el[0]), el[2]; g = lambda cx, cz, rx, rz: np.exp(-((ax - cx) / rx) ** 2 - ((z - cz) / rz) ** 2) * front
    lipm = sm(.30, .55, lip) * front; mz = (z * (lipm > .5)).sum() / max(1, (lipm > .5).sum()); mw = np.quantile(ax[lipm > .5], .97)
    # blood under the skin: cheeks, nose tip, ears, chin
    mixin(red, .42 * k.get('blush', 1) * g(.043, mz + .045, .022, .018) + .30 * sm(.35, .9, nose) + .38 * sm(.25, .8, ear) + .15 * g(0, mz - .035, .015, .012))
    mixin(base * np.array((.62, .52, .60)), .55 * k.get('bags', .4) * g(ex, ez - .013, .017, .007) + .35 * g(ex * .72, ez + .001, .010, .012))
    a = k.get('age', 0)
    wob = .0016 * n1 + .0010 * n2
    def line(d, w, depth): # d: distance from the crease in metres
        nonlocal H, C
        l = np.exp(-(d / w) ** 2); H -= depth * l; C = C * (1 - .30 * np.clip(depth * l, 0, 1) * 1.0)[..., None]
    if a > 0:
        for i, dz in enumerate((.036, .043, .050, .057)): line((z - (ez + dz - 9 * ax ** 2 * (1 if i % 2 else .7)) + wob * 2.2) / 1, .0010, a * .9 * sm(.050, .025, ax) * front * (1 - .25 * i))
        for i in range(5): # crow's feet
            t = (i - 1.8) * .30; ox, oz = ex + .0185, ez - .001; u = (ax - ox) * np.cos(t) + (z - oz) * np.sin(t); w = -(ax - ox) * np.sin(t) + (z - oz) * np.cos(t); line(w + wob, .0007, a * .85 * sm(-.001, .004, u) * sm(.022, .008, u))
        for i in range(3): line(z - (ez - .0135 - .0042 * i - .55 * (ax - ex) ** 2 * -28 * .5) + wob, .0008, a * .5 * sm(.019, .009, np.abs(ax - ex)) * front)
        t = (z - (mz - .012)) / .050; line(ax - (.0165 + (mw + .009 - .0165) * (1 - np.clip(t, 0, 1)) ** .75) + wob, .0014, a * 1.0 * sm(-.12, .15, t) * sm(1.02, .85, t) * front) # nose to mouth
        t = (mz - .002 - z) / .026; line(ax - (mw + .001 + .003 * t) + wob, .0012, a * .8 * sm(0, .2, t) * sm(1, .5, t) * front)
        for s_ in (-1, 1): line(x - s_ * .0055 + wob, .0009, a * .7 * sm(.010, .016, z - ez) * sm(.031, .023, z - ez) * front)
        line(((ax * 1000 / 2.6 + n2) % 1 - .5) * .0026, .0006, a * .45 * sm(.017, .009, np.abs(z - mz)) * (1 - lipm) * sm(mw, mw * .7, ax) * front)
        for i in range(6): line(z - (1.545 - .013 * i + .25 * ax) + wob * 2, .0012, a * .45 * sm(.056, .03, ax))
        H += a * .10 * n2 + a * .10 * n3
        r = np.random.default_rng(5)
        for _ in range(int(26 * a)): # age spots
            sx, sz, sr = r.uniform(-.075, .075), r.uniform(1.58, 1.76), r.uniform(.0015, .004); mixin(base * np.array((.62, .48, .38)), .35 * sm(sr, sr * .5, np.hypot(x - sx, z - sz) + wob) * front)
    if k.get('freckles'):
        r = np.random.default_rng(11)
        for _ in range(int(210 * k['freckles'])):
            sx, sz, sr = r.normal(0, .036), r.normal(mz + .046, .014), r.uniform(.0005, .00125); mixin(srgb(k.get('freckle', '8a4522')), r.uniform(.25, .7) * sm(sr, sr * .45, np.hypot(x - sx, z - sz)) * front)
    # lips: colour, fine vertical lines, dark seam comes from the geometry
    mixin(k['lips'], .85 * lipm * k.get('lipmix', 1)); H -= .16 * lipm * (.5 + .5 * np.sin(x * 5200 + 6 * n2)) ; C *= (1 - .10 * lipm * (.5 + .5 * np.sin(x * 5200 + 6 * n2)))[..., None]
    # eye make-up and lash line
    if k.get('scalp'):
        zl = np.interp(y, [-.09, -.045, -.018, .004, .045], [1.742, 1.728, 1.695, 1.665, 1.580]); mixin(k['scalp'], .92 * sm(-.004, .007, z - zl + .004 * n2 + .002 * n3) * (1 - sm(.1, .4, ear)))
    lidm = sm(.12, .45, lid) * front; up = sm(-.004, .003, z - ez)
    if k.get('shadow'): mixin(k['shadow'], k.get('shadowmix', .7) * np.clip(np.exp(-((ax - ex - .002) / .020) ** 2 - ((z - ez - .0055) / .0085) ** 2) * 1.2, 0, 1) * front * sm(-.002, .003, z - ez))
    mixin(base * .16, .75 * sm(.80, 1.0, lid) * up)
    # brows: short hairs that lean outwards
    b = k['brow']; t = (ax - ex + .020) / .043; cz = ez + b.get('up', .0195) + b.get('arch', .006) * np.sin(np.pi * np.clip(t, 0, 1) ** .8) - b.get('tilt', .003) * t; th = b.get('thick', .0048) * (1 - .75 * np.clip(t, 0, 1) ** 1.6)
    band = sm(1.15, .45, np.abs(z - cz) / th) * sm(-.02, .12, t) * sm(1.03, .85, t) * front
    lean = .9 - .75 * np.clip(t, 0, 1); hair = .5 + .5 * np.sin((ax * lean * 1 - (z - cz) * (1 - lean * .5)) * 5600 + 5 * n2 + 3 * n3); mixin(b['col'], b.get('mix', .9) * band * (.35 + .65 * sm(.25, .7, hair))); H += .25 * band * hair
    if k.get('paint'): # coven mark: a crescent and three dots on the brow, in glowing paint
        d = np.hypot(x, z - (ez + .041)); cres = sm(.0092, .0084, d) * sm(.0070, .0078, np.hypot(x, z - (ez + .0445))); dots = sum(sm(.0017, .0011, np.hypot(x - dx, z - (ez + .0535 + dz))) for dx, dz in ((0, .003), (-.0062, 0), (.0062, 0))); dots = dots + sm(.0016, .0009, np.abs(x)) * sm(.030, .028, z - ez) * sm(.014, .018, z - ez) * .0
        mixin(k['paint'], .9 * (cres + dots) * front)
    C *= (1 - .35 * sm(.60, .2, lid + 1) )[..., None] if False else 1
    H += .055 * n3 * 1.6 + .05 * noise2((N, N), 340, 7, 1) # pores
    H = gaussian_filter(H, .7); e = 3.2 * N / 1024; gx = np.gradient(H, axis=1) * e; gy = np.gradient(H, axis=0) * e # image row grows with v
    nm = np.dstack([-gx, -gy, np.ones_like(H)]); nm /= np.linalg.norm(nm, axis=2, keepdims=True)
    return (tosrgb(C) * 255).astype(np.uint8)[::-1], ((nm * .5 + .5) * 255).astype(np.uint8)[::-1]

M = 'macrodetails/'
CAST = {
 'morwen': {'scale': 1.0, 'shape': {M+'caucasian-female-old': 1., M+'universal-female-old-averagemuscle-minweight': .8, M+'universal-female-old-averagemuscle-averageweight': .2, 'head/head-age-incr': .25, 'nose/nose-hump-incr': .45, 'nose/nose-scale-vert-incr': .25, 'nose/nose-point-down': .2,
            'b:cheek/cheek-bones-incr': .7, 'b:cheek/cheek-inner-decr': .35, 'chin/chin-prominent-incr': .3, 'chin/chin-width-decr': .3, 'mouth/mouth-upperlip-volume-decr': .25, 'eyebrows/eyebrows-angle-up': .35, 'neck/neck-scale-horiz-decr': .3, 'b:eyes/eye-scale-incr': .25},
     'skin': {'base': 'd9b09c', 'red': 'b8605a', 'lips': '7d3a4c', 'age': .95, 'bags': .8, 'blush': .6, 'shadow': '31224f', 'shadowmix': .75, 'paint': '7ff0ff', 'brow': {'col': 'b9b2bd', 'thick': .0040, 'arch': .0075, 'tilt': .001, 'mix': .85}, 'scalp': '8a8794'}, 'iris': '6fe0ff', 'hair': ('8f8ca0', 'cfcbdc', 'f2efff'), 'shoe': '1a1428', 'clips': {'idle': 'idle-subtle', 'talk': 'idle-talking', 'greet': 'greeting', 'listen': 'idle-listening', 'yes': 'yes'}},
 'pip': {'scale': 1.0, 'shape': {M+'caucasian-female-child': .40, M+'caucasian-male-child': .40, M+'caucasian-female-young': .1, M+'caucasian-male-young': .1, M+'universal-female-child-averagemuscle-averageweight': .5, M+'universal-male-child-averagemuscle-averageweight': .5, 'head/head-round': .3, 'nose/nose-point-up': .5, 'nose/nose-scale-vert-decr': .15, 'b:eyes/eye-scale-incr': .35, 'b:ears/ear-wing-incr': .5, 'mouth/mouth-scale-horiz-incr': .25, 'neck/neck-scale-horiz-decr': .2},
     'skin': {'base': 'efc3a8', 'red': 'e0685a', 'lips': 'c4685e', 'lipmix': .7, 'freckles': 1., 'blush': 1.2, 'bags': .15, 'brow': {'col': '9a4a1e', 'thick': .0050, 'arch': .0060, 'up': .0215}, 'scalp': '8a3a14'}, 'iris': '5fbf4a', 'head': 1.13, 'hair': ('7a2c0c', 'c8541a', 'ff9a48'), 'shoe': '5a3418', 'clips': {'idle': 'idle-a', 'talk': 'idle-talking', 'greet': 'cheer-one-arms', 'listen': 'idle-listening', 'yes': 'yes'}},
 'mirelle': {'scale': 1.0, 'shape': {M+'african-female-young': .40, M+'african-female-old': .15, M+'caucasian-female-young': .25, M+'caucasian-female-old': .20, M+'universal-female-young-averagemuscle-averageweight': .3, M+'universal-female-young-averagemuscle-maxweight': .4, M+'universal-female-old-averagemuscle-maxweight': .3, 'head/head-round': .35, 'mouth/mouth-scale-horiz-incr': .35, 'mouth/mouth-angles-up': .5, 'b:eyes/eye-scale-incr': .3, 'b:cheek/cheek-volume-incr': .35, 'mouth/mouth-lowerlip-volume-incr': .3},
     'skin': {'base': '94664c', 'red': '9a4030', 'lips': '8c1f33', 'age': .20, 'bags': .3, 'shadow': 'c47a1e', 'shadowmix': .7, 'brow': {'col': '1c0f0c', 'thick': .0050, 'arch': .0070, 'tilt': -.0015}, 'scalp': '1c0f12'}, 'iris': 'c98a2b', 'fat': 1.16, 'hair': ('140a10', '3a1c1c', '7a3a22'), 'shoe': '3a1c2c', 'clips': {'idle': 'idle-lantern', 'talk': 'idle-talking', 'greet': 'greeting', 'listen': 'idle-listening', 'yes': 'yes'}},
}
