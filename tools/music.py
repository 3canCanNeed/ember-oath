"""程序化生成《余烬之誓》全部 BGM 与音效（纯 numpy 合成，无外部素材）。

用法：
    python tools/music.py [输出目录]
默认输出到 assets/audio/，生成 7 首循环 BGM 与 8 个音效，均为 32kHz 单声道 16bit WAV。
改曲子只需改下面各 song_* 函数里的和弦、旋律（"音名:拍数"）与配器。
"""
import os
import sys
import wave
import numpy as np
from scipy.signal import butter, lfilter

SR = 32000
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
QUAL = {"maj": [0, 4, 7], "min": [0, 3, 7], "maj7": [0, 4, 7, 11], "min7": [0, 3, 7, 10]}


# ------------------------------------------------------------------ 基础

def _t(n):
    return np.arange(n, dtype=np.float64) / SR


def _norm(sig):
    peak = float(np.max(np.abs(sig))) or 1.0
    return sig / peak


def _filt(sig, cutoff, kind="low", order=2):
    b, a = butter(order, cutoff / (SR * 0.5), kind)
    return lfilter(b, a, sig)


def midi_of(name):
    pc = NOTE[name[0]]
    i = 1
    if len(name) > 2 and name[1] in "#b":
        pc += 1 if name[1] == "#" else -1
        i = 2
    return 12 * (int(name[i:]) + 1) + pc


def freq(name):
    return freq_midi(midi_of(name))


