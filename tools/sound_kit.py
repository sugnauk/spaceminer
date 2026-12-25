"""Building blocks for the sound revamp (tools/sound_ships.py, sound_guns.py).

Everything is made here from noise and sine waves, nothing is sampled.
44.1 kHz, stereo as arrays of shape (n, 2). Two ways of working:

  loops      built in the frequency domain, where every part repeats a whole
             number of times in the loop, so there is no seam to hide
  one-shots  noise painted with a mask over time and pitch (`paint`), struck
             metal (`metal`), blasts (`blast`) and real rooms (`room`)

Needs numpy, scipy and ffmpeg.
"""
import os, subprocess, wave
import numpy as np
from scipy import signal

SR = 44100


def ts(d):
    return np.arange(int(SR * d)) / SR


def stereo(x):
    return x if x.ndim == 2 else np.stack([x, x], 1)


def fit(x, n):
    """Cut or pad to n samples."""
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros((n - len(x),) + x.shape[1:])])


def add(buf, x, at=0.0, gain=1.0):
    """Mix x into buf at `at` seconds; what runs over the end is dropped."""
    k = int(at * SR)
    if buf.ndim == 2:
        x = stereo(x)
    m = min(len(x), len(buf) - k)
    if m > 0:
        buf[k:k + m] += x[:m] * gain
    return buf


# ------------------------------------------------------------------ loudness
def _kweight(x):
    """Roughly how loud an ear finds it: low rumble counts for little."""
    b, a = signal.butter(2, 60 / (SR / 2), "high")
    y = signal.lfilter(b, a, x, axis=0)
    b, a = signal.butter(1, 1500 / (SR / 2), "high")
    return y + 0.58 * signal.lfilter(b, a, x, axis=0)


def loud(x, win=0.4):
    """Loudest `win` seconds in dB (one-shots), or the whole of a short clip."""
    y = _kweight(stereo(x)) ** 2
    y = y.mean(1)
    w = min(len(y), int(SR * win))
    c = np.concatenate([[0], np.cumsum(y)])
    return 10 * np.log10((c[w:] - c[:-w]).max() / w + 1e-12)


def limit(x, peak=0.94):
    """Catch the peaks without a hard edge: everything over 60% bends."""
    k = 0.6 * peak
    a = np.abs(x)
    over = a > k
    y = x.copy()
    y[over] = np.sign(x[over]) * (k + (peak - k) * np.tanh((a[over] - k) / (peak - k)))
    return y


def level(x, db, win=0.4, peak=0.94):
    """Bring a clip to a loudness, then hold its peaks."""
    for _ in range(3):
        x = limit(x * 10 ** ((db - loud(x, win)) / 20), peak)
    return x


def drive(x, k):
    """Push into soft clipping: adds the harmonics small speakers need."""
    m = np.abs(x).max() + 1e-9
    return np.tanh(x / m * k) / np.tanh(k)


def fades(x, a=0.001, r=0.02):
    x = x.copy()
    na, nr = max(1, int(SR * a)), max(1, int(SR * r))
    wa, wr = np.linspace(0, 1, na), np.linspace(1, 0, nr) ** 2
    if x.ndim == 2:
        wa, wr = wa[:, None], wr[:, None]
    x[:na] *= wa
    x[-nr:] *= wr
    return x


