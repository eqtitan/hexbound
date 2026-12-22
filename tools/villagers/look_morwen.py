# Elder Morwen: tall, silver hair to the waist, a crescent-moon crown, layered midnight robes with a high collar
zs = np.concatenate([np.linspace(1.514, 1.05, 20), np.linspace(1.0, .015, 24)])
robe = sheet('Robe', zs, None, 0., 13, .016, .4, ['Robe', 'Lining'], 96); strip('RobeHem', robe, rowi(robe, 41) + [41 * 96], rowi(robe, 39) + [39 * 96], 18)
zo = np.concatenate([np.linspace(1.47, 1.05, 18), np.linspace(1.0, .05, 24)])
gown = sheet('Gown', zo, lambda z: (.30 + .28 * sm(1.1, .1, z), 2 * pi - .30 - .28 * sm(1.1, .1, z)), .016, 11, .022, 1.7, ['Mantle', 'Lining'], 96, .6); strip('GownHem', gown, rowi(gown, 40), rowi(gown, 38), 16)
for i, n in ((1, 'A'), (94, 'B')): strip('GownEdge' + n, gown, coli(gown, i), coli(gown, i + (3 if i == 1 else -3)), 11); edge('GownRim' + n, gown, coli(gown, 0 if i == 1 else 95))
sleeve('Sleeve', .115, .60, [(0, .080), (.45, .070), (.75, .085), (1, .125)], .13, ['Mantle', 'Lining'], .006, 'RuneTrim'); sleeve('Under', .12, .605, [(0, .07), (.5, .052), (1, .040)], 0, ['Robe', 'Lining'], .001)
capelet('Capelet', .20, ['Mantle', 'Lining'], .020, .30, True, 10, .006, point=.0)
collar(.080, .165, .185, .03, ['Mantle', 'Lining'], 2.15)
belt(1.055, .055, 'RuneTrim', .022); 
for dz in (-.03, .03): gold(f'BeltRim{dz}', tube([ell(a, 1.055 + dz, .024) for a in np.linspace(0, 2 * pi, 48, endpoint=False)], .0035, 6, True), wbody(1.055, 0, 0))
# front panel with runes, and a moon clasp
for e, (i, j_) in enumerate(((44, 46), (52, 50))): strip(f'Tabard{e}', robe, [q * 96 + i for q in range(17, 41)], [q * 96 + j_ for q in range(17, 41)], 10, 'RuneTrim', .005)
def crescent(c, R, w, a0, a1, n=30, tiltx=0.): return [np.array(c) + np.array((R * math.cos(a), tiltx * R * math.sin(a), R * math.sin(a))) for a in np.linspace(math.radians(a0), math.radians(a1), n)], [.0012 + w * math.sin(pi * i / (n - 1)) ** .8 for i in range(n)]
p = ell(0, 1.055, .034); gold('Clasp', tube(*crescent(p, .034, .009, 130, 410), 8), wbody(1.055, 0, 0)); gem('ClaspGem', p, (.013, .010, .018), wbody(1.055, 0, 0))
# moon pendant on two chains
for k, dz in enumerate((.10, .13)): gold(f'Chain{k}', tube([ell(a, 1.445 - dz * math.cos(a * 1.5) ** 1.0 * (abs(a) < 1.05), .040 + .006 * k) for a in np.linspace(-1.0, 1.0, 25)], .0020, 5), {'spine_03': 1.})
p = ell(0, 1.30, .042); gold('Pendant', tube(*crescent(p, .024, .006, 130, 410), 8), {'spine_03': 1.}); gem('PendGem', p + np.array((0, -.002, 0)), (.009, .007, .013), {'spine_03': 1.})
bottle(1.15, .955, 1.0); bottle(1.42, .945, .8, 'Potion'); pouch(-1.2, .955, .95, '1c1430')
# crown: a band around the brow, a great crescent behind the head, small moons at the temples
band = [on_skull((math.sin(a), -math.cos(a) * 1.0, .52 - .10 * (1 - math.cos(a)) * .5), .007) for a in np.linspace(0, 2 * pi, 60, endpoint=False)]
gold('Circlet', tube(band, .0036, 6, True), {'head': 1.}, head=True); f0 = band[0]
gem('BrowGem', f0 + np.array((0, -.006, .004)), (.009, .006, .015), {'head': 1.}, True)
for s in (-1, 1):
    q = on_skull((s * .42, -.9, .50), .008); gold(f'BrowMoon{s}', tube(*crescent(q, .010, .0028, 20 if s > 0 else -120 + 0, 300 if s > 0 else 160, 16), 6), {'head': 1.}, head=True)
    q = on_skull((s * 1, -.05, .30), .012); gold(f'Drop{s}', tube([q, q + np.array((s * .004, 0, -.03)), q + np.array((s * .005, 0, -.06))], .0014, 5), {'head': 1.}, head=True); gem(f'DropGem{s}', q + np.array((s * .005, 0, -.074)), (.006, .006, .013), {'head': 1.}, True)
pt, rd = crescent((0, .075, 1.815), .150, .014, -38, 218, 48); pt = [q + np.array((0, .02 * ((q[2] - 1.815) / .15), 0)) for q in pt]
pt, rd = crescent((0, .070, 1.800), .155, .0135, 152, 388, 48); V, F, U = tube(pt, rd, 10); V = [(v[0], .070 + (v[1] - .070) * .45, v[2]) for v in V]; gold('MoonCrown', (V, F, U), {'head': 1.}, head=True)
for s in (-1, 1): q = pt[0] if s < 0 else pt[-1]; gem(f'HornGem{s}', q + np.array((0, 0, .016)), (.007, .007, .016), {'head': 1.}, True)
gem('CrownGem', (0, .062, 1.662 + .16), (.012, .008, .02), {'head': 1.}, True)
gold('CrownStem', tube([on_skull((0, .55, .85), .0), np.array((0, .068, 1.80))], .004, 6), {'head': 1.}, head=True)
# hair: centre parting, swept behind the ears, long down the back, two locks in front
k = 0
for L in range(4):
    for i in range(24):
        f = (i + .5 * (L % 2)) / 23
        for s in (-1, 1):
            y0 = mix(-.72, .75, f); y1 = mix(-.12, 1.2, f ** .8); lock((s * .06, y0, .95 - .25 * abs(y0)), (s * mix(1, .12, f ** 1.6), y1, mix(-.02, -.42, min(1, f * 1.4))), rng.uniform(.40, .54) - .03 * L, .034, .005 + .0045 * L, k, clear=.150, lift0=.003 + .003 * L); k += 1
for s in (-1, 1):
    for i in range(12): lock((s * .06, -.74 + .014 * i, .72 + .012 * i), (s * 1.0, -.42 + .03 * i, .10 - .02 * i), rng.uniform(.34, .44), .022, .007 + .002 * (i % 4), 900 + k, True, clear=.128); k += 1
