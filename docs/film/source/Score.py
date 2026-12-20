"""Original score, instruments and foley, generated at 48 kHz; no samples."""

import numpy as np
from scipy import signal as dsp
from scipy.io import wavfile

S = 48000
tau = 2 * np.pi
rng = np.random.default_rng(3000)


def sec(d):
    return np.arange(round(S * d)) / S


def band(t, l, h):
    a = dsp.sosfilt(
        dsp.butter(3, [l, h], fs=S, btype="bandpass", output="sos"),
        rng.normal(size=len(t)),
    )
    return a / a.std()


def add(start, data, pan=0):
    i = round(start * S)
    j = min(len(mix), i + len(data))
    mix[i:j] += data[: j - i, None] * np.sqrt([1 - pan, 1 + pan])


def note(at, n, amp, d=1, pan=0, pad=False):
    f = 440 * 2 ** ((n - 69) / 12)
    t = sec(d)
    x = tau * f * t
    for direction in [-1, 1]:
        y = x * (1 + direction * 0.0016)
        env = (
            (1 - np.exp(-t / (0.19 if pad else 0.006)))
            * np.exp(-t / d * (1.2 if pad else 4.2))
            * np.minimum(1, (d - t) / (0.45 if pad else 0.18))
        )
        z = (
            np.sin(y + 0.72 * np.sin(y * 2.001) * np.exp(-t * 14))
            + 0.17 * np.sin(y * 2.004)
            + 0.065 * np.sin(y * 3.01)
            + 0.04 * np.sin(y * 4.996) * np.exp(-t * 4)
        )
        add(at, z * env * amp * 0.5, pan + direction * 0.32)


def kick(at, amp):
    t = sec(0.8)
    x = tau * (48 * t + 2.45 * (1 - np.exp(-41 * t)))
    add(
        at,
        amp
        * (np.sin(x) + 0.28 * np.sin(x * 2))
        * np.exp(-8 * t)
        * (1 - np.exp(-480 * t)),
    )


def tap(at, amp, pan=0, key=False):
    t = sec(0.12)
    r = rng.uniform(0.85, 1.2)
    a = tau * t * r * (610 if key else 968)
    z = 0.48 * band(t, 2200, 9200) * np.exp(-410 * t) + (
        0.48 * np.sin(a) + 0.32 * np.sin(a * 2.3) + 0.25 * np.sin(a * 0.48)
    ) * np.exp(-154 * t)
    add(at, z * amp, pan)
    add(at + 0.041, z * amp * 0.44, pan)


def swell(at, d, level):
    t = sec(d)
    add(
        at - d,
        band(t, 230, 2900)
        * np.sin(t / d * np.pi / 2) ** 3
        * np.minimum(1, (d - t) * 28)
        * level,
        0.12,
    )


