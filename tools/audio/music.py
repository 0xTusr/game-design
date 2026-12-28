"""The music and the room, composed here and made from maths (no downloads). Run: python tools/audio/music.py
Needs ffmpeg with libvorbis on the PATH.

Every track is one loop. It is drawn on a ring exactly as long as its bars: a note or an echo that runs past the end
comes in again at the start, so the seam cannot be heard. At the end a table: length, loudness, the jump at the seam
next to the usual jump between two samples, and the size.
"""
import re
import subprocess
import tempfile
import wave
from pathlib import Path
import numpy as np
from synth import decay, filt, hz, kalimba, marimba, modes, noise, pluck, rise, room_impulse, swell, sweep, t, wood

RATE = 32000
OUT = Path(__file__).resolve().parents[2] / "game/assets/music"
rng = np.random.default_rng(11)

NOTES = {"C": 0, "C#": 1, "Db": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}
SHAPES = {"": [0, 4, 7], "m": [0, 3, 7], "maj7": [0, 4, 7, 11], "m7": [0, 3, 7, 10], "7": [0, 4, 7, 10], "7sus": [0, 5, 7, 10], "dim7": [0, 3, 6, 9]}


def note(name):
    """"C4" is 60."""
    found = re.match(r"([A-G][b#]?)(-?\d)", name)
    return 12 * (int(found.group(2)) + 1) + NOTES[found.group(1)]


def chord(name, low=57):
    """The notes of "Gm7" or "F/C", close together from `low` up; and the root for the bass."""
    name, _, under = name.partition("/")
    found = re.match(r"([A-G][b#]?)(.*)", name)
    root = NOTES[found.group(1)]
    tones = sorted(low + (root + step - low) % 12 for step in SHAPES[found.group(2)])
    bass = NOTES[under] if under else root
    return tones, 40 + (bass - 4) % 12  # the bass stays between E2 and D#3


class Ring:
    """A stereo loop. Times are in beats."""

    def __init__(self, bpm, bars, swing=0.5):
        self.beat = 60.0 / bpm
        self.length = int(round(bars * 4 * self.beat * RATE))
        self.out = np.zeros((2, self.length))
        self.wet = np.zeros((2, self.length))
        self.swing = swing

    def at(self, bar, eighth):
        """Seconds of an eighth in a bar. Swung: the second of each pair comes late."""
        pair, second = divmod(eighth, 2)
        if second >= 1:
            pair_at = pair + self.swing + (second - 1) * (1 - self.swing)
        else:
            pair_at = pair + second * 2 * self.swing
        return (bar * 4 + pair_at) * self.beat

    def add(self, seconds, sound, loud, pan=0.0, send=0.15, human=True):
        if human:  # nobody plays like a machine: 6 ms early or late, 12 % softer or harder
            seconds += rng.uniform(-0.006, 0.006)
            loud *= rng.uniform(0.88, 1.12)
        start = int(round(seconds * RATE))
        where = (start + np.arange(len(sound))) % self.length
        for side, gain in enumerate([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]):
            np.add.at(self.out[side], where, sound * loud * gain)
            np.add.at(self.wet[side], where, sound * loud * gain * send)

    def finish(self, seconds=0.45):
        """The room, also round the ring."""
        for side in range(2):
            ir = np.zeros(self.length)
            made = room_impulse(rng, RATE, seconds)
            ir[:len(made)] = made
            self.out[side] += np.fft.irfft(np.fft.rfft(self.wet[side]) * np.fft.rfft(ir), self.length)
        # A high-pass that knows about the ring: no rumble, no step at the seam.
        spectrum = np.fft.rfft(self.out)
        freq = np.fft.rfftfreq(self.length, 1 / RATE)
        shape = 1 / np.sqrt(1 + (35 / np.maximum(freq, 1e-3)) ** 4) / np.sqrt(1 + (freq / 9500) ** 8)
        return np.fft.irfft(spectrum * shape, self.length)


