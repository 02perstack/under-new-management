"""Render the original Work in Motion equipment SFX with the Python standard library.

Deterministic (fixed seeds), 22.05 kHz mono 16-bit, quiet-mixed (peak about -12 dBFS).
Run from the project folder: python Audio/render_sfx.py
"""
from array import array
from math import exp, sin, tau, pi
from pathlib import Path
import random
import sys

RATE = 22050
PEAK = 0.26


def n(sec):
	return int(RATE * sec)


def noise(rng, count):
	return [rng.uniform(-1, 1) for _ in range(count)]


def lowpass(x, cutoff):
	a = 1 - exp(-tau * cutoff / RATE)
	y, s = [], 0.0
	for v in x:
		s += a * (v - s)
		y.append(s)
	return y


def highpass(x, cutoff):
	low = lowpass(x, cutoff)
	return [v - l for v, l in zip(x, low)]


def band(x, lo, hi):
	return lowpass(highpass(x, lo), hi)


def env_decay(count, rate):
	return [exp(-rate * i / RATE) for i in range(count)]


def add_at(dst, src, start, gain=1.0):
	for i, v in enumerate(src):
		j = start + i
		if 0 <= j < len(dst):
			dst[j] += v * gain


def loopify(x, count, fade=n(0.06)):
	"""x has count+fade samples; crossfade the tail into the head so the loop is seamless."""
	out = x[:count]
	for i in range(fade):
		t = i / fade
		out[i] = x[i] * t + x[count + i] * (1 - t)
	return out


def fade_edges(x, ms=4):
	f = n(ms / 1000)
	for i in range(min(f, len(x))):
		x[i] *= i / f
		x[-1 - i] *= i / f
	return x


def saw():
	rng = random.Random(101); total = n(1.0); fade = n(0.06)
	nz = band(noise(rng, total + fade), 900, 5200)
	x = []
	for i in range(total + fade):
		stroke = 0.5 + 0.5 * sin(tau * 3 * i / RATE)
		x.append(nz[i] * (0.35 + 0.65 * stroke) + 0.25 * sin(tau * 420 * i / RATE) * stroke)
	return loopify(x, total, fade)


def press():
	rng = random.Random(102); total = n(1.0); x = [0.0] * total
	for start, g in ((0, 1.0), (n(0.5), 0.8)):
		thump = [sin(tau * (62 - 30 * i / n(0.3)) * i / RATE) * exp(-9 * i / RATE) for i in range(n(0.3))]
		add_at(x, thump, start, g)
		click = lowpass(noise(rng, n(0.05)), 2500)
		add_at(x, [v * e for v, e in zip(click, env_decay(len(click), 120))], start, 0.6 * g)
	return fade_edges(x)


def weld():
	rng = random.Random(103); total = n(1.0); fade = n(0.06)
	hum_hz = 100
	nz = band(noise(rng, total + fade), 1500, 6500)
	x = []
	for i in range(total + fade):
		buzz = sin(tau * hum_hz * i / RATE) + 0.5 * sin(tau * hum_hz * 2 * i / RATE) + 0.3 * sin(tau * hum_hz * 3 * i / RATE)
		crackle = nz[i] * (1.0 if rng.random() > 0.55 else 0.25)
		x.append(0.5 * buzz + 0.55 * crackle)
	return loopify(x, total, fade)


def grinder():
	rng = random.Random(104); total = n(1.0); fade = n(0.06)
	nz = band(noise(rng, total + fade), 2000, 7500)
	x = [nz[i] * (0.8 + 0.2 * sin(tau * 38 * i / RATE)) + 0.2 * sin(tau * 220 * i / RATE) for i in range(total + fade)]
	return loopify(x, total, fade)


def drill():
	rng = random.Random(105); total = n(1.0); fade = n(0.06)
	nz = band(noise(rng, total + fade), 400, 2800)
	x = []
	for i in range(total + fade):
		rev = 0.6 + 0.4 * sin(tau * 2 * i / RATE)
		x.append(0.6 * sin(tau * 300 * i / RATE) * rev + 0.3 * sin(tau * 600 * i / RATE) + 0.35 * nz[i])
	return loopify(x, total, fade)


