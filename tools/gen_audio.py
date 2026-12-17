#!/usr/bin/env python3
"""Gera os efeitos sonoros e a música de fundo do Rainbow Tile.

Todo o áudio é sintetizado aqui, sem amostras externas, e gravado como WAV
mono de 16 bits em assets/sfx/ e assets/music/. Rode de novo depois de mudar
qualquer som:

    python3 tools/gen_audio.py

Alvos de mixagem (skill audio-design): pico de cada efeito em -3 dBFS, música
com pico em -12 dBFS para ficar por baixo dos efeitos.
"""

import math
import os
import random
import struct
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(ROOT, "assets", "sfx")
MUSIC_DIR = os.path.join(ROOT, "assets", "music")

SFX_RATE = 22050
MUSIC_RATE = 16000


def note(name):
    """Frequência de uma nota como 'C5' ou 'F#4'."""
    names = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6,
             "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
    pitch, octave = name[:-1], int(name[-1])
    midi = 12 * (octave + 1) + names[pitch]
    return 440.0 * 2 ** ((midi - 69) / 12)


def silence(seconds, rate):
    return [0.0] * int(seconds * rate)


def mix_into(buf, start, samples, wrap=False):
    for i, s in enumerate(samples):
        j = start + i
        if wrap:
            buf[j % len(buf)] += s
        elif j < len(buf):
            buf[j] += s


def tone(freq, seconds, rate, attack=0.005, decay=0.25, harmonics=((1, 1.0),),
         sweep_to=None, vibrato=0.0):
    """Tom com envelope exponencial; `harmonics` é uma lista (múltiplo, ganho)."""
    n = int(seconds * rate)
    out = []
    phase = [0.0] * len(harmonics)
    for i in range(n):
        t = i / rate
        f = freq
        if sweep_to is not None:
            f = freq + (sweep_to - freq) * (i / n)
        if vibrato:
            f *= 1 + vibrato * math.sin(2 * math.pi * 5.5 * t)
        env = min(1.0, t / attack) if attack > 0 else 1.0
        env *= math.exp(-t / decay) if decay > 0 else 1.0
        tail = min(1.0, (n - i) / (0.01 * rate))  # evita clique no fim
        s = 0.0
        for k, (mult, gain) in enumerate(harmonics):
            phase[k] += 2 * math.pi * f * mult / rate
            s += gain * math.sin(phase[k])
        out.append(s * env * tail)
    return out


def normalize(buf, peak_db):
    peak = max(1e-9, max(abs(s) for s in buf))
    target = 10 ** (peak_db / 20)
    return [s * target / peak for s in buf]


def write_wav(path, buf, rate):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        frames = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in buf)
        w.writeframes(frames)
    print(f"{os.path.relpath(path, ROOT)}: {len(buf) / rate:.2f} s")


PLUCK = ((1, 1.0), (2, 0.35), (3, 0.12))
BELL = ((1, 1.0), (2.76, 0.25), (5.4, 0.08))


def sfx_correct(step):
    """Acerto: nota de uma escala pentatônica que sobe com a sequência."""
    scale = ["C5", "D5", "E5", "G5", "A5", "C6"]
    f = note(scale[step])
    buf = tone(f, 0.32, SFX_RATE, decay=0.12, harmonics=PLUCK)
    sparkle = tone(f * 2, 0.2, SFX_RATE, decay=0.05, harmonics=((1, 0.25),))
    mix_into(buf, int(0.02 * SFX_RATE), sparkle)
    return normalize(buf, -3)


def sfx_wrong():
    buf = tone(200, 0.28, SFX_RATE, attack=0.004, decay=0.12,
               harmonics=((1, 1.0), (1.5, 0.45), (2, 0.2)), sweep_to=120)
    return normalize(buf, -4)


def sfx_click():
    return normalize(tone(1250, 0.05, SFX_RATE, attack=0.001, decay=0.015), -8)


def sfx_tick():
    return normalize(tone(950, 0.06, SFX_RATE, attack=0.001, decay=0.02, harmonics=BELL), -9)


def sfx_win():
    buf = silence(1.4, SFX_RATE)
    for i, n in enumerate(["C5", "E5", "G5", "C6"]):
        mix_into(buf, int(i * 0.11 * SFX_RATE), tone(note(n), 0.5, SFX_RATE, decay=0.18, harmonics=PLUCK))
    for n in ["C5", "E5", "G5", "C6"]:
        mix_into(buf, int(0.46 * SFX_RATE), tone(note(n), 0.9, SFX_RATE, attack=0.02, decay=0.35, harmonics=BELL))
    return normalize(buf, -3)