# ---- the players ------------------------------------------------------------------------------------------------

def mar(n, seconds=0.6, half=0.13): return marimba(hz(n), seconds, RATE, half)
def kal(n, seconds=1.0, half=0.26): return kalimba(hz(n), seconds, RATE, half)
def upright(n, seconds=0.7):
    x = t(seconds, RATE)
    body = modes(hz(n), [(1, 1.0, 0.22), (2, 0.35, 0.12), (3, 0.12, 0.07)], seconds, RATE)
    string = pluck(rng, hz(n), seconds, RATE, 0.994, 900.0)[:len(x)]
    return (body + 0.45 * string) * rise(x, 0.006) * np.clip((seconds - x) / 0.06, 0, 1)
def pizz(n, seconds=0.35):
    x = t(seconds, RATE)
    return pluck(rng, hz(n), seconds, RATE, 0.985, 2200.0)[:len(x)] * decay(x, 0.09)
def reed(n, seconds):
    """Something like a bass clarinet: a soft saw behind a low-pass, with a little wobble."""
    x = t(seconds, RATE)
    phase = 2 * np.pi * np.cumsum(hz(n) * (1 + 0.004 * np.sin(2 * np.pi * 5 * x) * rise(x, 0.25))) / RATE
    saw = sum(np.sin(k * phase) / k * (1.0 if k % 2 else 0.35) for k in range(1, 9))
    return filt(saw, "low", 1100, RATE) * rise(x, 0.035) * np.clip((seconds - x) / 0.07, 0, 1) * 0.8
def shaker(): x = t(0.09, RATE); return noise(rng, 0.09, 4200, 8500, RATE) * swell(x, 0.07)
def snap():
    x = t(0.12, RATE)
    body = noise(rng, 0.12, 1400, 3200, RATE) * (decay(x, 0.008) + 0.7 * decay(np.maximum(x - 0.012, 0), 0.02) * (x > 0.012))
    return body
def brush(): x = t(0.22, RATE); return noise(rng, 0.22, 900, 5000, RATE) * swell(x, 0.2)
def cork(n=72): x = t(0.09, RATE); return sweep(hz(n) * 0.5, hz(n), 0.012, 0.09, RATE) * decay(x, 0.018) * rise(x, 0.001)
def felt():
    x = t(0.18, RATE)
    return sweep(120, 48, 0.025, 0.18, RATE) * decay(x, 0.05) * rise(x, 0.003)
def block(high): return wood(1150 if high else 820, 0.09, RATE, 0.014)


# ---- home: the menu and the lobby -------------------------------------------------------------------------------
# 92 beats a minute, swung, F major, 32 bars: A A B A.

A = ["Fmaj7", "Dm7", "Gm7", "C7", "Fmaj7", "Dm7", "Gm7", "C7sus C7"]
B = ["Bbmaj7", "Am7", "Gm7", "C7", "Bbmaj7", "Bdim7", "F/C", "C7"]
# The tune, bar by bar: (eighth, note, length in eighths). The motif is the first two bars.
MOTIF = [[(0, "A4", 1), (1, "C5", 2), (3, "D5", 1), (4, "C5", 2), (6, "A4", 2)], [(0, "F4", 2), (2, "A4", 1), (3, "D4", 4)]]
ANSWER = [[(0, "G4", 1), (1, "A4", 2), (3, "C5", 1), (4, "A4", 2), (6, "G4", 2)], [(0, "C5", 2), (2, "A4", 1), (3, "G4", 4)]]
AGAIN = [MOTIF[0], [(0, "F4", 2), (2, "A4", 1), (3, "D5", 3), (6, "C5", 2)]]
CLIMB = [[(0, "G4", 1), (1, "A4", 1), (2, "C5", 1), (3, "D5", 2), (5, "F5", 3)], [(0, "D5", 2), (2, "C5", 2), (4, "G4", 3)]]
HOME_WARD = [[(0, "G4", 1), (1, "A4", 1), (2, "C5", 1), (3, "D5", 2), (5, "C5", 2)], [(0, "A4", 2), (2, "G4", 1), (3, "F4", 5)]]
MIDDLE = [
    [(0, "F5", 3), (3, "D5", 1), (4, "C5", 4)], [(0, "C5", 3), (3, "A4", 1), (4, "G4", 4)],
    [(0, "D5", 3), (3, "C5", 1), (4, "A4", 2), (6, "G4", 2)], [(0, "C5", 6), (6, "D5", 2)],
    [(0, "F5", 3), (3, "D5", 1), (4, "F5", 2), (6, "G5", 2)], [(0, "F5", 2), (2, "D5", 2), (4, "F5", 4)],
    [(0, "C5", 3), (3, "A4", 1), (4, "C5", 4)], [(0, "D5", 2), (2, "C5", 2), (4, "A4", 2), (6, "G4", 2)],
]