def bench():
	rng = random.Random(106); total = n(1.2); x = [0.0] * total
	for start in (0.0, 0.17, 0.41, 0.58, 0.93):
		f = rng.choice((620, 910, 1330, 1780))
		length = n(0.14)
		hit = [sin(tau * f * i / RATE) * exp(-28 * i / RATE) + 0.5 * sin(tau * f * 2.7 * i / RATE) * exp(-45 * i / RATE) for i in range(length)]
		add_at(x, hit, n(start), rng.uniform(0.4, 1.0))
		add_at(x, [v * e for v, e in zip(noise(rng, n(0.02)), env_decay(n(0.02), 200))], n(start), 0.5)
	return fade_edges(x)


def inspect():
	total = n(1.0); x = [0.0] * total
	for start, f in ((0.0, 1320), (0.18, 1760)):
		length = n(0.13)
		beep = [sin(tau * f * i / RATE) * min(1, i / 60, (length - i) / 120) for i in range(length)]
		add_at(x, beep, n(start))
	return x


def hum():
	total = n(1.0); x = []
	for i in range(total):
		t = i / RATE
		x.append(sin(tau * 100 * t) + 0.5 * sin(tau * 200 * t) + 0.25 * sin(tau * 300 * t) + 0.08 * sin(tau * 700 * t) * (0.5 + 0.5 * sin(tau * 3 * t)))
	return x


def forklift_drive():
	rng = random.Random(107); total = n(1.0); fade = n(0.06)
	nz = lowpass(noise(rng, total + fade), 380)
	x = [sin(tau * 55 * i / RATE) * (0.7 + 0.3 * sin(tau * 11 * i / RATE)) + 0.4 * sin(tau * 110 * i / RATE) + 0.8 * nz[i] + 0.12 * sin(tau * 1100 * i / RATE) for i in range(total + fade)]
	return loopify(x, total, fade)


def forklift_reverse():
	total = n(1.6); x = [0.0] * total
	for k in range(2):
		start = n(0.8 * k); length = n(0.4)
		beep = [(sin(tau * 1000 * i / RATE) + 0.2 * sin(tau * 3000 * i / RATE)) * min(1, i / 80, (length - i) / 80) for i in range(length)]
		add_at(x, beep, start)
	return x


def pallet_jack():
	rng = random.Random(108); total = n(1.4); x = [0.0] * total
	for k in range(3):
		start = n(0.05 + 0.2 * k)
		sq = band(noise(rng, n(0.12)), 700, 2600)
		add_at(x, [v * (0.5 + 0.5 * sin(pi * i / len(sq))) for i, v in enumerate(sq)], start, 0.8)
	roll = lowpass(noise(rng, n(0.55)), 600)
	add_at(x, [v * min(1, i / 2000, (len(roll) - i) / 4000) for i, v in enumerate(roll)], n(0.7), 1.1)
	add_at(x, [sin(tau * 180 * i / RATE) * exp(-30 * i / RATE) for i in range(n(0.1))], n(1.3), 0.8)
	return fade_edges(x)


def truck_arrive():
	rng = random.Random(109); total = n(2.0); x = [0.0] * total
	nz = lowpass(noise(rng, total), 300)
	for i in range(total):
		t = i / total
		f = 38 + 14 * (1 - t)
		eng = sin(tau * f * i / RATE) + 0.5 * sin(tau * 2 * f * i / RATE) * (0.7 + 0.3 * sin(tau * 9 * i / RATE))
		gain = min(1.0, t * 4) * (1.0 - t ** 2)
		x[i] = (0.7 * eng + 0.9 * nz[i]) * gain
	return fade_edges(x)


def air_brake():
	rng = random.Random(110); total = n(1.1)
	nz = band(noise(rng, total), 1800, 8000)
	x = [v * min(1, i / 120) * exp(-4.5 * i / RATE) for i, v in enumerate(nz)]
	add_at(x, [sin(tau * 85 * i / RATE) * exp(-25 * i / RATE) for i in range(n(0.15))], 0, 0.9)
	return fade_edges(x)


def dock_door():
	rng = random.Random(111); total = n(2.0)
	nz = band(noise(rng, total), 200, 3000)
	x = []
	for i, v in enumerate(nz):
		slat = 0.5 + 0.5 * sin(tau * 17 * i / RATE)
		ramp = min(1, i / 2000, (total - i) / 6000)
		x.append(v * (0.4 + 0.6 * slat) * ramp + 0.2 * sin(tau * 90 * i / RATE) * ramp)
	add_at(x, [sin(tau * 120 * i / RATE) * exp(-22 * i / RATE) for i in range(n(0.2))], total - n(0.25), 0.9)
	return fade_edges(x)


