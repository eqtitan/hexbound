# Mirelle: the merchant. Big dark curls under a silk headscarf, gold everywhere, a fringed shawl and a full purse
zs = np.concatenate([np.linspace(1.506, 1.05, 20), np.linspace(1.0, .015, 24)])
robe = sheet('Robe', zs, None, 0., 15, .020, 3.1, ['Robe', 'Lining'], 100, .6)
for j, n in ((41, 'A'), (33, 'B')): strip('RobeHem' + n, robe, rowi(robe, j) + [j * 100], rowi(robe, j - 2) + [(j - 2) * 100], 18)
zo = np.linspace(1.03, .42, 16); apron = sheet('Overskirt', zo, lambda z: (.55 + .35 * sm(1., .4, z), 2 * pi - .55 - .35 * sm(1., .4, z)), .022, 12, .020, .3, ['Mantle', 'Lining'], 90, .6); strip('OverHem', apron, rowi(apron, 15), rowi(apron, 13), 14); edge('OverRim', apron, rowi(apron, 15), .004)
sleeve('Sleeve', .115, .56, [(0, .085), (.35, .095), (.8, .105), (.93, .06), (1, .052)], .01, ['Robe', 'Lining'], .010)
for s in (-1, 1):
    for q, x in enumerate((.560, .574, .590)): gold(f'Bangle{s}{q}', tube([(s * x, .056 + .046 * math.cos(a), 1.443 + .046 * math.sin(a)) for a in np.linspace(0, 2 * pi, 20, endpoint=False)], .0042, 6, True), {'lowerarm_l' if s > 0 else 'lowerarm_r': 1.})
sh = capelet('Shawl', .27, ['Shawl', 'Lining'], .020, .10, True, 9, .010, point=.45, seed=1.)
for i in range(2, 70, 2): # fringe with little coins
    p = np.array(sh[0][15 * 72 + i]); w = sh[1][15 * 72 + i]; gold(f'Fringe{i}', tube([p, p + np.array((0, 0, -.03))], .0014, 4), w)
    if i % 4 == 0: gold(f'FCoin{i}', octa(p + np.array((0, 0, -.036)), .009, .003, .009, 8), w)
belt(1.055, .075, 'Shawl', .024); gold('BeltRim', tube([ell(a, 1.020, .036) for a in np.linspace(0, 2 * pi, 48, endpoint=False)], .0035, 6, True), wbody(1.055, 0, 0))
for i in range(26):
    a = 2 * pi * i / 26; p = ell(a, .998, .038); gold(f'WCoin{i}', octa(p, .012 * abs(math.cos(a)) + .003, .012 * abs(math.sin(a)) + .003, .012, 8), wbody(1.05, p[0], 0))
drape('Sash', [ell(.75, z, .034 + .02 * (1.03 - z)) for z in np.linspace(1.03, .55, 14)], .085, 'Shawl', lambda p: wbody(p[2], p[0], 0), .6, 1.4)
pouch(-.95, .94, 1.25, '6a3a1a'); bottle(1.35, .94, 1.05); bottle(1.62, .95, .85); bottle(-1.5, .95, .9)
# necklaces
for k, (dz, r) in enumerate(((.045, .0026), (.085, .0030), (.130, .0026))):
    pts = [ell(a, 1.462 - dz * math.cos(min(1, abs(a) / 1.1) * pi / 2), .036 + .002 * k) for a in np.linspace(-1.1, 1.1, 27)]; gold(f'Neck{k}', tube(pts, r, 5), {'spine_03': 1.})
    if k: 
        for q in range(5, 22, 2): p = np.array(pts[q]); gold(f'NCoin{k}{q}', octa(p + np.array((0, -.003, -.010)), .008, .003, .009, 8), {'spine_03': 1.})
gem('NeckGem', ell(0, 1.305, .046), (.015, .010, .020), {'spine_03': 1.}, n=8)
# headscarf: tied over the brow, knotted at the side, with a row of coins
def sc(a, t, lift=.016): # t 0 = brow edge, 1 = crown
    e = mix(.50 - .52 * (1 - math.cos(a)) * .5, 1.5, t); return on_skull((math.sin(a) * math.cos(min(1.55, e)), -math.cos(a) * math.cos(min(1.55, e)), math.sin(min(1.55, e))), lift + .020 * math.sin(t * pi * .5) + .0035 * math.sin(a * 9 + t * 14) * (1 - t))
nu, nv = 60, 14; V = [sc(2 * pi * i / nu, j / (nv - 1)) for j in range(nv) for i in range(nu + 1)]; add('Headscarf', [hs(v) for v in V], grid(nu + 1, nv), [(i / nu * 2.2, j / nv * .8) for j in range(nv) for i in range(nu + 1)], 'Shawl', {'head': 1.}, [rgba((1, 1, 1), 0)] * len(V))
gold('ScarfRim', tube([sc(a, .015, .019) for a in np.linspace(0, 2 * pi, 60, endpoint=False)], .0030, 6, True), {'head': 1.}, head=True)
for i in range(-9, 10): p = sc(i * .135, 0., .020); gold(f'SCoin{i}', octa(p + np.array((0, -.001, -.007)), .0075, .003, .0085, 8), {'head': 1.}, head=True)
gem('ScarfGem', sc(0, .10, .021), (.011, .007, .013), {'head': 1.}, True, 8)
kn = sc(1.9, .12, .022); V, F, U = lathe(kn, [(.001, -.02), (.018, -.014), (.024, 0), (.018, .014), (.001, .02)], 12); add('Knot', [hs(v) for v in V], F, U, 'Shawl', {'head': 1.}, [rgba((1, 1, 1), 0)] * len(V))
for q, dx in enumerate((.010, .030)): drape(f'KnotTail{q}', [hs(kn + np.array((dx * t * 1.5 + .01, .02 * t + q * .02, -.20 * t))) for t in np.linspace(0, 1, 12)], .045, 'Shawl', {'head': 1.}, .5, .6)
# curls
k = 0
for L in range(5):
    for i in range(30):
        az = mix(.74, 2 * pi - .74, (i + .23 * L) / 30); sx, cy = math.sin(az), math.cos(az); e0 = .36 - .52 * (1 - cy) * .5 - .10 * L; front = cy > .25 and L > 1; lf = .012 + .009 * (L % 3) + .012 * (i % 2)
        lock((sx, -cy, e0), (sx, -cy, e0 - .06), rng.uniform(.14, .27), .015, lf, k, front=front, curl=rng.uniform(.010, .018), cf=rng.uniform(80, 120), clear=.118, flip=.35, lift0=.004); k += 1
for i in range(9): lock((-.25 + .07 * i, -.55, .9), (-.42 + .105 * i, -1, .40 - .05 * abs(i - 4) * .3), rng.uniform(.012, .03), .012, .012, 700 + i, True, curl=.007, cf=160)
# hoop earrings
for s in (-1, 1):
    e = np.array(P[va][np.argmax(P[va][:, 0] * s - 3 * np.abs(P[va][:, 2] - 1.635))]); e[2] = 1.628; e[0] += s * .004; gold(f'Hoop{s}', tube([e + np.array((s * .004, .024 * math.cos(a), -.026 + .026 * math.sin(a))) for a in np.linspace(0, 2 * pi, 26, endpoint=False)], .0028, 6, True), {'head': 1.}, head=True); gem(f'HoopGem{s}', e + np.array((s * .004, 0, -.050)), (.006, .006, .010), {'head': 1.}, True)