# --------------------------------------------------------------------- loops
class Loop:
    """One seamless loop of d seconds: every tone and wobble in it fits a whole
    number of times."""

    def __init__(self, d, seed):
        self.d, self.n = d, int(SR * d)
        self.t = np.arange(self.n) / SR
        self.r = np.random.default_rng(seed)
        self.f = np.fft.rfftfreq(self.n, 1 / SR)

    def hz(self, f):
        return max(1, round(f * self.d)) / self.d

    def noise(self, shape, width=1.0):
        """Noise with `shape(f)` as its spectrum. width 0: mono, 1: wide (the
        lows always stay in the middle)."""
        a = shape(np.maximum(self.f, 1.0))
        p1, p2 = self.r.uniform(0, 2 * np.pi, (2, len(self.f)))
        w = width * np.clip((self.f - 90) / 300, 0, 1)
        m, s = a * np.exp(1j * p1), a * np.exp(1j * p2) * w
        c = np.sqrt(1 + w * w)
        x = np.stack([np.fft.irfft((m + s) / c, self.n), np.fft.irfft((m - s) / c, self.n)], 1)
        return x / (x.std() + 1e-9)

    def wobble(self, lo, hi, depth=1.0, n=7):
        """A slow curve round 0, made of n waves between lo and hi Hz."""
        y = sum(np.sin(2 * np.pi * self.hz(f) * self.t + p) for f, p in zip(self.r.uniform(lo, hi, n), self.r.uniform(0, 6.28, n)))
        return y / np.abs(y).max() * depth

    def tone(self, f, amps, drift=0.0, rate=(0.3, 2.0), spread=0.0):
        """A tone and its harmonics. drift: how far the pitch wanders (radians
        of phase); spread: the harmonics move apart left and right."""
        f = self.hz(f)
        ph = 2 * np.pi * f * self.t + (self.wobble(*rate, depth=drift) if drift else 0.0)
        out = np.zeros((self.n, 2))
        for k, a in enumerate(amps, 1):
            if a and k * f < SR * 0.45:
                o = self.r.uniform(0, 6.28)
                q = self.r.uniform(-1, 1) * spread
                s = np.sin(k * ph + o) * a
                out[:, 0] += s * (1 - q * 0.6)
                out[:, 1] += s * (1 + q * 0.6)
        return out

    def moving(self, bands, tilt, lo=0.2, hi=1.2, deep=0.8, width=1.0):
        """Breath that moves: neighbouring bands of noise swell in turn.
        bands: edges in Hz; tilt(f): the overall colour."""
        out = np.zeros((self.n, 2))
        for a, b in zip(bands[:-1], bands[1:]):
            c = np.sqrt(a * b)
            x = self.noise(lambda f: np.exp(-0.5 * (np.log(f / c) / (np.log(b / a) * 0.6)) ** 2), width)
            out += x * tilt(c) * (1 - deep * (0.5 + 0.5 * self.wobble(lo, hi)))[:, None]
        return out

    def crackle(self, x, k=0.5, over=700):
        """What makes a jet tear the air: sharp one-sided spikes in the roar."""
        lp = np.fft.irfft(np.fft.rfft(x, axis=0) * (1 / (1 + (self.f / over) ** 4))[:, None], self.n, axis=0)
        lp /= lp.std() + 1e-9
        sp = np.maximum(lp - 1.0, 0) ** 1.6
        d = np.fft.irfft(np.fft.rfft(sp, axis=0) * (np.minimum(self.f / 900, 1.0))[:, None], self.n, axis=0)
        return x / (x.std() + 1e-9) + d / (d.std() + 1e-9) * k

    def eq(self, x, fn):
        return np.fft.irfft(np.fft.rfft(x, axis=0) * fn(np.maximum(self.f, 1.0))[:, None], self.n, axis=0)

    def pulses(self, rate, make, vary=0.15):
        """Beats laid round the loop. make(i): one beat, stereo or mono."""
        out = np.zeros((self.n, 2))
        k = max(1, round(rate * self.d))
        for i in range(k):
            x = stereo(make(i)) * self.r.uniform(1 - vary, 1 + vary)
            idx = (int(i * self.n / k) + np.arange(len(x))) % self.n
            np.add.at(out, idx, x)
        return out


def hump(c, lo=1.0, hi=1.0):
    """A spectrum that peaks at c Hz and falls off lo octave powers below it
    and hi above it."""
    return lambda f: np.where(f < c, (f / c) ** lo, (c / f) ** hi)


def bell(c, w=0.5):
    return lambda f: np.exp(-0.5 * (np.log2(f / c) / w) ** 2)


# ----------------------------------------------------------------- one-shots
def paint(d, mask, r, width=0.6):
    """Noise painted by mask(t, f) -> loudness (arrays of time and pitch)."""
    n = int(SR * d)
    win, hop = 1024, 256
    out = []
    a = r.standard_normal((n + win, 2))
    m, s = a[:, 0], a[:, 1] * width
    for x in (m + s, m - s):
        f, t, z = signal.stft(x, SR, nperseg=win, noverlap=win - hop)
        g = mask(np.maximum(t, 0)[None, :], np.maximum(f, 20)[:, None])
        _, y = signal.istft(z * g, SR, nperseg=win, noverlap=win - hop)
        out.append(fit(y, n))
    return np.stack(out, 1)


