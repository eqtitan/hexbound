"""build_villagers.py NAME OUT.glb TEXDIR: a villager of Hexhaven. Own head (face.py), hair, hat and robes made here.
Only the hands and shoes come from Blender Studio's Sintel (CC BY). Materials are names; villager_rig.gd fills them in."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree
import face, json
from face import srgb, CAST
from PIL import Image
SRC = '/root/m2m/mesh2motion-app/static/assets/human/'
who, OUT, TEX = sys.argv[-3:]
spec = CAST[who]; HK = spec.get('head', 1.); PIV = np.array((0, .02, 1.50)); rng = np.random.default_rng(len(who)); pi = math.pi
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC + 'variations/sintel.glb', bone_heuristic='BLENDER')
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
MATS = {}
def mat(n):
    if n not in MATS: MATS[n] = bpy.data.materials.new(n)
    return MATS[n]
def mix(a, b, t): return a * (1 - t) + b * t
def sm(a, b, x): t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def rgba(c, a=1.): return np.array([*c, a])
def hs(p): p = np.asarray(p, float); return PIV + (p - PIV) * HK # bigger heads for the young
MADE = []
def add(name, V, F, U, m, W, C=None, smooth=True, fm=None, corner_uv=None):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, v)) for v in V], [], F)
    for n in ([m] if isinstance(m, str) else m): me.materials.append(mat(n))
    uv = me.uv_layers.new(name='UVMap'); li = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', li)
    uv.data.foreach_set('uv', (np.asarray(U, float)[li] if corner_uv is None else np.asarray(corner_uv, float)).ravel())
    C = np.ones((len(V), 4)) if C is None else np.asarray(C, float)
    ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER'); ca.data.foreach_set('color', C[li].ravel()); me.color_attributes.active_color = ca
    for i, p in enumerate(me.polygons): p.use_smooth = smooth; p.material_index = 0 if fm is None else fm[i]
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); o.parent = arm; o.matrix_parent_inverse = arm.matrix_world.inverted()
    if isinstance(W, dict): W = [W] * len(V)
    g = {}
    for i, d in enumerate(W):
        for b, x in d.items():
            if x <= .001: continue
            if b not in g: g[b] = o.vertex_groups.new(name=b)
            g[b].add([i], float(x), 'REPLACE')
    o.modifiers.new('Armature', 'ARMATURE').object = arm; MADE.append(o); return o
def grid(nu, nv, wrap=False, off=0):
    return [(off + j * nu + i, off + j * nu + (i + 1) % nu, off + (j + 1) * nu + (i + 1) % nu, off + (j + 1) * nu + i) for j in range(nv - 1) for i in range(nu if wrap else nu - 1)]
def tube(path, rad, m=6, close=False):
    P = np.asarray(path, float); n = len(P); V = []; U = []; up = np.array((.13, .21, .97)); rad = [rad] * n if np.isscalar(rad) else rad
    for i in range(n):
        d = P[(i + 1) % n if close else min(n - 1, i + 1)] - P[i - 1 if (close or i) else 0]; d /= np.linalg.norm(d) + 1e-9; s = np.cross(up, d); s /= np.linalg.norm(s) + 1e-9; q = np.cross(d, s)
        for j in range(m): b = 2 * pi * j / m; V.append(P[i] + rad[i] * (math.cos(b) * s + math.sin(b) * q)); U.append((j / m, i * .25))
    return V, [(i * m + j, i * m + (j + 1) % m, ((i + 1) % n) * m + (j + 1) % m, ((i + 1) % n) * m + j) for i in range(n if close else n - 1) for j in range(m)], U
def octa(c, rx, ry, rz, n=6):
    V = [(c[0], c[1], c[2] + rz), (c[0], c[1], c[2] - rz)] + [(c[0] + rx * math.cos(2 * pi * i / n), c[1] + ry * math.sin(2 * pi * i / n), c[2]) for i in range(n)]
    return V, [(0, 2 + i, 2 + (i + 1) % n) for i in range(n)] + [(1, 2 + (i + 1) % n, 2 + i) for i in range(n)], [(0, 0)] * (n + 2)
def lathe(c, prof, n=14, ax=None):
    V = [(c[0] + r * math.cos(2 * pi * i / n), c[1] + r * math.sin(2 * pi * i / n), c[2] + z) for r, z in prof for i in range(n)]; return V, grid(n, len(prof), True), [(i / n * 2, j / len(prof)) for j in range(len(prof)) for i in range(n)]
GOLD = srgb('e0b060')
def gold(name, vfu, W, col=GOLD, head=False): V, F, U = vfu; add(name, [hs(v) for v in V] if head else V, F, U, 'Gold', W, [rgba(col)] * len(V))
def gem(name, c, r, W, head=False, n=6): V, F, U = octa(c, *r, n); add(name, [hs(v) for v in V] if head else V, F, U, 'Gem', W, None, False)

# ---------------- head ----------------
P, EX, el, er, erad = face.sculpt(spec); F0 = face.head_faces(P)
key = {}; cor = []; Fc = []
for f in F0:
    ids = []
    for q in f:
        if q not in key: key[q] = len(cor); cor.append(q)
        ids.append(key[q])
    Fc.append(ids)
va = np.array([c[0] for c in cor]); u = face.UV[[c[1] for c in cor]]; lo, hi = u.min(0), u.max(0); u = (u - lo) / (hi - lo) * .98 + .01
tri = np.array([(i[0], i[k], i[k + 1]) for i in Fc for k in range(1, len(i) - 1)])
col, nm = face.paint(spec, P, va, u, tri, el, er, 1024)
Image.fromarray(col).save(f'{TEX}/{who}_a.jpg', quality=93, subsampling=0); Image.fromarray(nm).save(f'{TEX}/{who}_n.jpg', quality=93, subsampling=0)
hb = BVHTree.FromPolygons([Vector(p) for p in P], [[q[0] for q in f] for f in F0])
used = np.unique(va); remap = np.full(len(P), -1); vl = list(used)
hf = [[q[0] for q in f] for f in F0]; cu = [u[i] for f in Fc for i in f]; fm = [0] * len(hf); vc = {}
eye_lash = []
for s, c in (('l', el), ('r', er)):
    for k in ('1', '2'):
        for f in face.FACES[f'helper-{s}-eyelashes-{k}']:
            hf.append([q[0] for q in f]); fm.append(1)
            for q in f:
                p = P[q[0]] - c; ln = math.hypot(p[0], p[2]) ; rr = np.linalg.norm(p); cu.append((.5 + p[0] / .034, min(1, max(0, (rr - erad * 1.0) / (erad * .55)))))
for gname, cc in (('helper-upper-teeth', 'e8dcc8'), ('helper-lower-teeth', 'd8cbb6'), ('helper-tongue', 'a04848')):
    for f in face.FACES[gname]:
        hf.append([q[0] for q in f]); fm.append(2)
        for q in f: cu.append((0, 0)); vc[q[0]] = srgb(cc)
use = sorted({i for f in hf for i in f}); rm = {a: i for i, a in enumerate(use)}
W = []
for i in use:
    z, y = P[i][2], P[i][1]; h = sm(1.515, 1.575, z + .25 * min(0, y + .02) * -1); n = sm(1.44, 1.50, z) * (1 - h); W.append({'head': h, 'neck_01': n, 'spine_03': max(0, 1 - h - n)})
hd = add('Head', [hs(P[i]) for i in use], [[rm[i] for i in f] for f in hf], [(0, 0)] * len(use), ['Face', 'Lash', 'Teeth'], W, [rgba(vc.get(i, (1, 1, 1))) for i in use], True, fm, cu)
hd.shape_key_add(name='Basis')
for k, d in EX.items():
    sk = hd.shape_key_add(name=k); sk.data.foreach_set('co', np.array([hs(P[i]) + d[i] * HK for i in use]).ravel())
for s, c in (('L', el), ('R', er)): # front half of an eyeball, mapped straight on
    n = 20; m = 9; V = []; U = []; r = erad * .985
    for j in range(m):
        a = pi * .5 * j / (m - 1)
        for i in range(n): b = 2 * pi * i / n; x, z = math.sin(a) * math.cos(b), math.sin(a) * math.sin(b); V.append(hs(c + r * np.array((x, -math.cos(a) * (1 + .10 * math.exp(-(a / .42) ** 4)), z)))); U.append((.5 + x * .5, .5 + z * .5))
    add('Eye' + s, V, [f[::-1] for f in grid(n, m, True)], U, 'Eyeball', {'head': 1.})

# ---------------- hands and shoes ----------------
main = bpy.data.objects['MainMesh']; g = {v.index: v.name for v in main.vertex_groups}; me = main.data
co = np.array([main.matrix_world @ v.co for v in me.vertices]); skin = srgb(spec['skin']['base']) * .36; shoe = srgb(spec['shoe'])
def part(sel, name, m, colr, inflate=0.):
    fs = [list(p.vertices) for p in me.polygons if all(sel[v] for v in p.vertices)]; ids = sorted({v for f in fs for v in f}); r = {a: i for i, a in enumerate(ids)}
    W = [{g[q.group]: q.weight for q in me.vertices[i].groups} for i in ids]; add(name, [co[i] + np.array(me.vertices[i].normal) * 0 for i in ids], [[r[v] for v in f] for f in fs], [(co[i][0] * 5, co[i][1] * 5) for i in ids], m, W, [rgba(colr)] * len(ids))
part((np.abs(co[:, 0]) > .575) & (co[:, 2] > 1.3), 'Hands', 'Skin', skin); part(co[:, 2] < .20, 'Shoes', 'Leather', shoe)
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o not in MADE: bpy.data.objects.remove(o)

# ---------------- cloth ----------------
fat = spec.get('fat', 1.)
PROF = np.array([(1.492, .066, .064, .030), (1.468, .100, .080, .026), (1.440, .148, .100, .022), (1.38, .176, .122, .016), (1.28, .168, .136, .002), (1.16, .150, .126, .002), (1.06, .140, .118, .010), (.95, .172, .152, .018), (.70, .222, .212, .014), (.35, .280, .275, .008), (.02, .325, .325, .005)])[::-1]
def body_at(z):
    b = 1 + (fat - 1) * math.exp(-((z - 1.08) / .22) ** 2) + (fat - 1) * .35; return [np.interp(z, PROF[:, 0], PROF[:, k]) * (b if k < 3 else 1) for k in (1, 2, 3)]
def ell(a, z, off=0.): # a: 0 = front, turning to the villager's left (+x)
    rx, ry, cy = body_at(z); return np.array(((rx + off) * math.sin(a), cy - (ry + off) * math.cos(a), z))
def wbody(z, x, t):
    s3 = sm(1.20, 1.33, z); s2 = sm(1.06, 1.18, z) * (1 - s3); s1 = sm(.94, 1.05, z) * (1 - s3 - s2); lo = 1 - s3 - s2 - s1; th = lo * .55 * sm(.95, .35, z); l = sm(-.12, .12, x); return {'spine_03': s3, 'spine_02': s2, 'spine_01': s1, 'pelvis': lo - th, 'thigh_l': th * l, 'thigh_r': th * (1 - l)}
def folds(a, z, n, amp, ph): # deep, uneven folds that open towards the hem
    t = max(0, (1.12 - z) / 1.1); w = noise.noise(Vector((math.sin(a) * 1.7 + ph, math.cos(a) * 1.7, z * .8))); f = math.sin(a * n + 2.2 * w + ph) + .45 * math.sin(a * n * 1.9 + 3 * w + ph * 2)
    return amp * t ** .8 * f + .0035 * noise.noise(Vector((a * 4 + ph, z * 9, 1)))
def sheet(name, zs, arange, off, nf, amp, ph, mats, nu=84, swing=.55, hem=.0, tile=(2.6, 3.0)):
    V = []; U = []; W = []; C = []; wrap = arange is None; nv = len(zs)
    for z in zs:
        t = (zs[0] - z) / (zs[0] - zs[-1]); a0, a1 = (-pi, pi) if wrap else arange(z)
        for i in range(nu):
            a = mix(a0, a1, i / (nu if wrap else nu - 1)); o = off(a, z) if callable(off) else off; p = ell(a, z, o + folds(a, z, nf, amp, ph)); p[2] += hem * t ** 6 * math.sin(a * nf + ph)
            V.append(p); U.append((a / pi * tile[0], z * tile[1] / 1.5)); W.append(wbody(z, p[0], t)); C.append(rgba((1, 1, 1), sm(.98, .1, z) * swing))
    F = [f[::-1] for f in grid(nu, nv, wrap)]; n = len(V); V2 = [ (v[0] * .985, v[1] * .985, v[2]) for v in V]; F2 = [tuple(q + n for q in f[::-1]) for f in F]
    
    if wrap: add(name, V, F, U, mats[0], W, C) # floor-length: nobody sees the inside
    else: add(name, V + V2, F + F2, U + U, mats, W + W, C + C, True, [0] * len(F) + [1] * len(F2))
    return V, W, C, nu
def strip(name, S, A, B, ulen, m='RuneTrim', lift=.004):
    V, W, C, _ = S; VV = []; UU = []; WW = []; CC = []; n = len(A)
    for k, (a, b) in enumerate(zip(A, B)):
        for q, vv in ((a, 0), (b, 1)): p = np.array(V[q]); o = np.array((p[0], p[1], 0.)); o /= np.linalg.norm(o) + 1e-9; VV.append(p + o * lift); UU.append((k / (n - 1) * ulen, vv)); WW.append(W[q]); CC.append(C[q])
    add(name, VV, [(2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2) for k in range(n - 1)], UU, m, WW, CC)
def edge(name, S, idx, r=.0035, m='Gold'):
    V, W, C, _ = S; v, f, uv = tube([V[i] for i in idx], r, 5); add(name, v, f, uv, m, [W[i] for i in idx for _ in range(5)], [rgba(GOLD, C[i][3]) if m == 'Gold' else C[i] for i in idx for _ in range(5)])
rowi = lambda S, j: [j * S[3] + i for i in range(S[3])]; coli = lambda S, i: [j * S[3] + i for j in range(len(S[0]) // S[3])]
def arm_w(x):
    s = 'l' if x > 0 else 'r'; x = abs(x); u_ = sm(.09, .17, x); l = sm(.33, .40, x); h = sm(.60, .66, x); return {'clavicle_' + s: (1 - u_) * .5, 'spine_03': (1 - u_) * .5, 'upperarm_' + s: u_ * (1 - l), 'lowerarm_' + s: l * (1 - h), 'hand_' + s: h}
def sleeve(name, x0, x1, rad, drop, mats, amp=.004, trim=None, nu=26, nv=26, swing=.35):
    for s in (1, -1):
        V = []; U = []; W = []; C = []
        for j in range(nv):
            t = j / (nv - 1); x = mix(x0, x1, t); r = np.interp(t, [q[0] for q in rad], [q[1] for q in rad]); wr = .004 * math.sin(t * 40) * sm(.55, .35, abs(t - .5)) # creases gather at the elbow
            for i in range(nu):
                b = 2 * pi * i / nu; dn = max(0, -math.sin(b)); q = r * (1 + .05 * math.sin(3 * b + t * 9)) + wr * (.5 + .5 * math.sin(b * 2 + t * 5)) + amp * t * math.sin(b * 6 + t * 4); V.append((s * (x - .02 * dn * t * t), .062 + q * math.cos(b), 1.444 + q * math.sin(b) - drop * t ** 3 * dn)); U.append((i / nu * 1.2, t * 1.3)); W.append(arm_w(s * x)); C.append(rgba((1, 1, 1), sm(.5, 1, t) * dn * swing))
        F = grid(nu, nv, True); F = F if s > 0 else [f[::-1] for f in F]; n = len(V); V2 = [(v[0], .062 + (v[1] - .062) * .95, 1.444 + (v[2] - 1.444) * .95) for v in V]
        add(f'{name}{s}', V + V2, F + [tuple(q + n for q in f[::-1]) for f in F], U + U, mats, W + W, C + C, True, [0] * len(F) + [1] * len(F))
        if trim:
            VV = []; UU = []; WW = []; CC = []
            for i in range(nu + 1):
                for jj, vv in ((nv - 1, 0), (nv - 4, 1)): q = (jj * nu + i % nu); p = np.array(V[q]); o = p - np.array((p[0], .062, 1.444)); o /= np.linalg.norm(o); VV.append(p + o * .004); UU.append((i / nu * 5, vv)); WW.append(W[q]); CC.append(C[q])
            add(f'{name}Trim{s}', VV, [(2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2) for k in range(nu)], UU, trim, WW, CC)
def capelet(name, L, mats, lift, gap=.28, trim=True, nf=9, amp=.006, nu=72, nv=16, point=0., seed=0.):
    """A round shoulder cape: lies on the shoulders and hangs down the chest and back."""
    V = []; U = []; W = []; C = []
    for j in range(nv):
        t = j / (nv - 1)
        for i in range(nu):
            a = mix(-pi + 0, pi, i / (nu - 1)) if gap <= 0 else mix(gap * (1 + .6 * t), 2 * pi - gap * (1 + .6 * t), i / (nu - 1)); sx, cy = math.sin(a), math.cos(a); side = abs(sx) ** 2.2; ln = L * (1 + point * max(0, -cy) ** 6)
            neck = np.array((.074 * sx, .030 - .074 * cy, 1.492)); d = t * ln
            z = 1.492 - mix(max(0, d - .02) * .97 + .012 * min(1, d / .02), .015 + .05 * t * t, side); hang = ell(a, max(1.0, z), .014 + lift)
            f = amp * t * math.sin(a * nf + seed) + .3 * amp * t * math.sin(a * nf * 2.1 + seed); r = sm(0, .10, d)
            p = np.array((mix(neck[0], hang[0], r), mix(neck[1], hang[1], r), z)) ; p += np.array((sx, -cy, 0)) * f
            over = np.array((math.copysign(.075 + d * 1.0, sx), .055 - (.115 + .015 * math.sin(t * 6)) * cy * 1.05, 1.492 + .045 * sm(0, .12, d) - .035 * sm(.12, .3, d) + f)); p = p * (1 - side) + over * side
            V.append(p); U.append((a / pi * 1.6, t * L * 3)); q = side * sm(.05, .16, d); w = {'spine_03': 1 - q}; w['clavicle_l' if sx > 0 else 'clavicle_r'] = q * .35; w['upperarm_l' if sx > 0 else 'upperarm_r'] = q * .65; W.append(w); C.append(rgba((1, 1, 1), .22 * t))
    F = [f[::-1] for f in grid(nu, nv)]; n = len(V); V2 = [(v[0] * .985, .03 + (v[1] - .03) * .985, v[2] - .003) for v in V]
    add(name, V + V2, F + [tuple(q + n for q in f[::-1]) for f in F], U + U, mats, W + W, C + C, True, [0] * len(F) + [1] * len(F)); S = (V, W, C, nu)
    if trim: strip(name + 'Trim', S, rowi(S, nv - 1), rowi(S, nv - 3), 16); edge(name + 'Rim', S, rowi(S, nv - 1), .003)
    return S
def collar(r0, r1, h, back, mats, spread=2.2):
    nu, nv = 45, 9; V = []; U = []
    for j in range(nv):
        t = j / (nv - 1)
        for i in range(nu): q = i / (nu - 1) * 2 - 1; a = q * spread; r = mix(r0, r1, t ** 1.3); V.append((r * math.sin(a), .032 + r * math.cos(a) + back * t, 1.470 - .02 * max(0, abs(q) - .5) + h * t * (1 - .45 * abs(q) ** 2.4))); U.append((q * 1.4, t * .6))
    F = grid(nu, nv); n = len(V); V2 = [(v[0] * .97, .032 + (v[1] - .032) * .97, v[2]) for v in V]; add('Collar', V + V2, F + [tuple(q + n for q in f[::-1]) for f in F], U + U, mats, {'spine_03': 1.}, [rgba((1, 1, 1), 0)] * n * 2, True, [0] * len(F) + [1] * len(F))
    pth = [V[j * nu] for j in range(nv)] + [V[(nv - 1) * nu + i] for i in range(1, nu - 1)] + [V[j * nu + nu - 1] for j in range(nv)][::-1]; gold('CollarRim', tube(pth, .0038), {'spine_03': 1.})
def belt(z, h, m, off=.012, n=48, tilt=0., mw=None):
    V = []; U = []; W = []
    for j in range(7):
        t = j / 6
        for i in range(n + 1): a = 2 * pi * i / n; zz = z + (t - .5) * h + tilt * math.sin(a); p = ell(a, zz, off + .006 * math.sin(pi * t) + .002 * math.sin(a * 11 + j)); V.append(p); U.append((i / n * 5, t * (1 if m == 'RuneTrim' else .3))); W.append(wbody(z, p[0], 0))
    add('Belt%d' % len(MADE), V, [f[::-1] for f in grid(n + 1, 7)], U, m, W, [rgba(srgb(mw) if mw else (1, 1, 1), 0)] * len(V))
def bottle(a, z, s, m='Potion', off=.045):
    c = ell(a, z, off); W = wbody(z + .05, c[0], 0); v, f, uv = lathe(c, [(r * s, y * s) for r, y in ((.001, -.045), (.022, -.044), (.030, -.028), (.029, -.010), (.013, .008), (.010, .026), (.014, .029))]); add('Bottle%d' % len(MADE), v, f, uv, m, W)
    v, f, uv = lathe(c, [(r * s, y * s) for r, y in ((.0145, .024), (.0145, .030), (.010, .031), (.009, .046), (.001, .047))]); add('Cork%d' % len(MADE), v, f, uv, 'Leather', W, [rgba(srgb('6a4424'))] * len(v)); gold('Cord%d' % len(MADE), tube([c + np.array((0, 0, .03 * s)), ell(a, z + .10, .018)], .0016, 5), W)
def pouch(a, z, s, colr):
    c = ell(a, z, .035); W = wbody(z + .05, c[0], 0); v, f, uv = lathe(c, [(r * s, y * s) for r, y in ((.001, -.055), (.030, -.052), (.046, -.030), (.045, -.005), (.028, .022), (.020, .030), (.026, .044), (.018, .046))], 16); add('Pouch%d' % len(MADE), v, f, uv, 'Leather', W, [rgba(srgb(colr))] * len(v))
    gold('PCord%d' % len(MADE), tube([c + s * np.array((.022 * math.cos(b), .022 * math.sin(b), .030)) for b in np.linspace(0, 2 * pi, 14, endpoint=False)], .003, 5, True), W)
def drape(name, pts, width, m, W, swing=.5, tile=2.): # a hanging ribbon that faces outwards
    V = []; U = []; C = []; WW = []; n = len(pts); ws = [-1, -.5, 0, .5, 1]
    for i, p in enumerate(pts):
        p = np.asarray(p); o = np.array((p[0], p[1], 0.)); o /= np.linalg.norm(o) + 1e-9; sd = np.cross(o, (0, 0, 1.)); t = i / (n - 1)
        for w in ws: V.append(p + sd * w * width * .5 * (1 + .25 * t) + o * .006 * math.cos(w * 5 + t * 4)); U.append((w * .3, t * tile)); C.append(rgba((1, 1, 1), t * swing)); WW.append(W(p) if callable(W) else W)
    F = grid(5, n); add(name, V, F + [f[::-1] for f in F] if False else F, U, m, WW, C)

# ---------------- hair ----------------
HC = np.array((0, .018, 1.690)); HV = dict(V=[], F=[], U=[], W=[], C=[]); hc = [srgb(q) for q in spec['hair']]
def skull(d): h = hb.ray_cast(Vector(HC), Vector(d)); return h[3] if h[0] else .1
def slerp(a, b, t): o = math.acos(max(-1, min(1, float(a @ b)))); return a if o < 1e-4 else (a * math.sin((1 - t) * o) + b * math.sin(t * o)) / math.sin(o)
def nrm(v): v = np.asarray(v, float); return v / np.linalg.norm(v)
def lock(d0, d1, hang, width, lift, seed, front=False, curl=0., cf=60., flip=0., clear=.135, rise=0., lift0=None):
    r = random.Random(seed); d0, d1 = nrm(d0), nrm(d1); n1 = 3 if curl else 8; pts = []; outs = []
    for i in range(n1):
        d = slerp(d0, d1, i / (n1 - 1)); L = mix(lift if lift0 is None else lift0, lift, i / (n1 - 1)); q = HC + d * (skull(d) + L + rise * math.sin(pi * i / (n1 - 1)) * .5); pts.append(q); outs.append(d)
    n2 = max(3, int(hang / (.012 if curl else .032))); st = hang / n2; dr = nrm(pts[-1] - pts[-2]); ph = r.uniform(0, 6.28); amp = r.uniform(.003, .010)
    for i in range(1, n2 + 1):
        t = i / n2; dr = nrm(dr * .6 + np.array((d1[0] * (.05 + flip * t), d1[1] * (.05 + flip * t), -1 + flip * t * 1.2)) * .4); q = pts[-1] + dr * st
        if q[2] < 1.52:
            k = min(1, (1.52 - q[2]) / .07)
            if front: q[1] = min(q[1], mix(q[1], -clear - lift, k)); q[0] = math.copysign(min(max(abs(q[0]), .05), .125), q[0])
            else: q[1] = max(q[1], mix(q[1], clear + lift + .02 * k, k)); q[0] = math.copysign(min(abs(q[0]), .15), q[0])
        pts.append(q); outs.append(nrm((d1[0], d1[1], .0)) if abs(d1[0]) + abs(d1[1]) > .05 else d1)
    n = len(pts); b0 = len(HV['V']); tile = r.randrange(4); tone = r.uniform(.75, 1.25)
    for i, q in enumerate(pts):
        t = i / (n - 1); tn = nrm(pts[min(n - 1, i + 1)] - pts[max(0, i - 1)]); o = outs[i]; o = nrm(o - tn * (o @ tn)); sd = np.cross(tn, o); h = max(0, (i - n1 + 1) / max(1, n2))
        if curl and h > 0: a = ph + h * hang * cf; c = curl * min(1, h * 7) * (1 - .3 * h); q = q + sd * c * math.cos(a) + o * c * math.sin(a); o = nrm(o * math.cos(a * .5) + sd * math.sin(a * .5)); sd = np.cross(tn, o)
        elif h > 0: q = q + sd * amp * math.sin(ph + h * 6) * h + o * .5 * amp * math.sin(ph * 2 + h * 5) * h
        ww = width * (.7 + .5 * math.sin(pi * min(1, t * 1.1))) * (1 - .8 * t ** 7)
        for k, s in enumerate((-1, 0, 1)):
            p = q + sd * s * ww * .5 + o * (.18 * ww * (1 - s * s)); HV['V'].append(hs(p)); HV['U'].append((tile * .25 + .008 + k * .117, 1 - .92 * t)); c = mix(hc[0], hc[1], min(1, t * 1.7)) if t < .6 else mix(hc[1], hc[2], (t - .6) / .4); HV['C'].append(rgba(np.clip(c * tone, 0, 1))); z = p[2]; w = sm(1.40, 1.58, z); HV['W'].append({'head': w, 'spine_03': 1 - w})
    HV['F'] += [(b0 + i * 3 + k, b0 + i * 3 + k + 1, b0 + i * 3 + k + 4, b0 + i * 3 + k + 3) for i in range(n - 1) for k in (0, 1)]
def on_skull(d, lift): d = nrm(d); return HC + d * (skull(d) + lift)
def hat(seat, tilt, k, brimw, height, fold, col_, edge_, droop=.03, band='Band'):
    """A pointed felt hat: wide wavy brim, crooked crown, gold piping."""
    H = lambda n: {'head': 1.}; ct, st = math.cos(tilt), math.sin(tilt); S = lambda p: hs((p[0] * k + seat[0], (p[1] * ct - p[2] * st) * k + seat[1], (p[1] * st + p[2] * ct) * k + seat[2])); nu = 64; V = []; U = []; C = []; fe, ed = srgb(col_), srgb(edge_)
    def brim(r, t, a): wv = .024 * math.sin(a * 2 + .6) * t ** 1.5 + .014 * math.sin(a * 5 + 1) * t * t; R = r * (1 + .08 * abs(math.cos(a))) * (1 + .03 * math.sin(a * 7 + 2) * t); return (R * math.cos(a), R * math.sin(a) * 1.02, wv - droop * t * t * (1 + .8 * abs(math.cos(a))) + .018 * max(0, (t - .85) / .15))
    prof = [(.070 + (brimw + .029) * t, max(0, t * 1.15 - .15)) for t in np.linspace(0, 1, 13)]
    for side in (0, 1):
        for r, t in (prof if side == 0 else prof[::-1]):
            for i in range(nu): a = 2 * pi * i / nu; x, y, z = brim(r, t, a); V.append(S((x, y, z + (.005 if side == 0 else -.005) * (1 - .6 * t)))); U.append((x * 4, y * 4)); C.append(rgba(mix(fe, ed, t ** 4) if side == 0 else ed * .7))
    F = [f[::-1] for f in grid(nu, 26, True)]; base = len(V); nz = 44
    def spine(t): return np.array((.07 * math.sin(max(0, t - .3) * 4.2) * t * fold, .02 * t + .20 * fold * max(0, t - .42) ** 1.35 * 2, height * t - .40 * fold * height * 2 * max(0, t - .58) ** 1.6 * 1.6))
    for j in range(nz):
        t = j / (nz - 1); c = spine(t); d = nrm(spine(min(1, t + .01)) - spine(max(0, t - .01))); sx = nrm(np.cross((0, 1, 0), d)); sy = np.cross(d, sx); r = .101 * (1 - t) ** .82 + .004; fd = .12 * math.sin(t * 24 + 1.5) * math.exp(-((t - .5) / .25) ** 2) + .05 * math.sin(t * 47) * (t > .2)
        for i in range(nu): a = 2 * pi * i / nu; rr = r * (1 + fd * (1 + .7 * math.sin(a + t * 3))) * (1 + .05 * math.sin(3 * a + t * 9) * t); V.append(S(c + sx * rr * math.cos(a) * 1.05 + sy * rr * math.sin(a))); U.append((i / nu * 4, t * 3)); C.append(rgba(mix(fe, ed, .4 * max(0, math.sin(t * 24 + 1.5)) * (t > .3))))
    F += grid(nu, nz, True, base); add('Hat', V, F, U, 'Felt', H(0), C); V = []; U = []
    for j in range(7):
        t = j / 6; r = mix(.1035, .0945, t) + .004 * math.sin(pi * t)
        for i in range(nu + 1): a = 2 * pi * i / nu; V.append(S((r * math.cos(a) * 1.05, r * math.sin(a), mix(.004, .050, t)))); U.append((i / nu * 6, t))
    add('HatBand', V, grid(nu + 1, 7), U, band, H(0))
    for q, (zz, r) in enumerate(((.004, .1045), (.052, .0955))): v, f, uv = tube([S((r * math.cos(a) * 1.05, r * math.sin(a), zz)) for a in np.linspace(0, 2 * pi, 60, endpoint=False)], .0028 * k, 6, True); gold(f'Pipe{q}', (v, f, uv), H(0))
    return S, spine, brim
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'look_' + who + '.py')).read())
add('HairMesh', HV['V'], HV['F'], HV['U'], 'Hair', HV['W'], HV['C'])

def join(sel, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in sel: o.select_set(True)
    bpy.context.view_layer.objects.active = sel[0]; bpy.ops.object.join(); sel[0].name = name; sel[0].data.name = name
rest = [o for o in MADE if o.name not in ('Head', 'HairMesh')]; join(rest, 'Outfit')
for o in bpy.data.objects:
    if o.type == 'MESH': print(o.name, len(o.data.vertices), sum(len(p.vertices) - 2 for p in o.data.polygons), [m.name for m in o.data.materials])
raw = OUT + '.raw.glb'
bpy.ops.export_scene.gltf(filepath=raw, export_animations=False, export_materials='EXPORT', export_vertex_color='ACTIVE', export_all_influences=False, export_tangents=False, export_image_format='NONE', export_morph=True, export_morph_normal=True)

# ---------------- clips: Mesh2Motion (CC0), copied onto the same bone names ----------------
from pygltflib import *
g = GLTF2().load(raw); blob = bytearray(g.binary_blob()); idx = {n.name: i for i, n in enumerate(g.nodes)}; CT = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}
def acc(a, t, mm=False):
    while len(blob) % 4: blob.append(0)
    a = np.asarray(a, np.float32); g.bufferViews.append(BufferView(buffer=0, byteOffset=len(blob), byteLength=a.nbytes)); blob.extend(a.tobytes()); g.accessors.append(Accessor(bufferView=len(g.bufferViews) - 1, componentType=5126, count=len(a), type=t, min=[float(a.min())] if mm else None, max=[float(a.max())] if mm else None)); return len(g.accessors) - 1
g.animations = []
for name, src in spec['clips'].items():
    s = json.load(open(os.path.expanduser(f'~/clips/{src}.json'))); A = Animation(name=name, channels=[], samplers=[]); tm = {}
    for b, pth, tr in ((b, p, tr) for b, d in s.items() for p, tr in d.items()):
        if b not in idx or pth not in ('rotation', 'translation') or (pth == 'translation' and b != 'pelvis') or (pth == 'rotation' and b == 'root'): continue
        t = np.array(tr['t']); v = np.array(tr['v']).reshape(-1, 4 if pth == 'rotation' else 3)
        if len(v) != len(t): v = v.reshape(len(t), 3, -1)[:, 1]
        if len(v) > 1 and np.abs(v - v[0]).max() < 1e-5: v = v[:1]; t = t[:1]
        k = tuple(np.round(t, 5))
        if k not in tm: tm[k] = acc(t, 'SCALAR', True)
        A.samplers.append(AnimationSampler(input=tm[k], output=acc(v, 'VEC4' if pth == 'rotation' else 'VEC3'), interpolation='LINEAR')); A.channels.append(AnimationChannel(sampler=len(A.samplers) - 1, target=AnimationChannelTarget(node=idx[b], path=pth)))
    g.animations.append(A)
g.buffers[0].byteLength = len(blob); g.set_binary_blob(bytes(blob)); g.save(OUT); os.remove(raw); print(OUT, os.path.getsize(OUT) // 1000, 'KB')