def sfx_lose():
    buf = silence(1.2, SFX_RATE)
    for i, n in enumerate(["G4", "E4", "C4"]):
        mix_into(buf, int(i * 0.24 * SFX_RATE),
                 tone(note(n), 0.6, SFX_RATE, attack=0.01, decay=0.25, harmonics=((1, 1.0), (3, 0.1)), vibrato=0.004))
    return normalize(buf, -5)


def sfx_reveal():
    """A cidade ganha uma cor: acorde brilhante com notas de 'purpurina'."""
    rng = random.Random(7)
    buf = silence(2.4, SFX_RATE)
    for n in ["C4", "G4", "C5", "E5", "D6"]:
        mix_into(buf, 0, tone(note(n), 2.2, SFX_RATE, attack=0.35, decay=0.9, harmonics=BELL, vibrato=0.003))
    glitter = ["C6", "D6", "E6", "G6", "A6", "C7"]
    for k in range(12):
        start = int((0.15 + k * 0.12) * SFX_RATE)
        mix_into(buf, start, tone(note(rng.choice(glitter)), 0.3, SFX_RATE, decay=0.08,
                                  harmonics=((1, 0.35),)))
    return normalize(buf, -3)


def music_loop():
    """Loop calmo de 8 compassos (C, G, Am, F) a 84 bpm, sem cliques na emenda."""
    bpm = 84
    beat = 60 / bpm
    chords = [["C3", "E4", "G4", "C5"], ["G2", "D4", "G4", "B4"],
              ["A2", "E4", "A4", "C5"], ["F2", "C4", "F4", "A4"]]
    arp = [0, 2, 1, 3, 2, 1, 3, 2]
    bars_per_chord = 2
    total = len(chords) * bars_per_chord * 4 * beat
    buf = silence(total, MUSIC_RATE)
    for ci, chord in enumerate(chords):
        start_s = ci * bars_per_chord * 4 * beat
        length = bars_per_chord * 4 * beat
        # pad: entra e sai devagar dentro da sua janela
        for n in chord[1:]:
            pad = tone(note(n), length, MUSIC_RATE, attack=0.6, decay=0, harmonics=((1, 0.5), (2, 0.08)))
            fade = int(0.7 * MUSIC_RATE)
            for i in range(len(pad)):
                if i > len(pad) - fade:
                    pad[i] *= (len(pad) - i) / fade
            mix_into(buf, int(start_s * MUSIC_RATE), pad, wrap=True)
        # baixo nas batidas 1 e 3
        for b in range(bars_per_chord * 4):
            if b % 2 == 0:
                mix_into(buf, int((start_s + b * beat) * MUSIC_RATE),
                         tone(note(chord[0]), beat * 1.6, MUSIC_RATE, attack=0.01, decay=0.5,
                              harmonics=((1, 0.9), (2, 0.2))), wrap=True)
        # arpejo em colcheias, suave
        for k in range(bars_per_chord * 8):
            n = chord[1:][arp[k % len(arp)] % 3]
            f = note(n) * 2
            mix_into(buf, int((start_s + k * beat / 2) * MUSIC_RATE),
                     tone(f, beat, MUSIC_RATE, attack=0.005, decay=0.18, harmonics=BELL), wrap=True)
    # o rabo das últimas notas volta para o começo, então o loop emenda sem buraco
    return normalize(buf, -12)


def main():
    for step in range(6):
        write_wav(os.path.join(SFX_DIR, f"correct_{step}.wav"), sfx_correct(step), SFX_RATE)
    write_wav(os.path.join(SFX_DIR, "wrong.wav"), sfx_wrong(), SFX_RATE)
    write_wav(os.path.join(SFX_DIR, "click.wav"), sfx_click(), SFX_RATE)
    write_wav(os.path.join(SFX_DIR, "tick.wav"), sfx_tick(), SFX_RATE)
    write_wav(os.path.join(SFX_DIR, "win.wav"), sfx_win(), SFX_RATE)
    write_wav(os.path.join(SFX_DIR, "lose.wav"), sfx_lose(), SFX_RATE)
    write_wav(os.path.join(SFX_DIR, "reveal.wav"), sfx_reveal(), SFX_RATE)
    write_wav(os.path.join(MUSIC_DIR, "city_loop.wav"), music_loop(), MUSIC_RATE)


if __name__ == "__main__":
    main()
