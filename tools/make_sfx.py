#!/usr/bin/env python3
"""Mixes every sound effect in res://sfx/ from recorded layers and synthesis.

Sources (see CREDITS.md): the Oculus Audio Pack (CC BY 4.0) and the CC0 collections in
github.com/Robj1925/free-sfx-library. Needs numpy, scipy, soundfile and ffmpeg.
  make_sfx.py OCULUS_OGG_DIR FREE_SFX_SOUNDS_DIR OUT_DIR [name ...]
"""
import glob, os, subprocess, sys, tempfile
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, resample_poly, fftconvolve
SR = 44100
OC, FR, OUT = [os.path.abspath(p) + "/" for p in sys.argv[1:4]]
ONLY = sys.argv[4:]
L = FR + "lavender-cc0-sounds/"
PRE = {"O": OC, "R": L + "80-CC0-RPG-SFX/", "C": L + "80-CC0-creature-SFX/", "D": L + "80-CC0-creature-sfx-2/",
       "B": L + "75-cc0-breaking-falling-hit-sfx/bfh1_", "W": L + "Micro Pack - Organic Wooshes/", "K": L + "kenney_rpgaudio/Audio/",
       "S": FR + "sfx-kit/", "E": FR + "redeclipse-ambience/", "X": L + "100-CC0-SFX/", "Y": L + "100-cc0-sfx-2/sfx100v2_"}
rng = np.random.default_rng(1)
_cache = {}


def load(name):
    if name not in _cache:
        k, rest = name.split(":", 1)
        hits = sorted(glob.glob(glob.escape(PRE[k]) + rest + ".*")) or sorted(glob.glob(glob.escape(PRE[k]) + "**/" + rest + ".*", recursive=True))
        if not hits: raise SystemExit("missing source " + name)
        x, r = sf.read(hits[0], always_2d=True)
        x = resample_poly(x, SR, r, axis=0) if r != SR else x
        x = np.repeat(x, 2, 1) if x.shape[1] == 1 else x[:, :2]
        _cache[name] = x / (np.abs(x).max() + 1e-9)
    return _cache[name]


def flt(x, kind, f): return sosfilt(butter(2, min(f, SR * .45), kind, fs=SR, output="sos"), x, axis=0)


def lay(src, db=0., at=0., semi=0., start=0., dur=None, lp=None, hp=None, fin=.002, fout=.04, rev=False):
    """One layer: a recording (or an array) shifted, trimmed, pitched and filtered."""
    x = load(src) if isinstance(src, str) else src
    if x.ndim == 1: x = np.repeat(x[:, None], 2, 1)
    x = x[int(start * SR):]
    if semi:
        n = int(len(x) / 2 ** (semi / 12)); t = np.linspace(0, len(x) - 1, n)
        x = np.stack([np.interp(t, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1)
    if dur: x = x[:int(dur * SR)]
    if rev: x = x[::-1]
    x = x.copy()
    if lp: x = flt(x, "low", lp)
    if hp: x = flt(x, "high", hp)
    a, b = min(len(x), int(fin * SR)), min(len(x), int(fout * SR))
    if a: x[:a] *= np.linspace(0, 1, a)[:, None]
    if b: x[-b:] *= np.linspace(1, 0, b)[:, None]
    return at, x * 10 ** (db / 20)


def T(d): return np.arange(int(d * SR)) / SR
def env(d, a=.005, k=5.): t = T(d); return np.minimum(1, t / a) * np.exp(-k * t / d)
def boom(f0=110, f1=38, d=.6, k=5.): t = T(d); f = f1 + (f0 - f1) * np.exp(-t * 14); return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(d, .003, k)
def tone(f, d, k=5., a=.005, harm=(1, .35, .12), det=.003):
    t = T(d); s = sum(h * (np.sin(2 * np.pi * f * (i + 1) * t) + np.sin(2 * np.pi * f * (i + 1) * (1 + det) * t + 1)) for i, h in enumerate(harm)); return s * env(d, a, k) * .5
def bell(f, d=1.6, k=6.):
    t = T(d); return sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-k * r ** .6 * t / d) for r, a in ((1, 1), (2.01, .5), (2.99, .35), (4.17, .22), (5.43, .14), (6.8, .08))) * np.minimum(1, t / .002)
