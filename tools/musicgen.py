# Procedural soundtrack for Hexbound. Renders seamless loops to OGG.
import numpy as np, subprocess, sys, os
SR = 32000
rng = np.random.default_rng(7)

def note_hz(n):  # midi
    return 440.0 * 2 ** ((n - 69) / 12)

def env(n, a, d, s, r, total):
    e = np.ones(total) * s
    a_n, d_n, r_n = int(a*SR), int(d*SR), int(r*SR)
    a_n = max(a_n, 1)
    e[:a_n] = np.linspace(0, 1, a_n)
    if d_n: e[a_n:a_n+d_n] = np.linspace(1, s, len(e[a_n:a_n+d_n]))
    hold = max(n - r_n, a_n + d_n)
    if hold < total:
        tail = e[hold:hold+r_n]
        e[hold:hold+r_n] = np.linspace(e[hold-1] if hold>0 else s, 0, len(tail))
        e[hold+r_n:] = 0
    return e

def osc(kind, f, t, detune=0.0):
    ph = 2*np.pi*f*t
    if kind == 'sine': return np.sin(ph)
    if kind == 'tri': return 2/np.pi*np.arcsin(np.sin(ph))
    if kind == 'saw':
        out = np.zeros_like(t)
        for k in range(1, 12): out += np.sin(ph*k)/k * (-1)**(k+1)
        return out * 0.55
    if kind == 'square':
        out = np.zeros_like(t)
        for k in range(1, 12, 2): out += np.sin(ph*k)/k
        return out * 0.8
    if kind == 'bell':
        return np.sin(ph) + 0.5*np.sin(ph*2.76)*np.exp(-t*6) + 0.25*np.sin(ph*5.4)*np.exp(-t*9)
    if kind == 'pluck':
        return (np.sin(ph) + 0.4*np.sin(2*ph) + 0.2*np.sin(3*ph)) * np.exp(-t*5)

def lowpass(x, cutoff):
    a = np.exp(-2*np.pi*cutoff/SR)
    y = np.zeros_like(x); prev = 0.0
    # vectorised one-pole via lfilter-like loop in chunks
    for i in range(len(x)):
        prev = (1-a)*x[i] + a*prev
        y[i] = prev
    return y

class Track:
    def __init__(self, bpm, bars, beats=4):
        self.beat = 60.0/bpm; self.beats = beats
        self.length = int(bars*beats*self.beat*SR)
        self.buf = np.zeros(self.length + SR*4)
    def add(self, start_beat, dur_beats, midi, kind, vol, a=0.01, d=0.1, s=0.7, r=0.2, vib=0.0):
        start = int(start_beat*self.beat*SR)
        n = int(dur_beats*self.beat*SR)
        total = n + int(r*SR)
        t = np.arange(total)/SR
        f = note_hz(midi)
        if vib: f = f*(1+vib*np.sin(2*np.pi*5*t))
        if np.ndim(f): ph_t = np.cumsum(f)/SR; w = osc(kind, 1.0, ph_t)
        else: w = osc(kind, f, t)
        if kind in ('saw','square'):
            w = w*0.6 + osc(kind, (f if not np.ndim(f) else 1)*1.004, t if not np.ndim(f) else np.cumsum(f)/SR)*0.4
        w = w*env(n, a, d, s, r, total)*vol
        if start >= len(self.buf): return
        m = min(total, len(self.buf)-start)
        self.buf[start:start+m] += w[:m]
    def noise(self, start_beat, length, vol, decay, hp=False):
        start = int(start_beat*self.beat*SR); n = int(length*SR)
        x = rng.uniform(-1, 1, n)
        if hp: x = np.diff(np.concatenate([[0], x]))
        x *= np.exp(-np.arange(n)/SR*decay)*vol
        self.buf[start:start+n] += x
    def kick(self, b, vol=0.9):
        start = int(b*self.beat*SR); n = int(0.35*SR); t = np.arange(n)/SR
        f = 45 + 110*np.exp(-t*30)
        self.buf[start:start+n] += np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*9)*vol
    def snare(self, b, vol=0.4):
        self.noise(b, 0.2, vol, 22)
        start = int(b*self.beat*SR); n = int(0.12*SR); t = np.arange(n)/SR
        self.buf[start:start+n] += np.sin(2*np.pi*190*t)*np.exp(-t*30)*vol*0.6
    def hat(self, b, vol=0.12): self.noise(b, 0.05, vol, 80, hp=True)
    def render(self, path, reverb=0.25):
        x = self.buf.copy()
        # simple feedback-delay reverb
        for dl, g in [(0.037, 0.5), (0.053, 0.45), (0.071, 0.4), (0.113, 0.35), (0.167, 0.3)]:
            d = int(dl*SR); y = np.zeros_like(x)
            for i in range(0, len(x), d):
                pass
            y[d:] = x[:-d]*g
            y2 = np.zeros_like(x); y2[2*d:] = x[:-2*d]*g*g
            x = x + (y + y2)*reverb
        # wrap tail for seamless loop
        loop = x[:self.length].copy()
        tail = x[self.length:]
        loop[:len(tail)] += tail[:len(loop)]
        loop /= max(1e-6, np.max(np.abs(loop))) / 0.85
        pcm = (loop*32767).astype(np.int16)
        raw = path + '.raw'
        pcm.tofile(raw)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '1', '-i', raw,
                        '-af', 'lowpass=f=7500,acompressor=threshold=0.25:ratio=2', '-c:a', 'libvorbis', '-q:a', '3', path], check=True)
        os.remove(raw)

