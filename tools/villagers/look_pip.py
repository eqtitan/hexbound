# Pip: a young apprentice in a robe a size too big, a floppy hat, a striped scarf, a satchel and a spell book
zs = np.concatenate([np.linspace(1.492, 1.05, 20), np.linspace(1.0, .06, 24)])
robe = sheet('Robe', zs, None, .010, 9, .018, 2.4, ['Robe', 'Lining'], 96); strip('RobeHem', robe, rowi(robe, 42) + [42 * 96], rowi(robe, 40) + [40 * 96], 14)
strip('RobeFront', robe, [j * 96 + 47 for j in range(8, 43)], [j * 96 + 50 for j in range(8, 43)], 9, 'RuneTrim', .006)
sleeve('Sleeve', .115, .635, [(0, .082), (.45, .078), (.8, .090), (1, .110)], .07, ['Robe', 'Lining'], .007, 'RuneTrim')
capelet('Capelet', .165, ['Mantle', 'Lining'], .020, .20, True, 8, .006, seed=2.)
belt(1.06, .045, 'Leather', .016, mw='5a3418')
V, F, U = tube([ell(0, 1.06, .024) + np.array((x, 0, z)) for x, z in ((-.028, -.026), (0, -.028), (.028, -.026), (.030, 0), (.028, .026), (0, .028), (-.028, .026), (-.030, 0))], .0042, 6, True); gold('Buckle', (V, F, U), wbody(1.06, 0, 0))
# scarf: two fat loops and two tails
def scarf(name, z, r, th, ph): 
    n = 40; pts = [np.array((r * math.sin(a), .026 - r * 1.02 * math.cos(a), z + .010 * math.sin(a + ph) + .004 * math.sin(3 * a))) for a in np.linspace(0, 2 * pi, n, endpoint=False)]; V, F, U = tube(pts, [th * (1 + .10 * math.sin(i * 1.3)) for i in range(n)], 10, True); U = [(q % 10 / 10 * .5, (q // 10) / n * 7) for q in range(len(V))]; V = [(v[0], v[1], z + (v[2] - z) * 1.25) for v in V]; add(name, V, F, U, 'Scarf', {'spine_03': .6, 'neck_01': .4}, [rgba((1, 1, 1), 0)] * len(V))
scarf('Scarf1', 1.492, .082, .021, 0.); scarf('Scarf2', 1.522, .070, .019, 2.)
for s, L, w in ((.055, .36, .062), (.010, .27, .058)): drape(f'Tail{L}', [ell(s + .02 * math.sin(q * 5), 1.47 - q, .042 + .008 * math.sin(q * 9)) for q in np.linspace(0, L, 14)], w, 'Scarf', lambda p: wbody(p[2], p[0], 0), .45, L * 5)
# satchel strap across the chest, satchel and book on the hip
def ringz(a): return 1.235 - .235 * math.sin(a)
V = []; U = []; W = []; n = 60
for i in range(n + 1):
    a = 2 * pi * i / n
    for e in (-1, 1): z = ringz(a) + e * .014; p = ell(a, z, .030); V.append(p); U.append((i / n * 6, (e + 1) * .1)); W.append(wbody(z, p[0], 0))
F = [(2 * k, 2 * k + 2, 2 * k + 3, 2 * k + 1) for k in range(n)]; add('Strap', V, F, U, 'Leather', W, [rgba(srgb('6a4020'))] * len(V))
def box(name, c, ax, half, m, colr, W, rnd=.0, uvs=3.):
    ax = np.array(ax, float); vs = [np.array(c) + sum(ax[k] * half[k] * s[k] for k in range(3)) for s in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1))]; V = []; F = []; U = []
    for f in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)): b = len(V); V += [vs[i] for i in f]; F.append((b, b + 1, b + 2, b + 3)); U += [(0, 0), (.3 * uvs, 0), (.3 * uvs, .3 * uvs), (0, .3 * uvs)]
    add(name, V, F, U, m, W, [rgba(srgb(colr))] * len(V), False)