def freq_midi(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def chord_midi(root, quality, octv):
    base = 12 * (octv + 1) + NOTE[root[0]]
    if len(root) > 1:
        base += 1 if root[1] == "#" else -1
    return [base + iv for iv in QUAL[quality]]


# ------------------------------------------------------------------ 音色

def piano(f, dur, vel=1.0):
    n = int((dur + 1.8) * SR)
    t = _t(n)
    sig = np.zeros(n)
    for k, a in enumerate([1.0, 0.48, 0.26, 0.15, 0.09, 0.055], start=1):
        fk = f * k * (1.0 + 0.00035 * k * k)
        if fk > SR * 0.45:
            break
        sig += a * np.exp(-t * (1.7 + 1.15 * k)) * np.sin(2 * np.pi * fk * t + 0.3 * k)
    sig *= 1.0 - np.exp(-t * 600.0)
    sig *= np.where(t > dur, np.exp(-(t - dur) * 6.0), 1.0)
    rng = np.random.default_rng(int(f * 7) % 99991)
    sig += 0.04 * np.exp(-t * 140.0) * _filt(rng.standard_normal(n), 2500.0) * 0.5
    return _norm(sig) * vel


def harp(f, dur, vel=1.0):
    n = int((dur + 1.5) * SR)
    t = _t(n)
    sig = np.zeros(n)
    for k, a in enumerate([1.0, 0.55, 0.32, 0.2, 0.12, 0.07], start=1):
        fk = f * k
        if fk > SR * 0.45:
            break
        sig += a * np.exp(-t * (3.0 + 2.4 * k)) * np.sin(2 * np.pi * fk * t + 0.4 * k)
    sig *= 1.0 - np.exp(-t * 1200.0)
    sig *= np.where(t > dur, np.exp(-(t - dur) * 10.0), 1.0)
    return _norm(sig) * vel


def pad(f, dur, vel=1.0):
    n = int((dur + 1.1) * SR)
    t = _t(n)
    sig = np.zeros(n)
    for det, ph in [(-0.007, 0.0), (0.006, 1.1), (0.0, 2.3)]:
        w = 2 * np.pi * f * (1.0 + det)
        for k in range(1, 10):
            if f * k > SR * 0.42:
                break
            sig += np.sin(k * w * t + ph * k) / (k ** 1.45)
    a = np.clip(t / 0.7, 0.0, 1.0)
    r = np.clip((dur + 1.1 - t) / 1.1, 0.0, 1.0)
    env = (a * a * (3 - 2 * a)) * (r * r * (3 - 2 * r))
    sig = _filt(sig * env, 2600.0)
    return _norm(sig) * vel


def strings(f, dur, vel=1.0):
    n = int((dur + 0.6) * SR)
    t = _t(n)
    sig = np.zeros(n)
    for det, ph in [(-0.006, 0.3), (0.005, 1.7)]:
        w = 2 * np.pi * f * (1.0 + det)
        for k in range(1, 12):
            if f * k > SR * 0.42:
                break
            sig += np.sin(k * w * t + ph * k) / k
    a = np.clip(t / 0.12, 0.0, 1.0)
    r = np.clip((dur + 0.6 - t) / 0.6, 0.0, 1.0)
    env = a * r
    sig = _filt(sig * env, 3200.0)
    return _norm(sig) * vel


def bell(f, dur, vel=1.0):
    n = int((dur + 2.4) * SR)
    t = _t(n)
    sig = np.zeros(n)
    ratios = [1.0, 2.0, 2.76, 5.4, 8.93]
    amps = [1.0, 0.42, 0.22, 0.1, 0.05]
    decs = [1.2, 1.8, 2.6, 3.6, 4.6]
    for r, a, d in zip(ratios, amps, decs):
        if f * r > SR * 0.45:
            continue
        sig += a * np.exp(-t * d) * np.sin(2 * np.pi * f * r * t)
    sig *= 1.0 - np.exp(-t * 800.0)
    return _norm(sig) * vel


def flute(f, dur, vel=1.0):
    n = int((dur + 0.25) * SR)
    t = _t(n)
    vib = 1.0 + 0.006 * np.sin(2 * np.pi * 5.1 * t) * np.clip((t - 0.12) / 0.3, 0.0, 1.0)
    ph = 2 * np.pi * f * np.cumsum(vib) / SR
    sig = np.sin(ph) + 0.28 * np.sin(2 * ph) + 0.09 * np.sin(3 * ph)
    a = np.clip(t / 0.07, 0.0, 1.0)
    r = np.clip((dur + 0.25 - t) / 0.2, 0.0, 1.0)
    env = (a * a * (3 - 2 * a)) * r
    rng = np.random.default_rng(11)
    breath = _filt(rng.standard_normal(n), 1800.0, "highpass") * 0.05
    sig = (sig + breath) * env
    return _norm(sig) * vel


def lead(f, dur, vel=1.0):
    n = int((dur + 0.12) * SR)
    t = _t(n)
    vib = 1.0 + 0.004 * np.sin(2 * np.pi * 5.6 * t)
    ph = 2 * np.pi * f * np.cumsum(vib) / SR
    sig = np.zeros(n)
    for k in range(1, 13):
        if f * k > SR * 0.42:
            break
        sig += np.sin(k * ph) / k * (0.55 if k % 2 == 0 else 1.0) * np.exp(-t * 0.35 * k)
    a = np.clip(t / 0.012, 0.0, 1.0)
    r = np.clip((dur + 0.12 - t) / 0.1, 0.0, 1.0)
    sig = _filt(sig * a * r, 4200.0)
    return _norm(sig) * vel


def brass(f, dur, vel=1.0):
    n = int((dur + 0.2) * SR)
    t = _t(n)
    sig = np.zeros(n)
    for k in range(1, 14):
        if f * k > SR * 0.42:
            break
        sig += np.sin(2 * np.pi * f * k * t + 0.2 * k) / k
    a = np.clip(t / 0.05, 0.0, 1.0)
    r = np.clip((dur + 0.2 - t) / 0.18, 0.0, 1.0)
    sig = _filt(sig * a * r, 1900.0)
    return _norm(sig) * vel


def bass(f, dur, vel=1.0):
    n = int((dur + 0.12) * SR)
    t = _t(n)
    ph = 2 * np.pi * f * t
    sig = np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.18 * np.sin(3 * ph)
    env = np.exp(-t * 2.6) * (1.0 - np.exp(-t * 350.0))
    env *= np.where(t > dur, np.exp(-(t - dur) * 20.0), 1.0)
    return _norm(sig * env) * vel


def kick(vel=1.0):
    n = int(0.34 * SR)
    t = _t(n)
    f = 46.0 + 95.0 * np.exp(-t * 38.0)
    ph = 2 * np.pi * np.cumsum(f) / SR
    sig = np.sin(ph) * np.exp(-t * 10.0)
    rng = np.random.default_rng(3)
    click = _filt(rng.standard_normal(n), 2600.0) * np.exp(-t * 220.0)
    sig = sig + click * 0.2
    return _norm(sig) * vel


def snare(vel=1.0):
    n = int(0.28 * SR)
    t = _t(n)
    rng = np.random.default_rng(5)
    noise = _filt(rng.standard_normal(n), 1400.0, "highpass") * np.exp(-t * 21.0)
    tone = np.sin(2 * np.pi * 185.0 * t) * np.exp(-t * 30.0)
    return _norm(noise * 0.75 + tone * 0.45) * vel


def hat(vel=1.0, open_=False):
    n = int((0.24 if open_ else 0.07) * SR)
    t = _t(n)
    rng = np.random.default_rng(9)
    noise = _filt(rng.standard_normal(n), 6500.0, "highpass")
    sig = noise * np.exp(-t * (13.0 if open_ else 70.0)) * (1.0 - np.exp(-t * 900.0))
    return _norm(sig) * vel


def shaker(vel=1.0):
    n = int(0.075 * SR)
    t = _t(n)
    rng = np.random.default_rng(13)
    noise = _filt(rng.standard_normal(n), 4500.0, "highpass")
    env = (1.0 - np.exp(-t * 260.0)) * np.exp(-t * 55.0)
    return _norm(noise * env) * vel


def tom(f, vel=1.0):
    n = int(0.4 * SR)
    t = _t(n)
    ph = 2 * np.pi * np.cumsum(f * (1.0 + 0.5 * np.exp(-t * 24.0))) / SR
    sig = np.sin(ph) * np.exp(-t * 9.0)
    return _norm(sig) * vel


# ------------------------------------------------------------------ 曲目容器

class Track:
    def __init__(self, bpm, bars, beats=4):
        self.bpm = bpm
        self.spb = 60.0 / bpm
        self.bars = bars
        self.beats = beats
        self.total_beats = bars * beats
        self.n = int(round(self.total_beats * self.spb * SR))
        self.buf = np.zeros(self.n)

    def put(self, sig, beat, gain=1.0):
        i = int(round(beat * self.spb * SR)) % self.n
        pos = 0
        L = len(sig)
        while pos < L:
            k = min(L - pos, self.n - i)
            self.buf[i:i + k] += sig[pos:pos + k] * gain
            pos += k
            i = 0

    def reverb(self, decay=2.2, mix=0.25, predelay=0.025, seed=1):
        rng = np.random.default_rng(seed)
        n_ir = int(decay * SR)
        t = _t(n_ir)
        ir = rng.standard_normal(n_ir) * np.exp(-t * (6.9 / decay))
        ir = _filt(ir, 4800.0)
        ir = _filt(ir, 180.0, "highpass")
        ir[: int(predelay * SR)] = 0.0
        ir /= np.sqrt(np.sum(ir * ir)) or 1.0
        wet = np.fft.irfft(np.fft.rfft(self.buf) * np.fft.rfft(ir, self.n), self.n)
        self.buf = self.buf + wet * mix

    def master(self, rms=0.09):
        r = float(np.sqrt(np.mean(self.buf * self.buf))) or 1.0
        self.buf *= rms / r
        self.buf = np.tanh(self.buf * 1.12) / 1.12


# ------------------------------------------------------------------ 编排辅助

def mel(tr, inst, spec, start_beat, gain, dur_mul=1.0, vel=1.0):
    b = start_beat
    for tok in spec.replace("|", " ").split():
        name, d = tok.split(":")
        d = float(d)
        if name != "R":
            tr.put(inst(freq(name), d * tr.spb * dur_mul, vel), b, gain)
        b += d
    return b


def arp(tr, inst, chords, octave=3, pattern=(0, 1, 2, 3, 4, 3, 2, 1), step=0.5, gain=0.2, dur_mul=1.8):
    for bi, (root, q) in enumerate(chords):
        base = chord_midi(root, q, octave)
        tones = base + [base[0] + 12, base[1] + 12, base[2] + 12]
        start = bi * 4
        off, j = 0.0, 0
        while off < 4 - 1e-9:
            m = tones[pattern[j % len(pattern)] % len(tones)]
            tr.put(inst(freq_midi(m), step * tr.spb * dur_mul, 1.0), start + off, gain)
            off += step
            j += 1


def pad_chords(tr, chords, octave=3, gain=0.09, inst=pad):
    for bi, (root, q) in enumerate(chords):
        for m in chord_midi(root, q, octave):
            tr.put(inst(freq_midi(m), 4 * tr.spb, 1.0), bi * 4, gain)


def bass_bar(tr, chords, pattern, octave=2, gain=0.4, inst=bass):
    """pattern: [(拍偏移, 半音偏移, 时值拍)]"""
    for bi, (root, q) in enumerate(chords):
        rootm = chord_midi(root, q, octave)[0]
        for off, deg, d in pattern:
            tr.put(inst(freq_midi(rootm + deg), d * tr.spb, 1.0), bi * 4 + off, gain)


def drums(tr, pattern, gain=None, bars=None):
    g = {"k": 0.6, "s": 0.42, "h": 0.14, "o": 0.16, "sh": 0.09, "t": 0.4}
    if gain:
        g.update(gain)
    for bar in range(bars if bars is not None else tr.bars):
        base = bar * 4
        for off in pattern.get("k", []):
            tr.put(kick(), base + off, g["k"])
        for off in pattern.get("s", []):
            tr.put(snare(), base + off, g["s"])
        for off in pattern.get("h", []):
            tr.put(hat(), base + off, g["h"])
        for off in pattern.get("o", []):
            tr.put(hat(open_=True), base + off, g["o"])
        for off in pattern.get("sh", []):
            tr.put(shaker(), base + off, g["sh"])
        for off in pattern.get("t", []):
            tr.put(tom(96.0), base + off, g["t"])


# ------------------------------------------------------------------ 曲目

def song_title():
    """标题：A 小调，70 BPM，8 小节。钢琴琶音 + 长笛主题，庄重而克制的主题曲。"""
    tr = Track(70, 8)
    chords = [("A", "min"), ("F", "maj"), ("C", "maj"), ("G", "maj"),
              ("A", "min"), ("F", "maj"), ("D", "min"), ("E", "min")]
    pad_chords(tr, chords, 3, 0.085)
    arp(tr, piano, chords, 3, (0, 1, 2, 3, 4, 3, 2, 1), 0.5, 0.19, 2.4)
    for bi, (r, q) in enumerate(chords):
        root = chord_midi(r, q, 2)[0]
        tr.put(piano(freq_midi(root), 2 * tr.spb, 1.0), bi * 4, 0.3)
        tr.put(piano(freq_midi(root + 12), 1.5 * tr.spb, 1.0), bi * 4 + 2, 0.15)
    theme = ("A4:1 C5:1 E5:1.5 D5:0.5 | C5:1 A4:1 F4:2 | E5:1 G5:1 E5:1 C5:1 | "
             "D5:2 B4:1 G4:1 | A4:0.5 C5:0.5 E5:1 A5:1.5 G5:0.5 | F5:1 E5:0.5 D5:0.5 C5:2 | "
             "D5:0.5 E5:0.5 F5:1 E5:1 D5:1 | C5:1 B4:0.5 A4:2.5")
    mel(tr, piano, theme, 0, 0.34, 1.4)
    mel(tr, flute, theme, 0, 0.13, 1.0)
    for beat, note in [(16, "E6"), (20, "A5"), (24, "F5"), (28, "A5")]:
        tr.put(bell(freq(note), 2 * tr.spb, 1.0), beat, 0.1)
    tr.reverb(2.8, 0.3, seed=2)
    tr.master(0.085)
    return tr


def song_village():
    """灰石村：C 大调，96 BPM。竖琴分解 + 长笛，暖色日常。"""
    tr = Track(96, 8)
    chords = [("C", "maj"), ("A", "min"), ("F", "maj"), ("G", "maj"),
              ("C", "maj"), ("A", "min"), ("D", "min"), ("G", "maj")]
    pad_chords(tr, chords, 3, 0.08)
    arp(tr, harp, chords, 3, (0, 1, 2, 3, 4, 3, 2, 1), 0.5, 0.2, 2.4)
    bass_bar(tr, chords, [(0, 0, 1.8), (2, 7, 1.5)], 2, 0.4)
    tune = ("E5:1 G5:1 E5:0.5 D5:0.5 C5:1 | A4:1 C5:1 E5:1.5 D5:0.5 | "
            "C5:1 F5:1 A5:1 G5:0.5 F5:0.5 | D5:1.5 E5:0.5 D5:1 B4:1 | "
            "G5:1 E5:1 C5:1 E5:1 | A5:1 G5:0.5 E5:0.5 C5:2 | "
            "F5:1 D5:1 F5:0.5 A5:0.5 G5:1 | E5:0.5 D5:0.5 B4:1 G4:2")
    mel(tr, flute, tune, 0, 0.26)
    drums(tr, {"sh": [0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5], "k": [0, 2]}, {"k": 0.26, "sh": 0.08})
    tr.reverb(2.0, 0.24, seed=3)
    tr.master(0.088)
    return tr


def song_field():
    """灰石郊野：G 大调，124 BPM。轻快冒险曲。"""
    tr = Track(124, 8)
    chords = [("G", "maj"), ("D", "maj"), ("E", "min"), ("C", "maj"),
              ("G", "maj"), ("D", "maj"), ("C", "maj"), ("D", "maj")]
    pad_chords(tr, chords, 3, 0.065)
    arp(tr, harp, chords, 3, (0, 2, 1, 3, 2, 4, 3, 5), 0.5, 0.19, 1.8)
    bass_bar(tr, chords, [(0, 0, 0.9), (1.5, 0, 0.45), (2, 7, 0.9), (3.5, 0, 0.45)], 2, 0.4)
    tune = ("D5:0.5 E5:0.5 G5:1 E5:0.5 D5:0.5 B4:1 | D5:0.5 E5:0.5 A5:1 F#5:0.5 E5:0.5 D5:1 | "
            "E5:1 G5:0.5 E5:0.5 B4:1 D5:1 | C5:0.5 E5:0.5 G5:1 E5:0.5 D5:0.5 C5:1 | "
            "B4:0.5 D5:0.5 G5:1 A5:0.5 G5:0.5 E5:1 | F#5:0.5 A5:0.5 D5:1 E5:0.5 F#5:0.5 A5:1 | "
            "G5:1 E5:0.5 C5:0.5 E5:1 D5:1 | D5:0.5 E5:0.5 F#5:1 A5:1 D5:1")
    mel(tr, flute, tune, 0, 0.27)
    drums(tr, {"k": [0, 1.5, 2], "s": [1, 3], "h": [0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5]},
          {"k": 0.42, "s": 0.26, "h": 0.09})
    tr.reverb(1.8, 0.2, seed=4)
    tr.master(0.095)
    return tr


def song_cave():
    """回响洞窟：D 小调，60 BPM。低音铺底，稀疏钟声与回声。"""
    tr = Track(60, 8)
    chords = [("D", "min"), ("D", "min"), ("Bb", "maj"), ("Bb", "maj"),
              ("G", "min"), ("G", "min"), ("A", "min"), ("A", "min")]
    pad_chords(tr, chords, 3, 0.12)
    for bi, (r, q) in enumerate(chords):
        root = chord_midi(r, q, 2)[0]
        tr.put(pad(freq_midi(root), 4 * tr.spb, 1.0), bi * 4, 0.16)
        tr.put(bass(freq_midi(root), 2.2 * tr.spb, 1.0), bi * 4, 0.34)
        tr.put(bass(freq_midi(root), 1.4 * tr.spb, 1.0), bi * 4 + 2.5, 0.22)
    tune = "D5:2 A4:2 | R:4 | F5:1.5 E5:0.5 D5:2 | R:4 | G5:2 D5:2 | Bb4:2 A4:2 | E5:1.5 C5:0.5 A4:2 | R:2 A4:2"
    mel(tr, bell, tune, 0, 0.24, 1.2)
    for beat in [0, 8, 16, 24]:
        tr.put(tom(52.0), beat, 0.34)
    for beat, note in [(10.5, "A6"), (14.5, "D6"), (26.5, "A6"), (30.0, "E6")]:
        tr.put(bell(freq(note), 0.5, 1.0), beat, 0.07)
    tr.reverb(4.2, 0.5, seed=5)
    tr.master(0.082)
    return tr


def song_battle():
    """战斗：A 小调，152 BPM。八分贝斯 + 琶音 + 主旋律。"""
    tr = Track(152, 8)
    chords = [("A", "min"), ("A", "min"), ("F", "maj"), ("G", "maj"),
              ("A", "min"), ("A", "min"), ("F", "maj"), ("E", "maj")]
    pad_chords(tr, chords, 3, 0.07)
    arp(tr, lead, chords, 4, (0, 2, 1, 3, 0, 2, 1, 3), 0.25, 0.055, 0.9)
    bass_bar(tr, chords, [(i * 0.5, 0 if i % 4 != 2 else 12, 0.42) for i in range(8)], 2, 0.36)
    tune = ("A4:0.5 C5:0.5 E5:0.5 A5:0.5 G5:0.5 E5:0.5 D5:0.5 E5:0.5 | "
            "A4:0.5 C5:0.5 E5:0.5 A5:0.5 B5:0.5 A5:0.5 G5:1 | "
            "F4:0.5 A4:0.5 C5:0.5 F5:0.5 E5:0.5 F5:0.5 A5:0.5 F5:0.5 | "
            "G4:0.5 B4:0.5 D5:0.5 G5:0.5 F5:0.5 D5:0.5 B4:1 | "
            "A4:0.5 E5:0.5 A5:0.5 E5:0.5 C5:0.5 D5:0.5 E5:1 | "
            "A4:0.5 C5:0.5 E5:0.5 G5:0.5 A5:0.5 G5:0.5 E5:1 | "
            "F5:0.5 E5:0.5 C5:0.5 A4:0.5 C5:0.5 E5:0.5 F5:1 | "
            "E5:0.5 D5:0.5 B4:0.5 G#4:0.5 B4:0.5 D5:0.5 E5:1")
    mel(tr, lead, tune, 0, 0.26, 0.95)
    drums(tr, {"k": [0, 1.5, 2, 3.5], "s": [1, 3], "h": [0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5]},
          {"k": 0.56, "s": 0.4, "h": 0.12})
    tr.reverb(1.4, 0.16, seed=6)
    tr.master(0.105)
    return tr


def song_boss():
    """Boss 战：D 小调，168 BPM。更重的鼓、铜管和弦与高速主旋律。"""
    tr = Track(168, 8)
    chords = [("D", "min"), ("D", "min"), ("Bb", "maj"), ("C", "maj"),
              ("D", "min"), ("D", "min"), ("Bb", "maj"), ("A", "maj")]
    pad_chords(tr, chords, 3, 0.075)
    for bi, (r, q) in enumerate(chords):
        for off, d in [(0, 0.24), (1.5, 0.22), (2.5, 0.22), (3.5, 0.22)]:
            for m in chord_midi(r, q, 3):
                tr.put(brass(freq_midi(m), d * tr.spb, 1.0), bi * 4 + off, 0.11)
    bass_bar(tr, chords, [(i * 0.5, 0 if (i % 4) not in (2, 6) else (12 if i % 4 == 2 else 7), 0.42)
                          for i in range(8)], 2, 0.42)
    tune = ("D4:0.5 A4:0.5 D5:0.5 F5:0.5 E5:0.5 D5:0.5 C5:0.5 D5:0.5 | "
            "D5:0.5 A4:0.5 D5:0.5 F5:0.5 A5:0.5 G5:0.5 F5:1 | "
            "Bb4:0.5 D5:0.5 F5:0.5 Bb5:0.5 A5:0.5 F5:0.5 D5:0.5 F5:0.5 | "
            "C5:0.5 E5:0.5 G5:0.5 E5:0.5 D5:0.5 C5:0.5 G4:1 | "
            "D4:0.5 A4:0.5 D5:0.5 A5:0.5 G5:0.5 F5:0.5 E5:0.5 D5:0.5 | "
            "A4:0.5 D5:0.5 F5:0.5 A5:0.5 Bb5:0.5 A5:0.5 G5:1 | "
            "Bb4:0.5 D5:0.5 F5:0.5 Bb5:0.5 A5:0.5 G5:0.5 F5:0.5 D5:0.5 | "
            "A4:0.5 C#5:0.5 E5:0.5 A5:0.5 G5:0.5 E5:0.5 C#5:1")
    mel(tr, lead, tune, 0, 0.24, 0.95)
    drums(tr, {"k": [0, 0.5, 1.5, 2, 2.5, 3.5], "s": [1, 3],
               "h": [0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5], "o": [3.5]},
          {"k": 0.58, "s": 0.44, "h": 0.12, "o": 0.12})
    tr.reverb(1.5, 0.16, seed=7)
    tr.master(0.11)
    return tr


def song_ending():
    """结局：F 大调，76 BPM。钢琴与钟声，释然而温暖。"""
    tr = Track(76, 8)
    chords = [("F", "maj"), ("C", "maj"), ("D", "min"), ("Bb", "maj"),
              ("F", "maj"), ("C", "maj"), ("Bb", "maj"), ("F", "maj")]
    pad_chords(tr, chords, 3, 0.1)
    pad_chords(tr, chords, 4, 0.05, strings)
    arp(tr, piano, chords, 3, (0, 1, 2, 3, 4, 3, 2, 1), 0.5, 0.2, 2.4)
    for bi, (r, q) in enumerate(chords):
        root = chord_midi(r, q, 2)[0]
        tr.put(bass(freq_midi(root), 2.2 * tr.spb, 1.0), bi * 4, 0.32)
        tr.put(bass(freq_midi(root + 7), 1.6 * tr.spb, 1.0), bi * 4 + 2, 0.22)
    tune = ("A4:1 C5:1 F5:1.5 E5:0.5 | E5:1 D5:1 C5:2 | D5:1 F5:1 A5:1.5 G5:0.5 | "
            "F5:1 D5:1 Bb4:2 | A4:0.5 C5:0.5 F5:1 A5:1 G5:1 | G5:1 E5:1 C5:2 | "
            "D5:1 F5:1 A5:1 G5:1 | F5:1 E5:0.5 D5:0.5 C5:2")
    mel(tr, piano, tune, 0, 0.31, 1.5)
    mel(tr, flute, tune, 0, 0.14)
    for beat, note in [(16, "F6"), (18, "C6"), (20, "A5"), (24, "D6"), (28, "C6")]:
        tr.put(bell(freq(note), 2 * tr.spb, 1.0), beat, 0.1)
    tr.reverb(2.8, 0.3, seed=8)
    tr.master(0.085)
    return tr


# ------------------------------------------------------------------ 音效

def sfx_select():
    n = int(0.08 * SR)
    t = _t(n)
    sig = (np.sin(2 * np.pi * 1250 * t) + 0.3 * np.sin(2 * np.pi * 2500 * t)) * np.exp(-t * 55.0)
    return _norm(sig) * 0.55


def sfx_confirm():
    a = self_tone(880.0, 0.07)
    b = self_tone(1320.0, 0.09)
    return np.concatenate([a * 0.7, b])


def self_tone(f, dur, decay=45.0):
    n = int(dur * SR)
    t = _t(n)
    sig = np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * 2 * f * t)
    return _norm(sig * np.exp(-t * decay) * (1.0 - np.exp(-t * 1500.0)))