# Chords as midi roots + quality
MINOR = [0, 3, 7]; MAJOR = [0, 4, 7]; SUS = [0, 5, 7]
def chord(root, q, octave=60): return [octave + root + i for i in q]

def pads(T, prog, bar_beats, base=60, kind='saw', vol=0.07):
    for i, (r, q) in enumerate(prog):
        for n in chord(r, q, base):
            T.add(i*bar_beats, bar_beats, n, kind, vol, a=0.6, d=0.5, s=0.8, r=0.8)

def bass(T, prog, bar_beats, pattern, base=36, kind='tri', vol=0.35):
    for i, (r, q) in enumerate(prog):
        for (b, l, off) in pattern:
            T.add(i*bar_beats + b, l, base + r + off, kind, vol, a=0.005, d=0.1, s=0.6, r=0.08)

def arp(T, prog, bar_beats, step, base=72, kind='pluck', vol=0.16, order=(0,1,2,1)):
    for i, (r, q) in enumerate(prog):
        notes = chord(r, q, base) + [base + r + 12]
        k = 0; b = 0.0
        while b < bar_beats - 1e-6:
            T.add(i*bar_beats + b, step, notes[order[k % len(order)]], kind, vol, a=0.003, d=0.15, s=0.3, r=0.15)
            k += 1; b += step

def melody(T, notes, kind='tri', vol=0.18, vib=0.004):
    b = 0.0
    for n, l in notes:
        if n is not None:
            T.add(b, l*0.95, n, kind, vol, a=0.02, d=0.2, s=0.6, r=0.25, vib=vib)
        b += l

def drums(T, bars, beats, kick_beats, snare_beats, hat_step, kv=0.9, sv=0.4, hv=0.1):
    for bar in range(bars):
        o = bar*beats
        for b in kick_beats: T.kick(o+b, kv)
        for b in snare_beats: T.snare(o+b, sv)
        if hat_step:
            b = 0.0
            while b < beats - 1e-6: T.hat(o+b, hv); b += hat_step

out = sys.argv[1]
which = sys.argv[2:] or ['title', 'village', 'moonfall', 'ember', 'frost', 'boss']

if 'title' in which:  # D minor, slow, mysterious
    prog = [(2, MINOR), (10, MAJOR), (5, MAJOR), (0, MAJOR)] * 2
    T = Track(70, 8)
    pads(T, prog, 4, 50, 'saw', 0.08)
    arp(T, prog, 4, 0.5, 74, 'bell', 0.07, order=(0,2,1,3))
    bass(T, prog, 4, [(0, 4, 0)], 38, 'sine', 0.3)
    mel = [(74,2),(77,1),(76,1),(74,4),(70,2),(72,1),(74,1),(72,4),(69,2),(72,2),(74,2),(76,2),(77,3),(76,1),(74,4)]
    melody(T, mel + [(None, 0)], 'sine', 0.14)
    T.render(f'{out}/title.ogg', 0.45)

if 'village' in which:  # F major, 3/4 waltz, cosy
    prog = [(5, MAJOR), (0, MAJOR), (2, MINOR), (10, MAJOR)] * 2
    T = Track(96, 16, 3)
    for rep in range(2):
        pr = prog
        for i, (r, q) in enumerate(pr):
            o = (rep*8 + i)*3
            T.add(o, 1, 41 + r, 'tri', 0.3, r=0.1)
            for b in (1, 2):
                for n in chord(r, q, 60): T.add(o+b, 0.8, n, 'pluck', 0.06)
    mel = [(77,3),(76,2),(74,1),(72,3),(69,3),(74,2),(72,1),(70,2),(69,1),(70,6),
           (72,2),(74,1),(77,3),(79,2),(77,1),(74,3),(72,3),(74,2),(76,1),(77,3),(None,3)]
    melody(T, mel, 'tri', 0.15, 0.003)
    T.render(f'{out}/village.ogg', 0.3)

