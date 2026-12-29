// Exact 1:1 Web Audio API port of Android LedgerEarcon.java (44.1 kHz crystal-halo earcons)
const SAMPLE_RATE = 44100;
const KEYS = [659.255, 739.989, 830.609, 987.767, 1108.731];

let audioCtx = null;
const bufferCache = new Map();

function getAudioContext() {
  if (typeof window === 'undefined') return null;
  const Ctx = window.AudioContext || window.webkitAudioContext;
  if (!Ctx) return null;
  if (!audioCtx) audioCtx = new Ctx();
  if (audioCtx.state === 'suspended') {
    audioCtx.resume().catch(() => {});
  }
  return audioCtx;
}

function cosineAttack(t, attackTime) {
  if (t <= 0) return 0;
  if (t >= attackTime) return 1;
  return 0.5 * (1 - Math.cos((Math.PI * t) / attackTime));
}

function fmGlassVoice(t, freq, modRatio, modIndex, decay, attackTime) {
  if (t < 0) return 0;
  const attack = cosineAttack(t, attackTime);
  const env = Math.exp(-decay * t);
  const modEnv = Math.exp(-decay * 2.8 * t);
  const mod = modIndex * modEnv * Math.sin(2 * Math.PI * freq * modRatio * t);
  const carrier = Math.sin(2 * Math.PI * freq * t + mod);
  const harmonic2 = 0.20 * Math.sin(2 * Math.PI * freq * 2.0 * t) * Math.exp(-decay * 1.55 * t);
  return attack * (carrier * env + harmonic2);
}

function finalizeFloat(buf, gainScale, tailSeconds) {
  const count = buf.length;
  const fadeIn = 0.002 * SAMPLE_RATE;
  const tail = tailSeconds * SAMPLE_RATE;
  let sum = 0;
  for (let i = 0; i < count; i++) {
    const inEnv = i < fadeIn ? 0.5 * (1 - Math.cos((Math.PI * i) / fadeIn)) : 1;
    const rem = (count - 1 - i) / tail;
    const outEnv = rem >= 1 ? 1 : rem <= 0 ? 0 : 0.5 * (1 - Math.cos(Math.PI * rem));
    const v = Math.tanh(buf[i] * 0.92) * inEnv * outEnv;
    buf[i] = v;
    sum += v;
  }
  const dc = sum / count;
  let peak = 0;
  for (let i = 0; i < count; i++) {
    const v = i === 0 || i === count - 1 ? 0 : buf[i] - dc;
    buf[i] = v;
    const a = Math.abs(v);
    if (a > peak) peak = a;
  }
  const out = new Float32Array(count);
  const scale = peak > 1e-6 ? gainScale / peak : 0;
  for (let i = 1; i < count - 1; i++) {
    out[i] = Math.max(-0.92, Math.min(0.92, buf[i] * scale));
  }
  return out;
}

export function synthSelection(categoryIndex) {
  const idx = ((categoryIndex % KEYS.length) + KEYS.length) % KEYS.length;
  const freq = KEYS[idx];
  const count = Math.round(0.115 * SAMPLE_RATE);
  const buf = new Float64Array(count);
  for (let i = 0; i < count; i++) {
    const t = i / SAMPLE_RATE;
    const thump = 0.24 * Math.sin(2 * Math.PI * (220 * t - 38 * t * t)) * Math.exp(-190 * t);
    const fm = fmGlassVoice(t, freq, 2.0, 0.85, 29.0, 0.0025);
    const air = 0.14 * Math.sin(2 * Math.PI * freq * 2.0 * t) * Math.exp(-42 * t);
    buf[i] = thump + 0.82 * fm + air;
  }
  return finalizeFloat(buf, 0.24, 0.018);
}

export function synthTypeSwitch(income) {
  const count = Math.round(0.220 * SAMPLE_RATE);
  const buf = new Float64Array(count);
  const f1 = income ? 739.989 : 880.0;
  const f2 = income ? 1108.731 : 659.255;
  const split = 0.048;
  for (let i = 0; i < count; i++) {
    const t = i / SAMPLE_RATE;
    const v1 = 0.72 * fmGlassVoice(t, f1, 2.0, 1.05, 22.0, 0.0030);
    let v2 = 0;
    if (t >= split) {
      const t2 = t - split;
      v2 = 0.96 * fmGlassVoice(t2, f2, 2.756, 0.90, 17.0, 0.0030) +
        0.20 * Math.sin(2 * Math.PI * (f2 + 2.8) * t2) * Math.exp(-15.0 * t2);
    }
    buf[i] = v1 + v2;
  }
  return finalizeFloat(buf, 0.26, 0.024);
}

export function synthCompletion() {
  const count = Math.round(0.680 * SAMPLE_RATE);
  const buf = new Float64Array(count);
  for (let i = 0; i < count; i++) {
    const t = i / SAMPLE_RATE;
    let s = 0;
    if (t < 0.090) {
      const subA = cosineAttack(t, 0.0030);
      const subP = 2 * Math.PI * (58 * t + (90 / 34) * (1 - Math.exp(-34 * t)));
      s += 0.56 * subA * Math.sin(subP) * Math.exp(-36 * t);
    }
    s += 0.28 * fmGlassVoice(t - 0.003, 1318.510, 2.756, 1.65, 38.0, 0.0020);
    s += 0.62 * fmGlassVoice(t - 0.008, 659.255, 2.0, 0.95, 10.5, 0.0040);
    s += 0.80 * fmGlassVoice(t - 0.064, 987.767, 2.0, 1.10, 9.2, 0.0038);
    const tOct = t - 0.128;
    if (tOct >= 0) {
      s += 0.88 * fmGlassVoice(tOct, 1318.510, 2.0, 1.20, 6.8, 0.0042);
      s += 0.34 * cosineAttack(tOct, 0.010) * Math.sin(2 * Math.PI * 1322.110 * tOct) * Math.exp(-6.2 * tOct);
    }
    const tThird = t - 0.168;
    if (tThird >= 0) {
      s += 0.32 * cosineAttack(tThird, 0.008) * Math.sin(2 * Math.PI * 1661.219 * tThird) * Math.exp(-7.4 * tThird);
    }
    const tHalo = t - 0.198;
    if (tHalo >= 0) {
      s += 0.22 * cosineAttack(tHalo, 0.014) * Math.sin(2 * Math.PI * 1975.533 * tHalo) * Math.exp(-8.2 * tHalo);
    }
    buf[i] = s;
  }
  return finalizeFloat(buf, 0.42, 0.042);
}

function playCached(key, builder) {
  try {
    const ctx = getAudioContext();
    if (!ctx) return;
    let ab = bufferCache.get(key);
    if (!ab) {
      const samples = builder();
      ab = ctx.createBuffer(1, samples.length, SAMPLE_RATE);
      ab.copyToChannel(samples, 0);
      bufferCache.set(key, ab);
    }
    const src = ctx.createBufferSource();
    src.buffer = ab;
    src.connect(ctx.destination);
    src.start();
  } catch {
    // Audio failure never blocks ledger saves
  }
}

export function playSelection(index) {
  const idx = ((index % KEYS.length) + KEYS.length) % KEYS.length;
  playCached(`sel_${idx}`, () => synthSelection(idx));
}

export function playTypeSwitch(income) {
  playCached(income ? 'sw_inc' : 'sw_exp', () => synthTypeSwitch(income));
}

export function playCompletion() {
  playCached('complete', synthCompletion);
}