a = pi / 2; c = ell(a, .93, .055); out = np.array((1, 0, 0.)); al = np.array((0, 1, 0.)); up = np.array((0, 0, 1.)); Wh = wbody(1.0, .2, 0); ax = [al, up, out]
box('Satchel', c, ax, (.080, .062, .026), 'Leather', '5a3418', Wh); box('Flap', c + np.array((.006, 0, .024)), ax, (.084, .044, .027), 'Leather', '7a4a24', Wh)
gold('SatchelPin', octa(c + np.array((.036, 0, -.018)), .006, .009, .009, 8), Wh)
a = -pi / 2 + .1; c = ell(a, .955, .050); out = nrm(ell(a, .955, 1) * (1, 1, 0)); al = np.cross(up, out); ax = [al, nrm(up + .2 * al), out]; Wh = wbody(1.0, -.2, 0)
box('BookCover', c, ax, (.056, .076, .0215), 'Leather', '7a1f3d', Wh); box('BookPages', c + al * .003, ax, (.0545, .0725, .0165), 'Paper', 'e8dcc0', Wh); gem('BookGem', c + out * .024, (.012, .012, .016), Wh)
for sx in (-1, 1):
    for sz in (-1, 1): gold(f'BookCorner{sx}{sz}', octa(c + ax[0] * sx * .050 + ax[1] * sz * .070 + out * .020, .009, .009, .009, 5), Wh)
bottle(.62, .945, .95); pouch(-.62, .955, .8, '4a2c1c')
# hat, pushed back so the face shows, with a feather and stars
S, spine, brim = hat((0, .030, 1.752), math.radians(-22), 1.03, .160, .36, 1.35, '1d6b45', 'c9702a', .040, 'Band')
gem('HatGem', (0, 0, 0), (.0001, .0001, .0001), {'head': 1.})
V, F, U = octa((0, 0, 0), .012, .008, .016); add('HatStar', [np.array(S((0, -.110, .027))) + np.array(v) for v in V], F, U, 'Gem', {'head': 1.}, None, False)
gold('HatRing', tube([np.array(S((.022 * math.cos(a), -.109, .027 + .022 * math.sin(a)))) for a in np.linspace(0, 2 * pi, 18, endpoint=False)], .0036, 6, True), {'head': 1.})
q = S(spine(1.)); gold('Bell', lathe(q + np.array((0, 0, -.028)), [(.001, .016), (.010, .013), (.013, .002), (.016, -.008), (.013, -.009), (.001, -.008)], 12), {'head': 1.})
fb_, ft = np.array(S((.100, .02, .02))), np.array((.15, .15, .17)); V = []; U = []
for i in range(14):
    t = i / 13; c = fb_ + np.array((.055 * t, .17 * t, .14 * t - .10 * t * t)); w = .024 * math.sin(pi * min(1, t * .9 + .08)) ** .7
    for e in (-1, 0, 1): V.append(c + np.array((.25 * w * e, -.3 * w * e, w * e)) + np.array((.004 * (1 - e * e), 0, 0))); U.append((.5 + .24 * e, 1 - .9 * t))
add('Feather', V, grid(3, 14), U, 'Feather', {'head': 1.}, [rgba((1, 1, 1))] * len(V))
# messy ginger hair that sticks out from under the hat
k = 0
for L in range(4):
    for i in range(56):
        az = (i + .5 * (L % 2)) / 56 * 2 * pi; sx, cy = math.sin(az), math.cos(az) # 0 = front
        if abs(sx) < .5 and cy > 0: low = rng.uniform(.34, .66); hang = rng.uniform(.004, .030) # fringe
        elif cy > .15: low = rng.uniform(.05, .3); hang = rng.uniform(.03, .06)
        else: low = rng.uniform(-.30, -.1); hang = rng.uniform(.04, .085)
        sw = .45 if (abs(sx) < .6 and cy > 0) else 0.; lock((sx * .5 - .25 * (sw > 0), -cy * .5, .85), (sx + sw * rng.uniform(.2, 1.3) + rng.normal(0, .08), -cy + rng.normal(0, .08), low), hang, .024, .006 + .0065 * L + rng.uniform(0, .014), k, flip=rng.uniform(.5, 2.0), rise=.01, clear=.10); k += 1