if 'moonfall' in which:  # A minor, driving adventure
    prog = [(9, MINOR), (5, MAJOR), (0, MAJOR), (7, MAJOR)] * 2
    T = Track(118, 8)
    pads(T, prog, 4, 57, 'saw', 0.05)
    bass(T, prog, 4, [(0,0.5,0),(0.5,0.5,12),(1,0.5,0),(1.5,0.5,12),(2,0.5,0),(2.5,0.5,12),(3,0.5,7),(3.5,0.5,12)], 33, 'square', 0.18)
    arp(T, prog, 4, 0.25, 69, 'pluck', 0.09, order=(0,1,2,3,2,1))
    drums(T, 8, 4, [0, 1.5, 2], [1, 3], 0.5, 0.8, 0.35, 0.08)
    mel = [(81,1.5),(79,0.5),(76,2),(77,1.5),(76,0.5),(72,2),(72,1),(74,1),(76,1),(79,1),(79,2),(74,2),
           (81,1.5),(83,0.5),(84,2),(83,1),(81,1),(79,2),(76,1),(77,1),(79,1),(81,1),(79,4)]
    melody(T, mel, 'square', 0.07)
    T.render(f'{out}/moonfall.ogg', 0.25)

if 'ember' in which:  # E phrygian, heavy, tribal drums
    prog = [(4, MINOR), (5, MAJOR), (4, MINOR), (2, MINOR)] * 2
    T = Track(100, 8)
    pads(T, prog, 4, 52, 'saw', 0.06)
    bass(T, prog, 4, [(0,0.75,0),(0.75,0.25,0),(1,0.5,1),(2,0.75,0),(2.75,0.25,0),(3,1,-2)], 28, 'saw', 0.22)
    drums(T, 8, 4, [0, 0.75, 2, 2.5], [1, 3], 0, 0.95, 0.3)
    for bar in range(8):
        for b in (0.5, 1.5, 2.5, 3.5): T.noise(bar*4+b, 0.08, 0.12, 40)
    mel = [(76,1),(77,1),(76,2),(None,1),(74,1),(72,1),(71,1),(72,3),(71,1),(69,4),
           (76,1),(79,1),(77,1),(76,1),(74,2),(76,2),(77,1),(76,1),(74,1),(72,1),(71,4)]
    melody(T, mel, 'saw', 0.06, 0.006)
    T.render(f'{out}/ember.ogg', 0.3)

if 'frost' in which:  # B minor, crystalline, sparse
    prog = [(11, MINOR), (7, MAJOR), (2, MAJOR), (9, SUS)] * 2
    T = Track(84, 8)
    pads(T, prog, 4, 59, 'tri', 0.09)
    arp(T, prog, 4, 0.25, 83, 'bell', 0.05, order=(0,2,3,1))
    bass(T, prog, 4, [(0,2,0),(2,2,7)], 35, 'sine', 0.3)
    drums(T, 8, 4, [0, 2.5], [3], 1.0, 0.6, 0.18, 0.05)
    mel = [(83,3),(81,1),(78,4),(79,2),(81,2),(83,4),(86,3),(85,1),(83,2),(81,2),(78,8)]
    melody(T, mel, 'bell', 0.1, 0.0)
    T.render(f'{out}/frost.ogg', 0.5)

if 'boss' in which:  # C minor, fast, intense
    prog = [(0, MINOR), (8, MAJOR), (10, MAJOR), (7, MAJOR)] * 2
    T = Track(150, 8)
    pads(T, prog, 4, 60, 'saw', 0.05)
    bass(T, prog, 4, [(b*0.5, 0.45, 0 if b % 4 != 3 else 12) for b in range(8)], 36, 'saw', 0.2)
    drums(T, 8, 4, [0, 0.5, 1.5, 2, 2.5, 3.5], [1, 3], 0.25, 0.9, 0.4, 0.07)
    arp(T, prog, 4, 0.25, 72, 'square', 0.04, order=(0,1,2,3))
    mel = [(84,1),(82,0.5),(80,0.5),(79,2),(80,1),(79,0.5),(77,0.5),(75,2),(74,1),(75,1),(77,1),(79,1),(79,4),
           (84,1),(86,0.5),(87,0.5),(86,2),(84,1),(82,1),(80,2),(79,1),(80,1),(82,1),(83,1),(84,4)]
    melody(T, mel, 'saw', 0.06)
    T.render(f'{out}/boss.ogg', 0.2)
print('ok')