def home():
    ring = Ring(92, 32, 0.62)
    chords = A + A + B + A
    tune = (MOTIF + ANSWER + AGAIN + CLIMB) + (MOTIF + ANSWER + AGAIN + HOME_WARD) + MIDDLE + (MOTIF + ANSWER + AGAIN + HOME_WARD)
    for bar, name in enumerate(chords):
        halves = name.split()
        for eighth, n, long in tune[bar]:
            ring.add(ring.at(bar, eighth), kal(note(n), 0.3 + 0.18 * long, 0.12 + 0.05 * long), 0.5, 0.12, 0.3)
        # Marimba chords off the beat.
        for eighth, loud in [(1, 0.1), (3, 0.17), (5, 0.08), (7, 0.15)]:
            if eighth in (1, 5) and bar % 2 == 0:
                continue
            tones, _ = chord(halves[-1] if eighth >= 4 else halves[0])
            for k, n in enumerate(tones):
                ring.add(ring.at(bar, eighth), mar(n, 0.45, 0.1), loud, -0.35 + 0.08 * k, 0.2)
        # Bass: root, fifth, and a walk up into the next chord.
        _, root = chord(halves[0])
        _, second = chord(halves[-1])
        _, ahead = chord(chords[(bar + 1) % len(chords)].split()[0])
        ring.add(ring.at(bar, 0), upright(root, 0.9), 0.55, 0.0, 0.05)
        fifth = second + 7 if second + 7 <= 52 else second - 5
        ring.add(ring.at(bar, 4), upright(fifth, 0.6), 0.45, 0.0, 0.05)
        ring.add(ring.at(bar, 6), upright(ahead - 3, 0.3), 0.3, 0.0, 0.05)
        ring.add(ring.at(bar, 7), upright(ahead - 1, 0.25), 0.34, 0.0, 0.05)
        # Percussion comes with the second A and leaves for the last two bars.
        if 8 <= bar < 30:
            for eighth in range(8):
                ring.add(ring.at(bar, eighth), shaker(), 0.11 if eighth % 2 else 0.06, 0.35, 0.08)
            for eighth in (2, 6):
                ring.add(ring.at(bar, eighth), brush(), 0.09, -0.15, 0.12)
                if bar >= 16:
                    ring.add(ring.at(bar, eighth), snap(), 0.09, 0.2, 0.3)
            if bar % 4 == 3:
                ring.add(ring.at(bar, 7), cork(72), 0.2, -0.45, 0.25)
    return ring


# ---- play: the minigames ----------------------------------------------------------------------------------------
# 124 beats a minute, straight, D major pentatonic and mixolydian, 32 bars.

CALL = [[(0, "A4", 1), (1, "B4", 1), (2, "D5", 2), (5, "B4", 1), (6, "A4", 2)], [(0, "G4", 1), (1, "E4", 1), (2, "G4", 2), (4, "C5", 3)],
        [(0, "B4", 1), (1, "D5", 1), (2, "E5", 2), (5, "D5", 1), (6, "B4", 2)], [(0, "A4", 2), (2, "F#4", 2), (4, "D4", 3)]]