def sfx_hit():
    n = int(0.26 * SR)
    t = _t(n)
    rng = np.random.default_rng(21)
    noise = _filt(rng.standard_normal(n), 900.0) * np.exp(-t * 34.0)
    thump = np.sin(2 * np.pi * np.cumsum(70.0 + 80.0 * np.exp(-t * 40.0)) / SR) * np.exp(-t * 22.0)
    return _norm(noise * 0.8 + thump * 0.9) * 0.85


def sfx_magic():
    n = int(0.5 * SR)
    t = _t(n)
    f = 420.0 + 900.0 * (t / 0.5) ** 1.6
    ph = 2 * np.pi * np.cumsum(f) / SR
    sig = np.sin(ph) + 0.35 * np.sin(2.01 * ph)
    rng = np.random.default_rng(23)
    spark = _filt(rng.standard_normal(n), 4000.0, "highpass") * np.exp(-t * 9.0) * 0.25
    env = (1.0 - np.exp(-t * 60.0)) * np.exp(-t * 5.0)
    return _norm((sig + spark) * env) * 0.7


def sfx_heal():
    total = np.zeros(int(1.6 * SR))
    for i, note in enumerate(["C6", "E6", "G6", "C7"]):
        s = bell(freq(note), 0.3, 1.0) * 0.5
        st = int(i * 0.075 * SR)
        k = min(len(s), len(total) - st)
        total[st:st + k] += s[:k]
    return _norm(total) * 0.6