for social in [False, True]:
    dur, meet, select, build, stop, end = (
        (20, 4.8, 8.08, 11.85, 13.8, 16.5)
        if social
        else (40, 7, 12.08, 17.5, 20, 35.83)
    )
    mix = np.zeros((S * dur, 2))
    t = sec(stop + 0.58)
    speed = np.interp(
        t,
        [0, meet - 0.3, meet + 0.3, build, stop, stop + 0.58],
        [0.11, 1, 0.52, 0.77, 0.97, 0.02],
    )
    phase = np.cumsum((67 + 427 * speed + 1.8 * np.sin(t * 3)) * tau / S)
    env = (
        speed**1.5
        * np.minimum(1, t * 3)
        * np.interp(t, [0, stop, stop + 0.18, stop + 0.58], [1, 1, 0.48, 0])
    )
    for k in [-1, 1]:
        a = (
            0.026 * band(t, 90, 570)
            + 0.017 * band(t, 580, 1900)
            + 0.006 * band(t, 1800, 7000)
        )
        a *= 1 + 0.07 * np.sin(phase / 11)
        a += (
            0.014 * np.sin(phase * (1 + k * 0.004))
            + 0.007 * np.sin(phase * 2.02)
            + 0.016 * np.sin(phase / 5)
        )
        add(0, a * env, k * 0.76)
    for i in range(24):
        tap(
            (0.036 + i * 0.068 + rng.uniform(-0.019, 0.019)) * (0.74 if social else 1),
            rng.uniform(0.044, 0.093),
            rng.uniform(-0.52, 0.52),
            True,
        )
    for at in np.arange(0.1, meet - 0.1, meet / 8):
        kick(at, 0.082 + at / meet * 0.06)
    for n in [35, 47, 54]:
        note(0, n, 0.046, meet, 0, True)
    swell(meet, 0.92, 0.037)
    swell(meet * 0.5, 0.45, 0.018)
    # Resolution: muted felt-key harmonics over a softly pulsed bass.
    beat = (build - meet) / 18

    def phrase(at, notes, b, steps=6):
        for j, n in enumerate(notes):
            note(
                at,
                n,
                0.083 if j == 0 else 0.034,
                b * steps + 0.36,
                (-1) ** j * 0.21,
                True,
            )
        for j, idx in enumerate([2, 3, 4, 2, 3, 1, 4, 2, 3, 2, 4, 3][: steps * 2]):
            if j in (1, 4, 8, 11):
                continue
            note(
                at + j * b * 0.5,
                notes[idx] + 12,
                0.086 if j % 3 == 0 else 0.049,
                b * 2.1,
                0.29 * np.sin(j * 1.4),
            )
        for j in range(steps):
            if j in [0, 3, 5]:
                kick(at + j * b, 0.218 if not j else 0.137)
            u = sec(0.10)
            add(
                at + (j + 0.5) * b,
                0.018 * band(u, 5700, 11500) * np.exp(-60 * u),
                0.39 * (-1) ** j,
            )

    chords = [
        [38, 45, 54, 57, 64],
        [33, 45, 52, 59, 61],
        [35, 42, 50, 54, 61],
        [31, 43, 50, 57, 59],
    ]
    for j in range(3):
        phrase(meet + j * 6 * beat, chords[j], beat)
    phrase(build, chords[3], (stop - build) / 5, 5)
    for a in [select, stop]:
        tap(a, 0.27)
    note(stop, 81, 0.075, 0.34)
    mix[round(stop * S) :] *= np.minimum(
        1, np.maximum(0, (0.61 - sec(dur - stop)) / 0.38)
    )[:, None]
    if not social:
        note(21.98, 69, 0.074, 1.8)
        note(22.36, 76, 0.053, 1.4)
        swell(23.5, 0.59, 0.017)
        phrase(23.5, chords[2], 0.625)
        tap(27.25, 0.25, 0.32)
        note(27.31, 74, 0.106, 1.61)
        note(27.46, 81, 0.064, 1.3)
        swell(29, 0.65, 0.025)
        phrase(29, chords[3], 3.5 / 6)
        phrase(32.5, chords[1], 3.33 / 6)
        tap(32.71, 0.134, 0.23)
    swell(end, 0.48, 0.015)
    kick(end, 0.167)
    for j, n in enumerate([38, 45, 54, 61, 64]):
        note(end, n, 0.062, 3.38, 0, True)
    for j, n in enumerate([74, 81, 78]):
        note(
            end + [0, 0.19, 0.47][j],
            n,
            [0.145, 0.091, 0.136][j],
            2.84,
            [-0.16, 0.22, 0.02][j],
        )
    for j in range(2):
        ir = sec(0.95)
        echo = rng.normal(size=len(ir)) * np.exp(-ir * 6) * np.minimum(1, ir * 30)
        echo = dsp.sosfilt(dsp.butter(2, 5000, fs=S, output="sos"), echo)
        echo /= np.linalg.norm(echo)
        mix[:, j] += 0.139 * dsp.fftconvolve(mix[:, j], echo)[: len(mix)]
    mix *= np.clip((dur - sec(dur)) / 0.55, 0, 1)[:, None]
    mix = np.tanh(2.55 * mix) * 0.9
    wavfile.write(
        "../work/" + ("social" if social else "master") + ".wav",
        S,
        mix.astype("float32"),
    )
