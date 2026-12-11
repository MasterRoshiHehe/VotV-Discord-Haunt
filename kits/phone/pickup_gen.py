# Generates phone_pickup.wav: an old desk-phone handset lift (plastic clunk + cradle switch click + faint line hiss).
# Pure synthesis (no samples), so nothing to credit. Usage: python pickup_gen.py <out.wav>
import math, random, struct, sys, wave
random.seed(7)
SR = 44100
N = int(SR * 0.65)
out = [0.0] * N
def add(start_s, f):
    i0 = int(start_s * SR)
    for i in range(i0, N):
        v = f((i - i0) / SR)
        if v is None: break
        out[i] += v
def tick(freq, amp, decay):
    def f(t):
        if t > 0.03: return None
        return amp * math.sin(2 * math.pi * freq * t) * math.exp(-t / decay)
    return f
add(0.000, tick(3200, 0.35, 0.0025))
add(0.012, tick(2400, 0.25, 0.003))
lp = 0.0
def clunk(t):
    global lp
    if t > 0.18: return None
    n = random.uniform(-1, 1)
    lp += 0.18 * (n - lp)
    body = lp * 1.6 * math.exp(-t / 0.035)
    thump = 0.55 * math.sin(2 * math.pi * (140 - 200 * t) * t) * math.exp(-t / 0.05)
    knock = 0.25 * math.sin(2 * math.pi * 620 * t) * math.exp(-t / 0.02)
    return body + thump + knock
add(0.035, clunk)
add(0.16, tick(1800, 0.12, 0.004))
def hiss(t):
    if t > 0.45: return None
    env = min(1, t / 0.05) * math.exp(-t / 0.25)
    return 0.035 * random.uniform(-1, 1) * env
add(0.18, hiss)
peak = max(abs(x) for x in out) or 1
w = wave.open(sys.argv[1], 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
w.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, x / peak * 0.85)) * 32767)) for x in out)); w.close()
print("wrote", sys.argv[1], round(N / SR, 2), "s")