REPLY = [[(0, "F#5", 1), (1, "E5", 1), (2, "D5", 2), (5, "E5", 1), (6, "F#5", 2)], [(0, "E5", 1), (1, "C5", 1), (2, "G4", 2), (4, "E5", 3)],
         [(0, "D5", 1), (1, "E5", 1), (2, "G5", 2), (5, "E5", 1), (6, "D5", 2)], [(0, "F#5", 2), (2, "E5", 1), (3, "D5", 4)]]


def play():
    ring = Ring(124, 32)
    for bar in range(32):
        name = ["D", "C", "G", "D"][bar % 4]
        tones, root = chord(name, 62)
        breathe = 20 <= bar < 24  # only percussion and bass
        melody = CALL if bar // 4 in (1, 6) else (REPLY if bar // 4 in (3, 7) else None)
        for beat in range(4):
            ring.add(ring.at(bar, beat * 2), felt(), 0.5, 0.0, 0.04)
        for eighth, high in [(2, True), (3, False), (6, True)] + ([(7, False)] if bar % 2 else []):
            ring.add(ring.at(bar, eighth), block(high), 0.17, 0.3 if high else 0.45, 0.18)
        for eighth in range(8):
            ring.add(ring.at(bar, eighth), shaker(), 0.1 if eighth % 2 else 0.05, -0.4, 0.06)
            # Bass in octaves.
            ring.add(ring.at(bar, eighth), upright(root + 12 * (eighth % 2), 0.22), 0.36 if eighth % 2 == 0 else 0.22, 0.0, 0.04)
        for eighth in (2, 6):
            ring.add(ring.at(bar, eighth), snap(), 0.12, 0.15, 0.25)
        if bar % 8 == 7:
            for k, eighth in enumerate([6, 6.5, 7, 7.5]):
                ring.add((bar * 4 + eighth / 2) * ring.beat, cork(67 + 3 * k), 0.22, -0.3 + 0.2 * k, 0.25)
        if breathe:
            continue
        # The marimba goes round in sixteenths, with accents.
        walk = [0, 1, 2, 1, 0, 2, 1, 2, 0, 1, 2, 1, 2, 0, 1, 2]
        for step in range(16):
            n = tones[walk[step] % len(tones)] + (12 if step in (6, 14) else 0)
            loud = 0.2 if step % 4 == 0 or step in (6, 11) else 0.09
            if melody:
                loud *= 0.65
            ring.add((bar * 4 + step / 4) * ring.beat, mar(n, 0.25, 0.055), loud, -0.25, 0.14)
        if melody:
            for eighth, n, long in melody[bar % 4]:
                ring.add(ring.at(bar, eighth), kal(note(n), 0.2 + 0.14 * long, 0.08 + 0.04 * long), 0.45, 0.25, 0.25)
                ring.add(ring.at(bar, eighth), mar(note(n), 0.3, 0.07), 0.14, 0.05, 0.2)
    return ring


# ---- board ------------------------------------------------------------------------------------------------------
# 104 beats a minute, from G minor to B flat major, tiptoe, 32 bars.

SNEAK = [[(0, "G3", 1), (2, "Bb3", 1), (3, "A3", 1), (4, "G3", 2)], [(0, "D4", 1), (2, "C#4", 1), (3, "D4", 3)],
         [(0, "Eb4", 1), (2, "D4", 1), (3, "C4", 1), (4, "Bb3", 2), (6, "C4", 1)], [(0, "A3", 3), (4, "F#3", 1), (6, "A3", 1)]]