def sweep(f0, f1, d, k=3., a=.01, fm=0., fr=0.):
    t = T(d); f = f0 * (f1 / f0) ** (t / d) * (1 + fm * np.sin(2 * np.pi * fr * t)); return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(d, a, k)
def hiss(d, f0, f1, k=3., a=.02, q=.35):
    """Noise pushed through a moving band: whooshes and flames."""
    n = int(d * SR); x = rng.standard_normal(n); out = np.zeros(n); st = 512; w = np.hanning(st * 2); fq = np.fft.rfftfreq(st * 2, 1 / SR) + 1
    x = np.pad(x, st)
    for i in range(0, n - st, st):
        f = f0 * (f1 / f0) ** (i / n); s = np.fft.rfft(x[i:i + 2 * st] * w) * np.exp(-(np.log(fq / f) / q) ** 2); y = np.fft.irfft(s); m = min(2 * st, n - i); out[i:i + m] += y[:m]
    return out / (np.abs(out).max() + 1e-9) * env(d, a, k)
def zap(d=.5, rate=70, k=3., f=2400):
    """Electric arcs: irregular bright clicks over a buzzing carrier."""
    n = int(d * SR); x = np.zeros(n)
    for p in np.cumsum(rng.exponential(SR / rate, int(rate * d * 2))).astype(int):
        if p >= n - 400: break
        m = rng.integers(80, 400); x[p:p + m] += rng.standard_normal(m) * np.exp(-np.arange(m) / (m * .2)) * rng.uniform(.3, 1)
    t = T(d); x = flt(x[:, None], "high", f * .5)[:, 0]; saw = ((t * 110) % 1 - .5) * ((rng.standard_normal(n // 200 + 1).repeat(200)[:n]) > -.2) * .5
    return (x + saw * .7) * env(d, .002, k)


_ir = {}
def verb(x, wet, size=1.2, bright=5200):
    if size not in _ir:
        t = T(size); r = np.random.default_rng(9); ir = r.standard_normal((len(t), 2)) * np.exp(-6.2 * t / size)[:, None]; ir[:int(.012 * SR)] = 0
        ir = flt(flt(ir, "low", bright), "high", 180); _ir[size] = ir / np.sqrt((ir ** 2).sum(0))
    y = np.pad(x, ((0, int(size * SR)), (0, 0))); w = np.stack([fftconvolve(x[:, c], _ir[size][:, c]) for c in (0, 1)], 1)
    y[:len(w)] += w[:len(y)] * wet; return y


def loud(x):
    """Level of the loudest 100 ms, weighted so that bass counts less (phone speakers)."""
    m = flt(x, "high", 250).mean(1); w = int(.1 * SR); m = np.pad(m, (0, w)); return np.sqrt(np.convolve(m ** 2, np.ones(w) / w, "valid").max() + 1e-12)


def save(name, layers, db=-15., wet=.0, size=1.2, stereo=False, drive=1.0, dur=None):
    if ONLY and not any(name.startswith(o) for o in ONLY): return
    n = max(int(a * SR) + len(x) for a, x in layers); m = np.zeros((n, 2))
    for a, x in layers: i = int(a * SR); m[i:i + len(x)] += x
    if wet: m = verb(m, wet, size)
    m = flt(m, "high", 35)
    m *= 10 ** (db / 20) / loud(m) * drive
    pk = np.abs(m)
    m = np.where(pk > .6, np.sign(m) * (.6 + .36 * np.tanh((pk - .6) / .36)), m) # soft knee, never clips
    if dur: m = m[:int(dur * SR)]
    e = np.abs(m).max(1); last = np.nonzero(e > .0012)[0]; m = m[:min(len(m), last[-1] + 400)]
    f = min(len(m), int(.03 * SR)); m[-f:] *= np.linspace(1, 0, f)[:, None]
    write(name, m if stereo else m.mean(1, keepdims=True))


def write(name, m, q="4"):
    with tempfile.NamedTemporaryFile(suffix=".wav") as t:
        sf.write(t.name, m, SR, subtype="PCM_16")
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", t.name, "-c:a", "libvorbis", "-q:a", q, OUT + name + ".ogg"], check=True)
    print(f"{name:20} {len(m)/SR:5.2f}s peak {np.abs(m).max():.2f} loud {20*np.log10(loud(np.repeat(m,2,1) if m.shape[1]==1 else m)):.1f} dB")


def loop(name, layers, secs, fade=2.5, db=-26., q="2"):
    """Ambience bed: long layers, tail folded over the head so that it loops without a seam."""
    if ONLY and not any(name.startswith(o) for o in ONLY): return
    n, f = int(secs * SR), int(fade * SR); m = np.zeros((n + f, 2))
    for src, g, lp, hp in layers:
        x = load(src)
        if lp: x = flt(x, "low", lp)
        if hp: x = flt(x, "high", hp)
        x = x / (np.sqrt((x ** 2).mean()) + 1e-9)
        # repeat short sources with their own crossfade
        cf = min(int(1.2 * SR), len(x) // 5); y = np.zeros((n + f + len(x), 2)); w = np.ones(len(x)); w[:cf] = np.sin(np.linspace(0, np.pi / 2, cf)); w[-cf:] = np.cos(np.linspace(0, np.pi / 2, cf)); i = 0
        while i < n + f: y[i:i + len(x)] += x * w[:, None]; i += len(x) - cf
        m += y[:n + f] * 10 ** (g / 20)
    t = np.linspace(0, np.pi / 2, f)[:, None]; m[:f] = m[:f] * np.sin(t) + m[n:] * np.cos(t); m = m[:n]
    m *= 10 ** (db / 20) / np.sqrt((m ** 2).mean()); m = np.tanh(m * 1.2) / 1.2
    write(name, m, q)


# --- The witch's spells ------------------------------------------------------
for i in (1, 2, 3):
    p = (i - 2) * 1.2
    # Hex-bolt: a snapped ignition, a rush of flame and a dark magical whine.
    save(f"cast_{i}", [lay(f"R:spell_fire_0{[6, 1, 2][i-1]}", 0, 0, -3 + p, dur=.6), lay(f"O:SWSH_Swoosh_OS_0{i+1}", -3, 0, 2 + p, start=.05), lay(sweep(1350 + 90 * i, 260, .34, 4, .004, .05, 38), -9),
         lay(sweep(190, 60, .22, 4), -4), lay(bell(1760 * 2 ** (p / 12), .7), -19, .02)], -17, .16, .9)
    # It lands: fire bursts, body thump, a scatter of sparks.
    save(f"burst_{i}", [lay(boom(150, 45, .5), 1), lay(f"R:spell_fire_0{[4, 3, 6][i-1]}", -2, 0, -4 + p, start=.02 if i != 1 else .2, dur=.8), lay(f"S:impact-heavy-{['soft','firm','hard'][i-1]}", -3, 0, p), lay(hiss(.5, 5200, 900, 5, .002), -9), lay(zap(.35, 50, 4), -17, .03)], -17, .2, 1.1)
    save(f"hit_{i}", [lay(f"O:FGHTImpt_PunchHarder_OS_0{i}", 0, 0, -1 + p), lay(boom(180, 60, .2, 6), -4), lay(hiss(.16, 3800, 1200, 5, .001), -10), lay(f"B:hit_0{i}", -6)], -19, .06, .5)
# Frost Nova: a breath drawn in, the crack, ice racing outward, glass rain and a cold tail.
save("nova", [lay("S:reverse-whoosh-short-strong", -9, 0, 2, dur=.35), lay(boom(130, 34, 1.1, 5), 2, .1), lay("O:GLASBrk_WindowPaneSmallBreak_OS_01", -1, .1, -5), lay("B:glass_breaking_03", -3, .16, -7), lay("B:rock_breaking_03", -5, .1, -3),
     lay(hiss(1.3, 7500, 700, 3.2, .01), -5, .1), lay("B:glass_falling_02", -9, .42, 1), lay("B:glass_falling_04", -11, .7, 4), lay("S:shimmer-medium-bright", -11, .15, 3), lay(bell(1244.5, 2.2), -16, .12), lay(bell(1864.7, 2.0), -19, .2)], -13, .32, 2.2, True)
# Hex Chain: a tearing arc over a thunderclap.
save("chain", [lay(zap(.75, 130, 3), 0), lay(zap(.5, 60, 2, 4000), -4, .06), lay("Y:thunder_01", -3, 0, 5, dur=1.8, fout=1.0), lay(boom(170, 42, .8), 0), lay(sweep(2600, 240, .3, 4, .002, .2, 60), -10), lay("O:METLImpt_HammerAnvil_OS_01", -14, 0, -7), lay(hiss(.7, 6000, 1500, 5, .002), -9)], -14, .26, 1.8, True)
for i in (1, 2, 3):
    save(f"arc_{i}", [lay(zap(.3, 120, 4, 3000 + 400 * i), 0), lay(sweep(2100 + 200 * i, 500, .14, 5, .001, .2, 90), -9), lay(boom(210, 70, .18, 6), -6)], -20, .12, .8)
    save(f"dodge_{i}", [lay(f"O:SWSH_Swoosh_OS_0{i+1}", 0, 0, -3 + i), lay(f"O:CLOTHMvmt_ClothingMovement_OS_0{i}", -5, 0, 2, start=.1), lay(hiss(.45, 700, 3600, 3, .05), -9), lay("S:shimmer-short-soft", -20, .05, 5)], -21, .12, .8)
save("jump", [lay("O:CLOTHMvmt_ClothingMovement_OS_02", 0, 0, 3, start=.08), lay("O:WHSH_WhooshMedium_OS_02", -4)], -27)
save("ready", [lay(bell(1568, .9), 0), lay(bell(2349, .8), -5, .06)], -29, .3, 1.2)
save("denied", [lay("O:UIAlert_MagicalError_OS_01", 0, 0, -2), lay(tone(110, .22, 5), -8)], -25, .05)

# --- The witch herself -------------------------------------------------------
for i in (1, 2, 3):
    save(f"hurt_{i}", [lay(f"O:VOXFem_Female02Hurt_OS_0{i}", 0, .02, 0), lay(f"O:FGHTImpt_PunchRegular_OS_0{i}", -5), lay(boom(140, 50, .25), -6), lay(sweep(500, 140, .25, 4), -16)], -18, .12, .8)
save("fall", [lay("O:VOXFem_Female02Death_OS_02", 0), lay("O:MUSCStngr_LossOrchestral_OS_01", -3, .5, -2), lay(boom(90, 30, 1.6, 4), 0, .75), lay("O:CLOTHMvmt_MovementWithGear_OS_04", -10, .5)], -17, .25, 2.2, True)
save("heartbeat", [lay(boom(85, 44, .22, 5), 0), lay(boom(70, 40, .26, 5), -3, .24), lay(hiss(.08, 300, 200, 4, .004), -12)], -30)
save("tonic", [lay("O:OBJKey_KeyDrop_OS_01", -22, 0, 5), lay("C:burble_02", -6, .05, 4), lay("S:shimmer-medium-sparkle", -7, .25), lay(bell(784, 1.4), -10, .28), lay(bell(1174.7, 1.4), -11, .38), lay(bell(1568, 1.4), -12, .48)], -21, .25, 1.4)
save("chilled", [lay("B:glass_falling_01", 0, 0, -3), lay(hiss(.6, 7000, 3000, 4, .02), -8), lay(bell(1975, .9), -12)], -25, .2, 1.2)
for surf, src, g in (("stone", "Concrete", -29), ("grass", "Dirt", -29), ("snow", "Snow", -28)):
    for i in range(1, 6): save(f"step_{surf}_{i}", [lay(f"O:FEETHmn_Shoe{src}Run_OS_0{i}", 0), lay(f"O:CLOTHMvmt_MovementWithGear_OS_0{i % 4 + 1}", -16, 0, dur=.25)], g)
save("land", [lay("O:FEETHmn_ShoeDirtLand_OS_01", 0), lay("O:CLOTHMvmt_MovementWithGear_OS_02", -8)], -25)

# --- Enemies -----------------------------------------------------------------
for i in (1, 2, 3):
    save(f"imp_attack_{i}", [lay(f"O:CREAHmn_TrollLaugh_OS_0{i}", 0, 0, 4, dur=.55, fout=.15), lay(f"O:WHSH_WhooshMedium_OS_0{i}", -5, .2)], -23, .12, .9)
    save(f"imp_die_{i}", [lay(["O:CREAHmn_TrollDeath_OS_01", "O:CREAHmn_TrollDeath_OS_02", "O:CREAHmn_TrollHurt_OS_02"][i - 1], 0, 0, 4), lay(f"R:spell_fire_0{[1, 2, 4][i-1]}", -8, .3, -5), lay(boom(120, 45, .4), -5, .1), lay("S:appear-dissolve", -12, .45, -3)], -20, .18, 1.1)
save("brute_wake", [lay("O:CREAHmn_GiantEffort_OS_01", 0, 0, -3, dur=1.5, fout=.4), lay("B:rock_falling_03", -9, .1, -6), lay(boom(60, 32, 1., 3), -4)], -21, .2, 1.4)
save("brute_die", [lay("O:CREAHmn_GiantDeath_OS_02", 0, 0, -3), lay("B:rock_breaking_02", -4, .5, -7), lay("B:rock_falling_01", -5, .9, -6), lay("B:rock_falling_03", -7, 1.2, -4), lay(boom(80, 30, 1.0), 0, 1.0)], -17, .22, 1.6)
save("slam", [lay(boom(120, 30, 1.0, 5), 3), lay("S:cinematic-slam-big", -3, 0, 0, dur=1.4, fout=.6), lay("B:rock_breaking_01", -1, 0, -6), lay("B:rock_falling_01", -7, .12, -4), lay(hiss(.8, 1800, 260, 4, .004), -7)], -14, .22, 1.6)
save("erupt", [lay(boom(150, 40, .8), 1), lay("R:spell_fire_03", -1, 0, -5, start=.3), lay(hiss(.8, 900, 6500, 3, .01), -5), lay(bell(622, 1.2), -13)], -17, .25, 1.5)
save("rune_warn", [lay(sweep(220, 660, .9, 1, .3, .02, 9), -4), lay(hiss(.9, 600, 3000, .5, .5), -8), lay("S:shimmer-medium-soft", -12)], -28, .2, 1.2)
save("orb", [lay("R:spell_01", -2, 0, -5), lay(sweep(520, 170, .4, 3, .01, .08, 22), -5), lay(hiss(.4, 2500, 700, 3, .01), -5), lay("O:WHSH_WhooshMedium_OS_01", -4)], -21, .16, 1.)
save("volley", [lay("R:spell_fire_05", 0, 0, -4, start=.1), lay(sweep(700, 120, .6, 3, .01, .1, 26), -4), lay(boom(110, 45, .6), -1), lay("S:whoosh-medium-hard", -5)], -18, .24, 1.6)
save("wisp_die", [lay("B:glass_breaking_06", 0, 0, -4), lay(sweep(1500, 200, .5, 3, .01, .1, 18), -8), lay("R:spell_fire_04", -4, 0, 2, start=.2)], -21, .25, 1.4)
save("blink", [lay("S:reverse-whoosh-short-soft", -4), lay("S:appear-poof", -2, .3, -5), lay(boom(120, 40, .5), -3, .3)], -21, .25, 1.4)
save("spawn", [lay("S:reverse-whoosh-short-soft", 0, 0, -3), lay(sweep(160, 520, .35, 1.5, .1, .06, 15), -9), lay("R:spell_fire_07", -4, .25, -4)], -25, .2, 1.2)
# Bosses each have their own voice.
save("boss_moonfall", [lay("O:VOXLaff_EvilLaugh_OS_01", 0, .35, -3), lay("O:DSGNImpt_ImpactCreepyReverb_OS_02", 0), lay(boom(70, 28, 2., 4), 2), lay("O:MUSCStr_StringsCreepy_OS_01", -11, .2)], -15, .4, 2.6, True)
save("boss_ember", [lay("O:VOXLaff_Female02Laugh_OS_02", 0, .35, -5), lay("O:VOXLaff_Female02Laugh_OS_02", -7, .43, -9), lay("O:DSGNImpt_ImpactCreepyReverb_OS_01", 0), lay(boom(70, 28, 2., 4), 2), lay("R:spell_fire_03", -5, .1, -8)], -15, .4, 2.6, True)
save("boss_frost", [lay("O:CREAHmn_GiantLaugh_OS_03", 0, .35, -2), lay("O:DSGNImpt_ImpactCreepyReverb_OS_03", -1), lay(boom(70, 28, 2., 4), 2), lay("B:glass_breaking_03", -7, .05, -10)], -15, .4, 2.6, True)
save("boss_rage", [lay("O:CREAMnstr_CreatureCreepyReverb_OS_02", 0, 0, -2), lay("O:CREAHmn_GiantHurt_OS_02", -2, 0, -4), lay("S:cinematic-drum-big", -2, .02), lay(boom(90, 28, 1.6, 4), 1)], -14, .35, 2.4, True)
save("boss_die", [lay("O:CREAHmn_GiantDeathScream_OS_01", 0, 0, 1), lay("S:cinematic-thunder-big", -5, 1.9), lay(boom(80, 26, 2.4, 4), 2, 1.95), lay("O:UIMisc_BelltreeDown_OS_01", -12, 1.9, -5), lay(hiss(2., 400, 5000, 1, 1.2), -10, 0)], -14, .4, 2.8, True)

# --- World and rewards -------------------------------------------------------
save("wave", [lay("S:cinematic-drum-big", 0, 0, -2, dur=2.2, fout=1.2), lay(tone(73.4, 2.0, 3, .06, (1, .8, .6, .4, .25)), -3), lay(tone(110, 2.0, 3, .06, (1, .7, .5, .3)), -7), lay(tone(116.5, 1.8, 4, .2, (1, .6, .3)), -13, .1), lay(hiss(1.2, 300, 2500, 2, .4), -12)], -17, .35, 2.4, True)
save("cleared", [lay(bell(587.3, 2.), 0), lay(bell(880, 2.), -2, .1), lay(bell(1174.7, 2.2), -3, .2), lay("S:shimmer-medium-bright", -9, .1), lay(boom(90, 40, .8), -3)], -20, .4, 2., True)
save("barrier", [lay("S:appear-burst", -3, 0, -5), lay(sweep(180, 1100, 1.1, 2, .2, .03, 11), -7), lay("S:shimmer-long-bright", -6, .3), lay(boom(110, 36, 1.2), 0, .15), lay(hiss(1.4, 500, 6000, 2, .3), -8)], -18, .35, 2.2, True)
save("victory", [lay("O:MUSCStngr_VictoryOrchestral_OS_03", 0), lay("S:cinematic-drum-big", -8, 0), lay("O:UIMisc_BelltreeUp_OS_01", -14, .4)], -15, .12, 1.6, True)
save("levelup", [lay("O:MUSCStngr_LevelUpOrchestral_OS_02", 0), lay("O:UIMisc_BelltreeUp_OS_01", -11, .1, dur=2.4, fout=1.), lay(boom(110, 45, .8), -3), lay(hiss(1.2, 700, 7000, 2, .3), -13)], -15, .16, 1.8, True)
save("quest_new", [lay("K:bookOpen", -4), lay("O:PAPRHndl_BookPageTurns_OS_01", -8, .05, 0, start=1.5, dur=.6), lay(bell(523.3, 1.6), -5, .22), lay(bell(784, 1.6), -6, .36)], -21, .28, 1.6, True)
save("quest_done", [lay("O:MUSCStngr_LevelUpOrchestral_OS_01", 0), lay("S:shimmer-medium-sparkle", -8, .3), lay("R:item_coins_04", -11, .5)], -17, .18, 1.6, True)
for i in (1, 2, 3):
    save(f"coin_{i}", [lay(f"R:item_coins_0{i}", 0, 0, i - 2), lay(bell(2093 + 180 * i, .4), -16)], -24, .08, .6)
save("orb_heal", [lay("S:shimmer-short-soft", 0), lay(bell(659.3, 1.), -3), lay(bell(987.8, 1.), -4, .07), lay("C:burble_01", -20, 0, 6)], -24, .2, 1.1)
save("petal", [lay("O:VEGELeaf_MovementThroughBushes_OS_01", -8, 0, 4, dur=.4), lay(bell(1318.5, 1.4), 0, .04), lay(bell(1975.5, 1.4), -3, .13), lay("S:shimmer-short-sparkle", -8, .05)], -23, .32, 1.6)
save("loot", [lay("O:OBJBag_KnapsackLeatherOpen_OS_01", -2, 0, 0, dur=.6), lay("O:METLImpt_MetalObjDrop_OS_01", -13, .05), lay(bell(880, 1.), -9, .08)], -23, .12, .9)
save("loot_rare", [lay("O:OBJBag_KnapsackLeatherOpen_OS_01", -6, 0, 0, dur=.6), lay("S:shimmer-medium-sparkle", -3), lay(bell(740, 1.8), -3, .06), lay(bell(1108.7, 1.8), -4, .16), lay(bell(1480, 2.), -5, .26), lay(boom(110, 45, .6), -4)], -19, .32, 1.8, True)
save("loot_legend", [lay("O:UIMisc_BelltreeUp_OS_01", -5, 0, 0, dur=2.6, fout=1.2), lay("O:UIMisc_Powerup_OS_01", 0), lay(bell(587.3, 2.6), -2, .1), lay(bell(880, 2.6), -3, .25), lay(bell(1174.7, 2.8), -4, .4), lay(bell(1760, 2.8), -6, .55), lay("S:cinematic-drum-big", -4)], -16, .4, 2.4, True)
save("drop", [lay("O:UIMisc_Powerup_OS_02", -4, 0, 2), lay(bell(1480, 1.4), -6, .05), lay("S:shimmer-short-bright", -5)], -23, .3, 1.6)
save("portal", [lay("S:riser-1s-strong", -7), lay("S:reverse-whoosh-medium-strong", -4, .2), lay("O:MAGSpel_MagicSpell_OS_02", -1, 0, -2), lay(boom(120, 30, 1.6, 4), 1, 1.0), lay("S:whoosh-slow-hard", -2, .85), lay("S:shimmer-long-soft", -9, .9)], -16, .35, 2.4, True)

# --- Menus: leather, paper, metal and a little magic ---------------------------
save("click", [lay("K:metalClick", -4), lay("S:click-latch-soft", 0, 0, -2), lay(bell(1174.7, .5), -17)], -27, .06, .5)
save("tab", [lay("K:bookFlip2", 0, 0, 2, dur=.4), lay("S:click-tap-soft", -5)], -27)
save("open", [lay("K:bookOpen", 0, 0, -1), lay("S:whoosh-slow-soft", -10), lay("S:shimmer-short-soft", -11, .1), lay(tone(146.8, .8, 4, .05), -14)], -24, .15, 1.)
save("close", [lay("O:OBJBook_BookClose_OS_01", 0, 0, 1, start=.08), lay("K:cloth1", -10), lay(boom(120, 60, .2), -10)], -24, .08, .7)
save("equip", [lay("K:beltHandle1", -2), lay("K:metalLatch", -4, .12), lay("O:CLOTHMvmt_MovementWithGear_OS_02", -4), lay(bell(784, .9), -13, .16)], -22, .1, .8)
save("salvage", [lay("B:metal_hit_01", -4, 0, 2), lay("B:breaking_02", -4, .02, 2), lay("R:item_coins_01", -5, .2), lay(hiss(.5, 3000, 8000, 3, .02), -14)], -22, .12, .9)
save("buy", [lay("R:item_coins_04", 0, 0, 1, dur=.9, fout=.3), lay("K:handleSmallLeather", -6, .1), lay(bell(1046.5, .8), -14, .25)], -22, .1, .8)
save("learn", [lay("O:MAGSpel_MagicSpell_OS_01", 0, 0, 1), lay("K:bookFlip1", -10), lay(bell(698.5, 1.6), -7, .15), lay(bell(1046.5, 1.6), -8, .28), lay(bell(1396.9, 1.8), -9, .41)], -19, .3, 1.8, True)
save("talk", [lay("K:cloth3", -6), lay(bell(440, .8), -8), lay("S:shimmer-short-soft", -14)], -28, .2, 1.)

# --- Places ------------------------------------------------------------------
loop("amb_moonfall", [("O:AMBForst_Night_LOOP_01", 0, None, 200), ("E:eerie_wind", -7, 1800, 60), ("O:WINDVege_LightWindTreesBirds_LOOP_01", -13, 1500, 90)], 36)
loop("amb_ember", [("E:fire_loop", 0, None, 90), ("O:WATRBubl_WaterBubbles_LOOP_01", -4, 1400, 80), ("E:eerie_ambience", -5, None, 45), ("O:DSGNDron_DroneCreepy_OS_01", -11, 1200, 80)], 34)
loop("amb_frost", [("E:eerie_wind", 0, None, 70), ("O:MUSCChim_WindChimes_LOOP_02", -19, None, 1500), ("O:DSGNDron_DroneCreepy_OS_02", -16, 900, 80)], 34)
loop("amb_village", [("O:AMBForst_Night_LOOP_01", -2, None, 200), ("O:WATRFlow_CreekInWoods_LOOP_01", -5, 5000, 250), ("O:MUSCChim_WindChimes_LOOP_01", -15, None, 1200), ("E:fire_loop", -12, None, 200)], 36)
