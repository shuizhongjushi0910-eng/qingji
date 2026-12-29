// Exact 1:1 HiDPI Canvas visual choreography ported from Android:
// 1. SuccessCompletionView.java (1750ms Smoked Obsidian kinetic card-to-island checkmark + 10 diamond sparks + triple shockwaves + dual crystal sheen)
// 2. LedgerVisuals.SpendingCurveView (Apple-Stocks monotone Fritsch-Carlson cubic spline with interactive touch scrubbing)
// 3. LedgerVisuals.ProportionStripView (8px Apple-Storage horizontal jewel strip with glossy sheen)

const SPARKS = [
  [-152, 42, 520, 3.0, 0],
  [-118, 36, 545, 2.2, 2],
  [-76,  32, 515, 2.6, 1],
  [-38,  44, 505, 3.2, 0],
  [-10,  50, 530, 2.3, 2],
  [22,   46, 525, 3.0, 1],
  [58,   34, 555, 2.2, 0],
  [106,  34, 540, 2.4, 2],
  [142,  42, 520, 2.9, 1],
  [176,  48, 535, 2.3, 0]
];

const unit = (v) => Math.max(0, Math.min(1, v));
const smooth = (v) => v * v * (3 - 2 * v);
const lerp = (a, b, t) => a + (b - a) * t;

function cubicBezier(p1x, p1y, p2x, p2y) {
  return (x) => {
    const t0 = unit(x);
    let t = t0;
    for (let i = 0; i < 6; i++) {
      const mt = 1 - t;
      const bx = 3 * mt * mt * t * p1x + 3 * mt * t * t * p2x + t * t * t;
      const dx = 3 * mt * mt * p1x + 6 * mt * t * (p2x - p1x) + 3 * t * t * (1 - p2x);
      if (Math.abs(dx) < 1e-5) break;
      t = unit(t - (bx - t0) / dx);
    }
    const mt = 1 - t;
    return 3 * mt * mt * t * p1y + 3 * mt * t * t * p2y + t * t * t;
  };
}

const morphEase = cubicBezier(0.20, 0.92, 0.22, 1.0);
const strokeEase = cubicBezier(0.14, 0.96, 0.24, 1.0);

function roundRectPath(ctx, x, y, w, h, r) {
  const cr = Math.max(0, Math.min(r, w / 2, h / 2));
  ctx.beginPath();
  ctx.moveTo(x + cr, y);
  ctx.arcTo(x + w, y, x + w, y + h, cr);
  ctx.arcTo(x + w, y + h, x, y + h, cr);
  ctx.arcTo(x, y + h, x, y, cr);
  ctx.arcTo(x, y, x + w, y, cr);
  ctx.closePath();
}

function drawDiamondStar(ctx, sx, sy, size, rotDeg, color, alpha) {
  if (alpha <= 0.004 || size <= 0.2) return;
  ctx.save();
  ctx.translate(sx, sy);
  ctx.rotate((rotDeg * Math.PI) / 180);
  ctx.fillStyle = color;
  ctx.globalAlpha = unit(alpha);
  ctx.beginPath();
  ctx.moveTo(0, -size * 1.5);
  ctx.lineTo(size * 0.28, -size * 0.28);
  ctx.lineTo(size * 1.5, 0);
  ctx.lineTo(size * 0.28, size * 0.28);
  ctx.lineTo(0, size * 1.5);
  ctx.lineTo(-size * 0.28, size * 0.28);
  ctx.lineTo(-size * 1.5, 0);
  ctx.lineTo(-size * 0.28, -size * 0.28);
  ctx.closePath();
  ctx.fill();
  ctx.restore();
}