def sfx_chest():
    total = np.zeros(int(1.3 * SR))
    for i, note in enumerate(["E6", "G6", "C7"]):
        s = bell(freq(note), 0.3, 1.0) * 0.5
        st = int(i * 0.09 * SR)
        k = min(len(s), len(total) - st)
        total[st:st + k] += s[:k]
    return _norm(total) * 0.6


def sfx_victory():
    tr = Track(150, 2)
    tr.beats = 4
    seq = [("C5", 0.0, 0.4), ("E5", 0.5, 0.4), ("G5", 1.0, 0.4), ("C6", 1.5, 1.9)]
    for note, beat, d in seq:
        tr.put(lead(freq(note), d * tr.spb * 0.9, 1.0), beat, 0.32)
        tr.put(brass(freq(note) * 0.5, d * tr.spb, 1.0), beat, 0.16)
    for note in ["C4", "E4", "G4"]:
        tr.put(pad(freq(note), 2.2 * tr.spb, 1.0), 1.5, 0.16)
    tr.reverb(1.2, 0.25, seed=9)
    tr.master(0.12)
    return tr.buf


def sfx_defeat():
    tr = Track(90, 1)
    for i, note in enumerate(["A4", "F4", "D4"]):
        tr.put(piano(freq(note), 0.9 * tr.spb, 1.0), i * 0.8, 0.34)
    tr.put(pad(freq("D3"), 3.5 * tr.spb, 1.0), 1.6, 0.16)
    tr.put(pad(freq("A3"), 3.5 * tr.spb, 1.0), 1.6, 0.12)
    tr.reverb(1.6, 0.3, seed=10)
    tr.master(0.1)
    return tr.buf