SNEAK_2 = [[(0, "G3", 1), (2, "Bb3", 1), (3, "C4", 1), (4, "D4", 2)], [(0, "F4", 1), (2, "E4", 1), (3, "D4", 3)],
           [(0, "G4", 1), (2, "Eb4", 1), (3, "D4", 1), (4, "C4", 2), (6, "Eb4", 1)], [(0, "D4", 2), (3, "C4", 1), (4, "A3", 1), (6, "F#3", 1)]]
BRIGHT = [[(0, "D4", 1), (2, "F4", 1), (3, "D4", 1), (4, "Bb3", 3)], [(0, "G3", 1), (2, "Bb3", 1), (3, "D4", 3)],
          [(0, "Eb4", 1), (2, "G4", 1), (3, "Eb4", 1), (4, "Bb3", 3)], [(0, "C4", 1), (2, "Eb4", 1), (3, "F4", 1), (4, "A3", 3)]]
BRIGHT_2 = [BRIGHT[0], BRIGHT[1], BRIGHT[2], [(0, "A3", 1), (1, "Bb3", 1), (2, "C4", 1), (4, "D4", 1), (6, "F#3", 1)]]


def board():
    ring = Ring(104, 32)
    minor = ["Gm", "Gm", "Cm", "D7"]
    major = ["Bb", "Gm", "Eb", "F7"]
    parts = [(minor, SNEAK), (minor, SNEAK_2), (minor, SNEAK), (["Gm", "Eb", "Cm", "D7"], SNEAK_2),
             (major, BRIGHT), (major, None), (major, BRIGHT), (["Bb", "Gm", "Cm", "D7"], BRIGHT_2)]
    for bar in range(32):
        names, tune = parts[bar // 4]
        tones, root = chord(names[bar % 4], 58)
        _, ahead = chord(parts[((bar + 1) % 32) // 4][0][(bar + 1) % 4])
        # Tiptoe: a low pluck, two little ones, a low pluck.
        ring.add(ring.at(bar, 0), upright(root, 0.5), 0.5, 0.0, 0.08)
        ring.add(ring.at(bar, 4), upright(root + 7 if root < 46 else root - 5, 0.4), 0.4, 0.0, 0.08)
        ring.add(ring.at(bar, 7), upright(ahead - 1, 0.25), 0.28, 0.0, 0.08)
        for eighth in (2, 6):
            for k, n in enumerate(tones):
                ring.add(ring.at(bar, eighth), pizz(n), 0.16, -0.35 + 0.15 * k, 0.25)
            ring.add(ring.at(bar, eighth), snap(), 0.19, 0.2, 0.3)
        if bar % 2 == 1:
            ring.add(ring.at(bar, 3), pizz(tones[-1] + 12), 0.13, 0.4, 0.35)
            ring.add(ring.at(bar, 5), pizz(tones[0] + 12), 0.11, 0.4, 0.35)
        if tune:
            for eighth, n, long in tune[bar % 4]:
                ring.add(ring.at(bar, eighth), reed(note(n), 0.12 + 0.24 * long), 0.27, 0.08, 0.2)
        else:  # the reed waits, the plucks climb on their toes
            for k, eighth in enumerate([0, 1, 3, 4, 5]):
                ring.add(ring.at(bar, eighth), pizz(tones[k % len(tones)] + 12), 0.2, -0.2 + 0.1 * k, 0.3)
        if bar >= 16:
            for eighth in (1, 5):
                ring.add(ring.at(bar, eighth), block(eighth == 1), 0.07, -0.45, 0.25)
            for eighth in range(0, 8, 2):
                ring.add(ring.at(bar, eighth + 1), shaker(), 0.05, 0.4, 0.1)
    return ring


# ---- the room ---------------------------------------------------------------------------------------------------

def ambience():
    """Twenty seconds of a cosy room: a low hum, and now and then a toy ticking far away."""
    ring = Ring(60, 5)
    seconds = ring.length / RATE
    x = np.arange(ring.length) / RATE
    hum = sum(loud * np.sin(2 * np.pi * freq * x + phase) for freq, loud, phase in [(55, 0.02, 0), (110, 0.012, 1.0), (165, 0.004, 2.0)])
    hum *= 1 + 0.25 * np.sin(2 * np.pi * x * 2 / seconds)
    spectrum = np.fft.rfft(rng.standard_normal(ring.length))
    freq = np.fft.rfftfreq(ring.length, 1 / RATE)
    spectrum *= 1 / (1 + (freq / 280) ** 2) / np.maximum(freq / 80, 1.0)
    air = np.fft.irfft(spectrum, ring.length)
    air *= 0.02 / np.sqrt(np.mean(air ** 2))
    ring.out += hum + air
    for at, pitch, pan, count in [(2.3, 1700, -0.6, 4), (8.9, 950, 0.5, 2), (13.4, 1350, 0.15, 1), (16.8, 1700, -0.5, 3)]:
        for i in range(count):
            tock = filt(wood(pitch * (1 - 0.04 * (i % 2)), 0.08, RATE, 0.012), "low", 2500, RATE)
            ring.add(at + 0.5 * i, tock, 0.035, pan, 1.6)
    return ring


# ---- writing it down --------------------------------------------------------------------------------------------

def save_wav(path, stereo):
    with wave.open(str(path), "wb") as f:
        f.setnchannels(2); f.setsampwidth(2); f.setframerate(RATE)
        f.writeframes((np.clip(stereo, -1, 1).T * 32767).astype("<i2").tobytes())


def lufs(path):
    said = subprocess.run(["ffmpeg", "-hide_banner", "-i", str(path), "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", said)[-1])


def decode(path):
    """Both channels at our own rate, as the game will hear it."""
    raw = subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(path), "-f", "s16le", "-ac", "2", "-ar", str(RATE), "-"], capture_output=True).stdout
    return np.frombuffer(raw, "<i2").reshape(-1, 2).T / 32768


def narrow(stereo, width):
    middle = stereo.mean(axis=0)
    side = (stereo[0] - stereo[1]) * 0.5 * width
    return np.array([middle + side, middle - side])


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    total = 0
    print(f"{'track':9} {'s':>6} {'LUFS':>6} {'peak':>6} {'seam':>7} {'usual':>7} {'biggest':>8} {'KB':>5}")
    with tempfile.TemporaryDirectory() as temp:
        # The room is a hum and some ticks: one channel and half the samples are plenty.
        small = {"ambience": ["-ac", "1", "-ar", "16000", "-q:a", "-1"]}
        for name, make, goal in [("home", home, -20.0), ("play", play, -20.0), ("board", board, -20.0), ("ambience", ambience, -32.0)]:
            s = narrow(make().finish(), 0.6)
            rough = Path(temp) / f"{name}.wav"
            s *= 0.5 / np.abs(s).max()
            save_wav(rough, s)
            s *= 10 ** ((goal - lufs(rough)) / 20)
            s = np.tanh(s / 0.85) * 0.85  # the rare loud moment is held back, not cut off
            save_wav(rough, s)
            path = OUT / f"{name}.ogg"
            subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(rough), "-c:a", "libvorbis", *small.get(name, ["-b:a", "40k"]),
                            "-map_metadata", "-1", "-fflags", "+bitexact", str(path)], check=True)
            made = decode(path)
            steps = np.abs(np.diff(made, axis=1))
            seam = np.abs(made[:, 0] - made[:, -1]).max()
            total += path.stat().st_size
            print(f"{name:9} {made.shape[1] / RATE:6.2f} {lufs(path):6.1f} {np.abs(made).max():6.2f} {seam:7.4f} {np.median(steps):7.4f} "
                  f"{np.percentile(steps, 99.9):8.4f} {path.stat().st_size / 1024:5.0f}")
            assert made.shape[1] == s.shape[1], f"{name}: the file is not exactly its bars long"
    print(f"together {total / 1024:.0f} KB")