export function playSuccessIsland(originRect, onSettled, onFinished) {
  const DURATION = 1750;
  const host = document.createElement('canvas');
  host.style.cssText = 'position:fixed;inset:0;width:100vw;height:100dvh;z-index:300;pointer-events:none;';
  document.body.appendChild(host);
  const ctx = host.getContext('2d');
  const dpr = Math.min(window.devicePixelRatio || 1, 3);
  const vw = window.innerWidth;
  const vh = window.innerHeight;
  host.width = Math.round(vw * dpr);
  host.height = Math.round(vh * dpr);
  ctx.scale(dpr, dpr);

  const origin = originRect && originRect.width > 40 ? originRect : {
    left: Math.max(16, (vw - 360) / 2),
    top: Math.max(80, vh * 0.14),
    right: Math.min(vw - 16, (vw + 360) / 2),
    bottom: Math.max(80, vh * 0.14) + 280
  };
  const targetW = 152;
  const targetH = 88;
  const targetLeft = (vw - targetW) / 2;
  const safeTop = parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--safe-top')) || 16;
  const targetTop = safeTop + 14;

  const startTs = performance.now();
  let settledSent = false;

  function drawFrame(now) {
    const elapsed = now - startTs;
    if (elapsed >= 520 && !settledSent) {
      settledSent = true;
      if (onSettled) onSettled();
    }
    ctx.clearRect(0, 0, vw, vh);
    const morph = morphEase(unit(elapsed / 520));
    const departure = smooth(unit((elapsed - 1450) / 300));
    const opacity = 1 - departure;
    if (opacity <= 0.002 || elapsed >= DURATION) {
      if (!settledSent && onSettled) onSettled();
      host.remove();
      if (onFinished) onFinished();
      return;
    }

    const left = lerp(origin.left, targetLeft, morph);
    const top = lerp(origin.top, targetTop, morph) - 4 * departure;
    const right = lerp(origin.right, targetLeft + targetW, morph);
    const bottom = lerp(origin.bottom, targetTop + targetH, morph) - 4 * departure;
    const bw = Math.max(4, right - left);
    const bh = Math.max(4, bottom - top);
    const radius = lerp(28, targetH * 0.5, morph);
    const cx = left + bw / 2;
    const cy = top + bh / 2;

    // 1. Pure-black smoked obsidian pill core + soft drop shadow
    ctx.save();
    ctx.globalAlpha = opacity;
    ctx.shadowColor = 'rgba(0,0,0,0.46)';
    ctx.shadowBlur = 28;
    ctx.shadowOffsetY = 12;
    const baseGrad = ctx.createLinearGradient(0, top, 0, top + bh);
    baseGrad.addColorStop(0, 'rgb(18,19,22)');
    baseGrad.addColorStop(0.46, 'rgb(6,6,8)');
    baseGrad.addColorStop(1, 'rgb(2,2,3)');
    roundRectPath(ctx, left, top, bw, bh, radius);
    ctx.fillStyle = baseGrad;
    ctx.fill();
    ctx.restore();

    // 2. Clipped internal optical VFX
    ctx.save();
    roundRectPath(ctx, left, top, bw, bh, radius);
    ctx.clip();

    // 2a. Seamless top meniscus sheen
    const domeH = Math.max(1, bh * 0.42);
    const domeGrad = ctx.createLinearGradient(0, top, 0, top + domeH);
    domeGrad.addColorStop(0, `rgba(255,255,255,${0.12 * opacity})`);
    domeGrad.addColorStop(0.42, `rgba(255,255,255,${0.028 * opacity})`);
    domeGrad.addColorStop(0.9, 'rgba(255,255,255,0)');
    ctx.fillStyle = domeGrad;
    ctx.fillRect(left, top, bw, domeH);

    // 2b. Breathing neutral platinum luminance core
    const reveal = smooth(unit((elapsed - 280) / 220));
    if (reveal > 0) {
      const pulse = 1 + 0.05 * Math.sin((elapsed - 500) * 0.0065);
      const rx = Math.max(2, bw * 0.42 * pulse);
      const auraGrad = ctx.createRadialGradient(cx, cy, 0, cx, cy, rx);
      auraGrad.addColorStop(0, `rgba(255,255,255,${0.14 * reveal * opacity})`);
      auraGrad.addColorStop(0.52, `rgba(214,220,228,${0.04 * reveal * opacity})`);
      auraGrad.addColorStop(1, 'rgba(255,255,255,0)');
      ctx.fillStyle = auraGrad;
      ctx.fillRect(left, top, bw, bh);
    }

    // 2c. Triple liquid-mercury shockwave ripples
    const waves = [
      [470, 560, 14, 74, 'rgb(218,224,234)', 1.5, 0.46],
      [580, 600, 16, 78, 'rgb(196,204,216)', 1.0, 0.34],
      [610, 480, 10, 76, '#ffffff', 1.9, 0.66]
    ];
    for (const [dly, dur, sR, eR, col, sw, opMul] of waves) {
      const p = unit((elapsed - dly) / dur);
      if (p <= 0 || p >= 1) continue;
      const eased = 1 - (1 - p) * (1 - p);
      const r = lerp(sR, eR, eased);
      const a = (1 - p) * (1 - p) * 0.65 * opacity * opMul;
      ctx.save();
      ctx.strokeStyle = col;
      ctx.globalAlpha = unit(a);
      ctx.lineWidth = Math.max(0.6, sw * (1 - 0.55 * p));
      ctx.beginPath();
      ctx.arc(cx, cy, r, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }

    // 2d. Rotating platinum-titanium orbital ring + comet bead
    const ringDraw = strokeEase(unit((elapsed - 310) / 410));
    if (ringDraw > 0) {
      const ringPop = 1 + 0.07 * Math.sin(Math.PI * unit((elapsed - 540) / 260));
      const ringR = 25.5 * ringPop;
      const startDeg = -115 + (elapsed - 310) * 0.11;
      const sweepDeg = 360 * ringDraw;
      const sRad = (startDeg * Math.PI) / 180;
      const eRad = ((startDeg + sweepDeg) * Math.PI) / 180;

      ctx.save();
      ctx.lineCap = 'round';
      ctx.strokeStyle = 'rgb(225,230,238)';
      ctx.globalAlpha = 0.12 * ringDraw * opacity;
      ctx.lineWidth = 6.2;
      ctx.beginPath();
      ctx.arc(cx, cy, ringR, sRad, eRad);
      ctx.stroke();

      const ringGrad = ctx.createLinearGradient(cx - ringR, cy - ringR, cx + ringR, cy + ringR);
      ringGrad.addColorStop(0, '#ffffff');
      ringGrad.addColorStop(0.5, 'rgb(164,172,184)');
      ringGrad.addColorStop(1, '#ffffff');
      ctx.strokeStyle = ringGrad;
      ctx.globalAlpha = 0.96 * opacity;
      ctx.lineWidth = 2.35;
      ctx.beginPath();
      ctx.arc(cx, cy, ringR, sRad, eRad);
      ctx.stroke();

      if (ringDraw > 0.04 && ringDraw < 0.99) {
        const bx = cx + Math.cos(eRad) * ringR;
        const by = cy + Math.sin(eRad) * ringR;
        ctx.fillStyle = '#ffffff';
        ctx.globalAlpha = 0.36 * opacity;
        ctx.beginPath();
        ctx.arc(bx, by, 5.2, 0, Math.PI * 2);
        ctx.fill();
        drawDiamondStar(ctx, bx, by, 3.6, 15 + elapsed * 0.2, '#ffffff', opacity);
      }
      ctx.restore();
    }

    // 2e. 10 diamond-silver 4-point lens glints
    for (let i = 0; i < SPARKS.length; i++) {
      const [ang, travel, delay, sz, tier] = SPARKS[i];
      const p = unit((elapsed - delay) / 740);
      if (p <= 0 || p >= 1) continue;
      const eased = 1 - Math.pow(1 - p, 3);
      const rad = (ang * Math.PI) / 180;
      const dist = 21 + travel * eased;
      const sx = cx + Math.cos(rad) * dist;
      const sy = cy + Math.sin(rad) * dist;
      const alpha = Math.sin(Math.PI * Math.pow(p, 0.65)) * opacity * (i % 2 === 0 ? 0.88 : 0.66);
      const size = sz * (1.22 - 0.60 * p) * (i % 2 === 0 ? 1.05 : 0.72);
      const col = tier === 0 ? '#ffffff' : tier === 1 ? 'rgb(220,226,236)' : 'rgb(184,192,204)';
      drawDiamondStar(ctx, sx, sy, size, (i % 2 === 0 ? 1 : -1) * (i * 14 + p * 36), col, alpha);
    }

    // 2f. Kinetic pure-white checkmark + live stylus spark + lock-in star flare
    const checkP = strokeEase(unit((elapsed - 390) / 340));
    if (checkP > 0) {
      const impactPop = 1 + 0.12 * Math.sin(Math.PI * unit((elapsed - 640) / 240));
      const sc = (0.90 + 0.10 * checkP) * impactPop;
      const p0 = [cx - 12.2 * sc, cy + 1.0 * sc];
      const p1 = [cx - 3.2 * sc, cy + 10.2 * sc];
      const p2 = [cx + 13.8 * sc, cy - 9.2 * sc];
      const l1 = Math.hypot(p1[0] - p0[0], p1[1] - p0[1]);
      const l2 = Math.hypot(p2[0] - p1[0], p2[1] - p1[1]);
      const segLen = (l1 + l2) * checkP;

      let tipX, tipY;
      const traceCheck = () => {
        ctx.beginPath();
        ctx.moveTo(p0[0], p0[1]);
        if (segLen <= l1) {
          const r = segLen / l1;
          tipX = lerp(p0[0], p1[0], r);
          tipY = lerp(p0[1], p1[1], r);
          ctx.lineTo(tipX, tipY);
        } else {
          ctx.lineTo(p1[0], p1[1]);
          const r = (segLen - l1) / l2;
          tipX = lerp(p1[0], p2[0], r);
          tipY = lerp(p1[1], p2[1], r);
          ctx.lineTo(tipX, tipY);
        }
      };

      ctx.save();
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      traceCheck();
      ctx.strokeStyle = 'rgb(235,240,248)';
      ctx.globalAlpha = 0.23 * opacity;
      ctx.lineWidth = 10.6;
      ctx.stroke();

      traceCheck();
      ctx.strokeStyle = 'rgb(222,228,236)';
      ctx.globalAlpha = 0.48 * opacity;
      ctx.lineWidth = 5.4;
      ctx.stroke();

      traceCheck();
      ctx.strokeStyle = '#ffffff';
      ctx.globalAlpha = opacity;
      ctx.lineWidth = 3.15;
      ctx.stroke();

      if (checkP > 0.03 && checkP < 0.99) {
        ctx.fillStyle = '#ffffff';
        ctx.globalAlpha = 0.42 * opacity;
        ctx.beginPath();
        ctx.arc(tipX, tipY, 5.6, 0, Math.PI * 2);
        ctx.fill();
        drawDiamondStar(ctx, tipX, tipY, 4.0, elapsed * 0.35, '#ffffff', opacity);
      }

      const flareP = unit((elapsed - 640) / 280);
      if (flareP > 0 && flareP < 1) {
        const fA = Math.sin(Math.PI * flareP) * opacity * 0.94;
        const fS = 4.2 + 3.8 * (1 - flareP);
        drawDiamondStar(ctx, p2[0], p2[1], fS, flareP * 28, '#ffffff', fA);
      }
      ctx.restore();
    }

    // 2g. Dual-beam diagonal crystal specular sweep
    const drawSheen = (p, beamW, peakOp) => {
      if (p <= 0 || p >= 1) return;
      const travel = bw + beamW * 3;
      const bx = left - beamW * 1.5 + travel * smooth(p);
      ctx.save();
      ctx.translate(bx, cy);
      ctx.rotate((22 * Math.PI) / 180);
      const sg = ctx.createLinearGradient(-beamW, 0, beamW, 0);
      const a = Math.sin(Math.PI * p) * peakOp * opacity;
      sg.addColorStop(0, 'rgba(255,255,255,0)');
      sg.addColorStop(0.5, `rgba(255,255,255,${a})`);
      sg.addColorStop(1, 'rgba(255,255,255,0)');
      ctx.fillStyle = sg;
      ctx.fillRect(-beamW, -bh, beamW * 2, bh * 2);
      ctx.restore();
    };
    drawSheen(unit((elapsed - 680) / 480), 38, 0.44);
    drawSheen(unit((elapsed - 790) / 460), 11, 0.34);

    // 2h. Inner pearl optical edge highlight
    const lockRes = Math.sin(Math.PI * unit((elapsed - 620) / 340));
    roundRectPath(ctx, left + 2, top + 2, bw - 4, bh - 4, Math.max(1, radius - 2));
    ctx.strokeStyle = `rgba(255,255,255,${(0.22 + 0.36 * lockRes) * opacity})`;
    ctx.lineWidth = 0.85;
    ctx.stroke();
    ctx.restore();

    // 3. Outer rotating platinum-white specular rim
    ctx.save();
    const ang = ((-40 + elapsed * 0.30) * Math.PI) / 180;
    const rg = ctx.createLinearGradient(
      cx + Math.cos(ang) * bw * 0.6, cy + Math.sin(ang) * bh * 0.6,
      cx - Math.cos(ang) * bw * 0.6, cy - Math.sin(ang) * bh * 0.6
    );
    rg.addColorStop(0, `rgba(255,255,255,${0.92 * opacity})`);
    rg.addColorStop(0.45, `rgba(150,158,170,${0.48 * opacity})`);
    rg.addColorStop(1, `rgba(240,244,250,${0.86 * opacity})`);
    roundRectPath(ctx, left + 0.9, top + 0.9, bw - 1.8, bh - 1.8, Math.max(1, radius - 0.9));
    ctx.strokeStyle = rg;
    ctx.lineWidth = 1.55;
    ctx.stroke();
    ctx.restore();

    requestAnimationFrame(drawFrame);
  }
  requestAnimationFrame(drawFrame);
}

// 1:1 Port of LedgerVisuals.SpendingCurveView (Fritsch-Carlson monotone cubic Hermite spline)
export function mountSpendingCurve(canvas, { values, labels, fullLabels, defaultHighlight = -1, income = false }) {
  const ctx = canvas.getContext('2d');
  const n = values.length;
  let maxVal = 0;
  let peakIdx = -1;
  for (let i = 0; i < n; i++) {
    if (values[i] > maxVal) {
      maxVal = values[i];
      peakIdx = i;
    }
  }
  const hasData = maxVal > 0.004;
  let selectedIndex = -1;
  if (hasData) {
    selectedIndex = defaultHighlight >= 0 && defaultHighlight < n && values[defaultHighlight] > 0.004
      ? defaultHighlight : peakIdx;
  }
  let xs = [];

  const fmtCompact = (v) => {
    if (v >= 10000) return `¥${(v / 10000).toFixed(1)}w`;
    if (Math.abs(v - Math.round(v)) < 0.005) return `¥${Math.round(v)}`;
    return `¥${v.toFixed(2)}`;
  };

  function draw() {
    const rect = canvas.getBoundingClientRect();
    const w = Math.max(200, rect.width || 320);
    const h = Math.max(110, rect.height || 124);
    const dpr = Math.min(window.devicePixelRatio || 1, 3);
    if (canvas.width !== Math.round(w * dpr) || canvas.height !== Math.round(h * dpr)) {
      canvas.width = Math.round(w * dpr);
      canvas.height = Math.round(h * dpr);
    }
    ctx.save();
    ctx.scale(dpr, dpr);
    ctx.clearRect(0, 0, w, h);

    const padL = 12, padR = 12, topPad = 26, labelH = 19;
    const bottomY = h - labelH;
    const plotH = Math.max(12, bottomY - topPad);
    const plotW = Math.max(12, w - padL - padR);
    const lineColor = income ? 'rgb(108,242,174)' : 'rgb(112,238,176)';

    // Horizontal reference hairlines
    ctx.strokeStyle = 'rgba(255,255,255,0.095)';
    ctx.lineWidth = 0.75;
    for (const y of [topPad, topPad + plotH * 0.5, bottomY]) {
      ctx.beginPath();
      ctx.moveTo(padL, y);
      ctx.lineTo(w - padR, y);
      ctx.stroke();
    }

    xs = new Array(n);
    const ys = new Array(n);
    for (let i = 0; i < n; i++) {
      xs[i] = padL + plotW * (n > 1 ? i / (n - 1) : 0.5);
      const norm = hasData ? values[i] / maxVal : 0;
      ys[i] = bottomY - norm * plotH;
    }

    if (hasData && n >= 2) {
      const slopes = new Array(n - 1);
      const tangents = new Array(n);
      for (let i = 0; i < n - 1; i++) {
        slopes[i] = (ys[i + 1] - ys[i]) / Math.max(1e-3, xs[i + 1] - xs[i]);
      }
      tangents[0] = slopes[0];
      tangents[n - 1] = slopes[n - 2];
      for (let i = 1; i < n - 1; i++) {
        tangents[i] = slopes[i - 1] * slopes[i] <= 0 ? 0 : 0.5 * (slopes[i - 1] + slopes[i]);
      }
      for (let i = 0; i < n - 1; i++) {
        if (Math.abs(slopes[i]) < 1e-5) {
          tangents[i] = 0;
          tangents[i + 1] = 0;
        } else {
          const a = tangents[i] / slopes[i];
          const b = tangents[i + 1] / slopes[i];
          const mag = Math.hypot(a, b);
          if (mag > 3) {
            const s = 3 / mag;
            tangents[i] = s * a * slopes[i];
            tangents[i + 1] = s * b * slopes[i];
          }
        }
      }

      const clampY = (v) => Math.max(topPad, Math.min(bottomY, v));
      const traceSpline = () => {
        ctx.beginPath();
        ctx.moveTo(xs[0], ys[0]);
        for (let i = 0; i < n - 1; i++) {
          const dx = (xs[i + 1] - xs[i]) / 3;
          ctx.bezierCurveTo(
            xs[i] + dx, clampY(ys[i] + tangents[i] * dx),
            xs[i + 1] - dx, clampY(ys[i + 1] - tangents[i + 1] * dx),
            xs[i + 1], ys[i + 1]
          );
        }
      };

      // Area fill
      traceSpline();
      ctx.lineTo(xs[n - 1], bottomY);
      ctx.lineTo(xs[0], bottomY);
      ctx.closePath();
      const areaGrad = ctx.createLinearGradient(0, topPad, 0, bottomY);
      areaGrad.addColorStop(0, 'rgba(86,238,162,0.32)');
      areaGrad.addColorStop(0.55, 'rgba(48,198,128,0.09)');
      areaGrad.addColorStop(1, 'rgba(48,198,128,0)');
      ctx.fillStyle = areaGrad;
      ctx.fill();

      // Luminous glow + crisp curve
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      traceSpline();
      ctx.strokeStyle = 'rgba(96,238,168,0.22)';
      ctx.lineWidth = 6;
      ctx.stroke();

      traceSpline();
      ctx.strokeStyle = lineColor;
      ctx.lineWidth = 2.2;
      ctx.stroke();

      // Spotlight selected node + glass pill tooltip
      if (selectedIndex >= 0 && selectedIndex < n) {
        const sx = xs[selectedIndex];
        const sy = ys[selectedIndex];
        ctx.strokeStyle = 'rgba(122,235,178,0.34)';
        ctx.lineWidth = 1;
        ctx.beginPath();
        ctx.moveTo(sx, sy + 5);
        ctx.lineTo(sx, bottomY);
        ctx.stroke();

        ctx.fillStyle = 'rgba(112,238,176,0.26)';
        ctx.beginPath(); ctx.arc(sx, sy, 8.2, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = lineColor;
        ctx.beginPath(); ctx.arc(sx, sy, 4.0, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = '#ffffff';
        ctx.beginPath(); ctx.arc(sx, sy, 1.7, 0, Math.PI * 2); ctx.fill();

        const dayTag = (fullLabels && fullLabels[selectedIndex]) || '';
        const tip = dayTag ? `${dayTag} · ${fmtCompact(values[selectedIndex])}` : fmtCompact(values[selectedIndex]);
        ctx.font = '600 10.5px -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif';
        const pillW = ctx.measureText(tip).width + 14;
        const pillH = 19;
        const px = Math.max(padL + pillW / 2, Math.min(w - padR - pillW / 2, sx));
        const py = Math.max(1, Math.min(topPad - pillH - 4, sy - pillH - 10));
        roundRectPath(ctx, px - pillW / 2, py, pillW, pillH, pillH / 2);
        ctx.fillStyle = 'rgba(22,24,28,0.92)';
        ctx.fill();
        ctx.strokeStyle = income ? 'rgba(146,242,194,0.48)' : 'rgba(220,226,236,0.46)';
        ctx.lineWidth = 0.8;
        ctx.stroke();
        ctx.fillStyle = '#ffffff';
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(tip, px, py + pillH / 2 + 0.5);
      }
    } else {
      ctx.font = '500 11px -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif';
      ctx.fillStyle = 'rgba(206,212,220,0.52)';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText('记账后将自动绘制消费趋势曲线', w / 2, topPad + plotH * 0.52);
    }

    // X-axis labels
    ctx.font = '500 9.8px -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'alphabetic';
    for (let i = 0; i < n; i++) {
      if (!labels[i]) continue;
      ctx.fillStyle = hasData && i === selectedIndex ? '#ffffff' : 'rgba(204,210,218,0.56)';
      ctx.fillText(labels[i], xs[i], h - 3.5);
    }
    ctx.restore();
  }

  const pickAt = (clientX) => {
    if (!hasData || !xs.length) return;
    const rect = canvas.getBoundingClientRect();
    const tx = clientX - rect.left;
    let nearest = 0, best = Infinity;
    for (let i = 0; i < xs.length; i++) {
      const dist = Math.abs(tx - xs[i]);
      if (dist < best) { best = dist; nearest = i; }
    }
    if (nearest !== selectedIndex) {
      selectedIndex = nearest;
      draw();
    }
  };
  canvas.addEventListener('pointerdown', (e) => { pickAt(e.clientX); });
  canvas.addEventListener('pointermove', (e) => { if (e.buttons || e.pointerType === 'touch') pickAt(e.clientX); });
  draw();
  requestAnimationFrame(draw);
}

// 1:1 Port of LedgerVisuals.ProportionStripView
export function drawProportionStrip(canvas, slices, total) {
  const ctx = canvas.getContext('2d');
  const rect = canvas.getBoundingClientRect();
  const w = Math.max(120, rect.width || 300);
  const h = 8;
  const dpr = Math.min(window.devicePixelRatio || 1, 3);
  canvas.width = Math.round(w * dpr);
  canvas.height = Math.round(h * dpr);
  ctx.scale(dpr, dpr);
  const r = h / 2;
  roundRectPath(ctx, 0, 0, w, h, r);
  ctx.fillStyle = 'rgba(18,46,34,0.07)';
  ctx.fill();
  const active = slices.filter((s) => s.amount > 0.001);
  if (!active.length || total <= 0.001) return;

  ctx.save();
  roundRectPath(ctx, 0, 0, w, h, r);
  ctx.clip();
  const gap = 2.5;
  const usableW = Math.max(1, w - gap * (active.length - 1));
  let x = 0;
  active.forEach((s, idx) => {
    const segW = idx === active.length - 1 ? Math.max(2, w - x) : Math.max(4, (s.amount / total) * usableW);
    roundRectPath(ctx, x, 0, Math.min(w - x, segW), h, r * 0.55);
    ctx.fillStyle = s.color;
    ctx.fill();
    x += segW + gap;
  });
  const sheen = ctx.createLinearGradient(0, 0, 0, h * 0.55);
  sheen.addColorStop(0, 'rgba(255,255,255,0.28)');
  sheen.addColorStop(1, 'rgba(255,255,255,0)');
  ctx.fillStyle = sheen;
  ctx.fillRect(0, 0, w, h * 0.55);
  ctx.restore();
}