# ------------------------------------------------------------------ 输出

def write_wav(path, sig, normalize_peak=0.9, fade=0.0):
    sig = np.asarray(sig, dtype=np.float64).copy()
    if fade > 0.0:
        k = min(len(sig), int(fade * SR))
        ramp = 0.5 * (1.0 + np.cos(np.linspace(0.0, np.pi, k)))
        sig[-k:] *= ramp
    peak = float(np.max(np.abs(sig))) or 1.0
    sig = sig / peak * normalize_peak
    data = np.round(sig * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    rms = float(np.sqrt(np.mean((data / 32767.0) ** 2)))
    return len(data) / SR, rms


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
    out = os.path.abspath(out)
    os.makedirs(out, exist_ok=True)
    songs = {
        "bgm_title": song_title,
        "bgm_village": song_village,
        "bgm_field": song_field,
        "bgm_cave": song_cave,
        "bgm_battle": song_battle,
        "bgm_boss": song_boss,
        "bgm_ending": song_ending,
    }
    print("== BGM")
    for name, fn in songs.items():
        tr = fn()
        dur, rms = write_wav(os.path.join(out, name + ".wav"), tr.buf, 0.86)
        print("  %-12s %5.2fs  rms %.3f" % (name, dur, rms))
    sfx = {
        "sfx_select": sfx_select,
        "sfx_confirm": sfx_confirm,
        "sfx_hit": sfx_hit,
        "sfx_magic": sfx_magic,
        "sfx_heal": sfx_heal,
        "sfx_chest": sfx_chest,
        "sfx_victory": sfx_victory,
        "sfx_defeat": sfx_defeat,
    }
    print("== SFX")
    fades = {"sfx_heal": 0.55, "sfx_chest": 0.45, "sfx_victory": 0.1, "sfx_defeat": 0.2}
    for name, fn in sfx.items():
        sig = fn()
        dur, rms = write_wav(os.path.join(out, name + ".wav"), sig, 0.82, fades.get(name, 0.012))
        print("  %-12s %5.2fs  rms %.3f" % (name, dur, rms))


if __name__ == "__main__":
    main()