def sweep(f, phase=0.0):
    """A sine that follows the pitch curve f (Hz per sample)."""
    return np.sin(2 * np.pi * np.cumsum(f) / SR + phase)


def glide(f0, f1, d, bend=4.0):
    """Pitch falling (or rising) fast at first, then slowly."""
    u = ts(d) / d
    return f1 + (f0 - f1) * np.exp(-bend * u)


def decay(d, tau, a=0.0005):
    t = ts(d)
    return np.minimum(t / a, 1) * np.exp(-t / tau)


def metal(d, f0, r, modes=14, tau=0.25, bright=0.7, spread=2.4):
    """Struck metal: a cloud of ringing modes that are not in tune, the high
    ones dying first."""
    t = ts(d)
    out = np.zeros((len(t), 2))
    f = f0
    for k in range(modes):
        a = bright ** k * r.uniform(0.5, 1.0)
        q = r.uniform(-0.5, 0.5)
        s = np.sin(2 * np.pi * f * t + r.uniform(0, 6.28)) * np.exp(-t / (tau * (f0 / f) ** 0.6)) * a
        out[:, 0] += s * (1 - q)
        out[:, 1] += s * (1 + q)
        f *= 1 + (spread - 1) * r.uniform(0.12, 0.42)
        if f > 15000:
            break
    out *= np.minimum(t / 0.0004, 1)[:, None]
    return out / (np.abs(out).max() + 1e-9)


def blast(d, r, low=70, body=350, crack=1.0, tau=0.09, width=0.4, thump=0.9):
    """Gunpowder: one hard pressure wave, then burning gas whose highs die
    first."""
    t = ts(d)
    w = 0.0016 * (90 / low) ** 0.7
    push = (1 - t / w) * np.exp(-1.4 * t / w) * (t < w * 9)
    gas = paint(d, lambda t, f: (f / body) ** 0.6 / (1 + (f / body) ** 1.15) * np.exp(-t / (tau * (body / f) ** 0.45 + 0.004)), r, width)
    x = gas / (np.abs(gas).max() + 1e-9) * 1.5
    edge = paint(d, lambda t, f: (f > 1800) * np.exp(-t / 0.006), r, width)
    x += edge / (np.abs(edge).max() + 1e-9) * 0.8 * crack
    x += stereo(push) * 1.1
    th = sweep(glide(low * 2.6, low, d, 9)) * decay(d, tau * 1.3, 0.001)
    return x + stereo(th) * thump


def room(x, r, d=0.6, size=0.02, bright=3500, wet=0.35, tail=None, low=120):
    """Put it in a place: early echoes off walls `size` seconds apart, then a
    tail d seconds long whose highs die first."""
    n = int(SR * d)
    ir = paint(d, lambda t, f: np.exp(-t * 6.9 / (d * np.clip((bright / f) ** 0.5, 0.15, 1.3))) * (f > low) * f / (f + 500) / (1 + (f / bright) ** 2), r, 1.0)
    ir /= np.sqrt((ir ** 2).sum(0).mean())
    ir *= np.minimum(ts(d) / (size * 2), 1)[:len(ir), None]
    for k in range(6):
        at = int(SR * size * (0.6 + k * 0.8 * r.uniform(0.8, 1.2)))
        if at < n:
            ir[at, k % 2] += 0.35 * 0.7 ** k
            ir[at, 1 - k % 2] += 0.2 * 0.7 ** k
    x = stereo(x)
    m = len(x) + (n if tail is None else int(SR * tail))
    y = np.stack([signal.fftconvolve(x[:, c], ir[:, c]) for c in (0, 1)], 1)
    return fit(x, m) + fit(y, m) * wet


def highpass(x, f, o=2):
    b = signal.butter(o, f / (SR / 2), "high", output="sos")
    return signal.sosfilt(b, x, axis=0)


def lowpass(x, f, o=2):
    b = signal.butter(o, f / (SR / 2), "low", output="sos")
    return signal.sosfilt(b, x, axis=0)


# --------------------------------------------------------------------- files
def save(path, x):
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    x = np.clip(x, -1, 1)
    with wave.open(path, "wb") as w:
        w.setnchannels(2 if x.ndim == 2 else 1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def read(path):
    p = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"], stdout=subprocess.PIPE, check=True)
    return np.frombuffer(p.stdout, "<f4").reshape(-1, 2).astype(float)