def crane_hum():
	rng = random.Random(112); total = n(1.0); fade = n(0.06)
	nz = band(noise(rng, total + fade), 150, 700)
	x = [sin(tau * 120 * i / RATE) * 0.6 + 0.3 * sin(tau * 240 * i / RATE) + 0.15 * sin(tau * 480 * i / RATE) * (0.5 + 0.5 * sin(tau * 2 * i / RATE)) + 0.5 * nz[i] for i in range(total + fade)]
	return loopify(x, total, fade)


def crane_clank():
	rng = random.Random(113); total = n(0.9); x = [0.0] * total
	for f, g, d in ((520, 1.0, 14), (1170, 0.6, 22), (2210, 0.3, 40)):
		add_at(x, [sin(tau * f * i / RATE) * exp(-d * i / RATE) for i in range(total)], 0, g)
	add_at(x, [v * e for v, e in zip(noise(rng, n(0.03)), env_decay(n(0.03), 150))], 0, 0.7)
	add_at(x, [sin(tau * 640 * i / RATE) * exp(-20 * i / RATE) for i in range(n(0.4))], n(0.2), 0.4)
	return fade_edges(x)


def rack_clunk():
	rng = random.Random(114); total = n(0.7); x = [0.0] * total
	add_at(x, [sin(tau * (90 - 30 * i / n(0.25)) * i / RATE) * exp(-14 * i / RATE) for i in range(n(0.4))], 0, 1.0)
	add_at(x, [v * e for v, e in zip(band(noise(rng, n(0.08)), 300, 2400), env_decay(n(0.08), 60))], 0, 0.8)
	add_at(x, [sin(tau * 740 * i / RATE) * exp(-30 * i / RATE) for i in range(n(0.2))], n(0.04), 0.25)
	return fade_edges(x)


def tape():
	rng = random.Random(115); total = n(1.2)
	nz = band(noise(rng, total), 2500, 8500)
	x = []
	for i, v in enumerate(nz):
		rip = 0.5 + 0.5 * sin(tau * 60 * i / RATE + 3 * sin(tau * 7 * i / RATE))
		x.append(v * (0.3 + 0.7 * rip) * min(1, i / 400, (total - i) / 3000) * (1.0 - 0.4 * i / total))
	add_at(x, [v * e for v, e in zip(noise(rng, n(0.02)), env_decay(n(0.02), 180))], n(1.0), 0.6)
	return fade_edges(x)


RENDERERS = {
	"saw": saw, "press": press, "weld": weld, "grinder": grinder, "drill": drill, "bench": bench,
	"inspect": inspect, "hum": hum, "forklift_drive": forklift_drive, "forklift_reverse": forklift_reverse,
	"pallet_jack": pallet_jack, "truck_arrive": truck_arrive, "air_brake": air_brake, "dock_door": dock_door,
	"crane_hum": crane_hum, "crane_clank": crane_clank, "rack_clunk": rack_clunk, "tape": tape,
}


def write_wav(path, samples):
	peak = max(1e-9, max(abs(v) for v in samples))
	scale = PEAK / peak
	data = array("h", (int(max(-1, min(1, v * scale)) * 32767) for v in samples))
	if sys.byteorder == "big":
		data.byteswap()
	raw = data.tobytes()
	header = b"RIFF" + (36 + len(raw)).to_bytes(4, "little") + b"WAVEfmt " + (16).to_bytes(4, "little")
	header += (1).to_bytes(2, "little") + (1).to_bytes(2, "little") + RATE.to_bytes(4, "little")
	header += (RATE * 2).to_bytes(4, "little") + (2).to_bytes(2, "little") + (16).to_bytes(2, "little")
	header += b"data" + len(raw).to_bytes(4, "little")
	path.write_bytes(header + raw)


def main():
	out = Path(__file__).resolve().parent / "SFX"
	out.mkdir(exist_ok=True)
	total = 0
	for name, fn in RENDERERS.items():
		write_wav(out / f"{name}.wav", fn())
		total += (out / f"{name}.wav").stat().st_size
	print(f"{len(RENDERERS)} files, {total} bytes")


if __name__ == "__main__":
	main()
