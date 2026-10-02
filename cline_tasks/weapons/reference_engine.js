// Vortex weapons: reference attack engine (JavaScript, from Vortex_Armory.html).
// Task 10 Part B ports this to GDScript. It shows, for every rig "kind", WHEN each
// effect sheet plays, WHERE it is drawn (anchor/rotation), how projectiles move,
// when damage happens, and how minions and whips behave.
// Coordinates are game pixels. HAND = the player's hand. DC = target centre.
// rig fields: see data/weapons_catalog.json -> items[].rig
// sprites: items[].sprites[key] = {file, w, h, frames, fps, loop}

const PERIOD = 2.0, W = 208, H = 96, GROUND = 80;
const PLAYER = { x: 46, y: GROUND }, HAND = { x: 53, y: GROUND - 13 };
const DUMMY = { x: 166, y: GROUND }, DC = { x: 166, y: GROUND - 14 };
const IMG = {};
let speed = 1, playing = true;
const load = src => new Promise(r => { const i = new Image(); i.onload = () => r(i); i.onerror = () => r(i); i.src = src; });

const DIGITS = { '0':'111101101101111','1':'010110010010111','2':'111001111100111','3':'111001111001111','4':'101101111001001',
  '5':'111100111001111','6':'111100111101111','7':'111001010010010','8':'111101111101111','9':'111101111001111' };
function drawNumber(ctx, n, x, y, col) {
  const s = String(n); let cx = Math.round(x - s.length * 2);
  for (const ch of s) { const b = DIGITS[ch];
    for (let i = 0; i < 15; i++) if (b[i] === '1') { const px = cx + i % 3, py = Math.round(y) + Math.floor(i / 3);
      ctx.fillStyle = '#07070f'; ctx.fillRect(px + 1, py + 1, 1, 1); ctx.fillStyle = col; ctx.fillRect(px, py, 1, 1); }
    cx += 4; }
}
function drawFrame(ctx, w, key, frame, x, y, o = {}) {
  const sp = w.sprites[key]; if (!sp) return; const img = IMG[w.id + ':' + key]; if (!img) return;
  let f = Math.floor(frame);
  if (sp.loop || o.loop) f = ((f % sp.n) + sp.n) % sp.n; else if (f < 0 || f >= sp.n) return;
  ctx.save(); ctx.translate(Math.round(x), Math.round(y));
  if (o.rot) ctx.rotate(o.rot);
  if (o.alpha !== undefined) ctx.globalAlpha = Math.max(0, Math.min(1, o.alpha));
  const dw = o.dw || sp.w * (o.s || 1), dh = o.dh || sp.h * (o.s || 1);
  const ax = o.ax !== undefined ? o.ax : dw / 2, ay = o.ay !== undefined ? o.ay : dh / 2;
  ctx.drawImage(img, f * sp.w, 0, sp.w, sp.h, -ax, -ay, dw, dh);
  ctx.restore();
}
function drawPlayer(ctx) {
  const x = PLAYER.x, y = PLAYER.y, r = (c, a, b, w, h) => { ctx.fillStyle = c; ctx.fillRect(x + a, y + b, w, h); };
  r('#07070f', -6, -27, 13, 27); r('#2a2440', -5, -6, 4, 6); r('#2a2440', 1, -6, 4, 6);
  r('#3a3460', -5, -14, 10, 9); r('#5a4a8a', -5, -14, 10, 2); r('#c8a070', -4, -23, 8, 8);
  r('#4a2a1a', -5, -26, 10, 4); r('#4a2a1a', -5, -22, 2, 3); r('#07070f', 1, -20, 1, 2); r('#d2ad62', -5, -8, 10, 1);
}
function backdrop(ctx) {
  ctx.fillStyle = '#07070f'; ctx.fillRect(0, 0, W, H);
  for (let y = 0; y < GROUND; y += 2) { ctx.fillStyle = `rgba(60,48,110,${0.05 + 0.10 * (y / GROUND)})`; ctx.fillRect(0, y, W, 2); }
  ctx.fillStyle = 'rgba(139,92,246,0.06)'; for (let i = 0; i < 9; i++) ctx.fillRect((i * 37) % W, 10 + (i * 23) % 60, 2, 2);
  const names = ['stone', 'dark_stone', 'stone', 'cave_gravel'];
  for (let i = 0; i < W / 16; i++) { const im = IMG['tile_' + names[(i * 3) % 4] + ['', '_v1', '_v2'][(i * 7) % 3]]; if (im) ctx.drawImage(im, i * 16, GROUND); }
}

function makeScene(w, canvas) {
  const ctx = canvas.getContext('2d'); ctx.imageSmoothingEnabled = false;
  const rig = w.rig, sp = w.sprites, icon = IMG[w.id + ':icon'];
  let fx = [], projs = [], nums = [], hitT = -9, cycle = -1, t = 0;
  const fired = new Set();
  const addFx = (key, x, y, o = {}) => { if (sp[key]) fx.push({ key, x, y, t: 0, o }); };
  function hit(mult = 1, x = DC.x, y = DC.y) {
    hitT = 0; addFx('hit_fx', x - 2 + Math.random() * 6 - 3, y + Math.random() * 6 - 3);
    nums.push({ v: Math.max(1, Math.round(w.damage * mult + Math.random() * 6 - 3)), x: DC.x + 4 + Math.random() * 6 - 3, y: DC.y - 16, t: 0 });
  }
  function muzzleAt(rot, m = rig.muzzle || [24, 8]) {
    const g = rig.grip, dx = m[0] - g[0], dy = m[1] - g[1];
    return { x: HAND.x + dx * Math.cos(rot) - dy * Math.sin(rot), y: HAND.y + dx * Math.sin(rot) + dy * Math.cos(rot) };
  }
  function shoot(from, key, spd, ex = {}) {
    const to = ex.to || { x: DC.x - 4, y: DC.y };
    const dist = Math.hypot(to.x - from.x, to.y - from.y);
    projs.push(Object.assign({ key, x0: from.x, y0: from.y, x1: to.x, y1: to.y, t: 0, dur: dist / spd, trailT: 0 }, ex));
  }
  function reset() { fx = []; projs = []; nums = []; hitT = -9; cycle = -1; fired.clear(); t = 0; }

  function step(dt) {
    t += dt;
    const c = Math.floor(t / PERIOD), lt = t - c * PERIOD;
    if (c !== cycle) { cycle = c; fired.clear(); }
    const once = (k, at) => { if (lt >= at && !fired.has(k)) { fired.add(k); return true; } return false; };
    backdrop(ctx);
    hitT += dt;
    const wob = hitT >= 0 && hitT < 0.3 ? Math.sin(hitT * 40) * (0.3 - hitT) * 0.5 : 0;
    ctx.save(); ctx.translate(DUMMY.x, DUMMY.y); ctx.rotate(wob);
    if (IMG.dummy) { ctx.drawImage(IMG.dummy, -16, -32);
      if (hitT >= 0 && hitT < 0.08) { ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = 0.5; ctx.drawImage(IMG.dummy, -16, -32); } }
    ctx.restore();
    drawPlayer(ctx);

    const k = rig.kind;
    let rot = (rig.rot || 0) + 0.15, off = 0, showIcon = true;
    if (k === 'swing' || k === 'slam') {
      const swings = rig.double ? [0.12, 0.62] : [0.12];
      rot = 0.45;
      for (const [si, s0] of swings.entries()) {
        const d = rig.dur, p = (lt - s0) / d;
        if (p >= 0 && p < 1) { const e = 1 - Math.pow(1 - p, 2.2); rot = -2.0 + 2.7 * e; drawFrame(ctx, w, 'swing_fx', p * sp.swing_fx.n, HAND.x, HAND.y, { s: rig.big ? 1.15 : 1 }); }
        else if (p >= 1 && p < 1.5) rot = 0.7 - (p - 1) * 0.5;
        if (once('h' + si, s0 + d * 0.7)) {
          if (k === 'slam') addFx('slam_fx', HAND.x + 40, GROUND - 18);
          if (rig.proj) shoot({ x: HAND.x + 14, y: HAND.y - 4 }, 'projectile', rig.speed); else if (k !== 'slam') hit();
        }
      }
      if (k === 'slam' && once('h2', 0.12 + rig.dur * 0.7 + 0.15)) hit();
    } else if (k === 'thrust') {
      const n = rig.hits || 1, gap = n > 1 ? (rig.short ? 0.3 : 0.5) : 0, d = rig.short ? 0.15 : 0.22;
      const reach = rig.long ? 14 : (rig.short ? 6 : 9);
      for (let i = 0; i < n; i++) {
        const s0 = 0.15 + i * gap, p = (lt - s0) / d;
        if (p > 0 && p < 1) { off = Math.sin(p * Math.PI) * reach;
          drawFrame(ctx, w, 'thrust_fx', p * sp.thrust_fx.n, HAND.x + 10 + off + (rig.long ? 8 : 0), HAND.y - 10, { ax: 0, ay: sp.thrust_fx.h / 2 }); }
        if (once('t' + i, s0 + d * 0.45)) hit();
      }
    } else if (k === 'throw') {
      const n = rig.count || 1;
      rot = -0.2;
      for (let i = 0; i < n; i++) {
        const at = 0.2 + i * 0.3;
        if (once('th' + i, at)) shoot({ x: HAND.x + 4, y: HAND.y - 6 }, 'ICON', rig.speed, { spin: true, ret: rig.ret, trailEvery: 0.05 });
      }
      if (projs.some(p => p.key === 'ICON') && rig.ret) showIcon = false;
    } else if (k === 'shoot' || k === 'cast') {
      rot = (rig.rot || 0) + (k === 'cast' ? -0.15 : 0);
      for (const [i, at] of rig.shots.entries()) {
        const since = lt - at;
        if (rig.kick && since >= 0 && since < 0.1) { rot -= rig.kick * (1 - since / 0.1); off -= 2 * (1 - since / 0.1); }
        if (once('s' + i, at)) {
          const m = muzzleAt(rot);
          if (k === 'cast') addFx('cast_fx', m.x, m.y);
          if (sp.muzzle_fx) addFx('muzzle_fx', m.x, m.y, { ax: 1, ay: sp.muzzle_fx.h / 2, rot: Math.atan2(DC.y - m.y, DC.x - m.x) });
          const nS = rig.spread || 1;
          for (let j = 0; j < nS; j++) {
            const dy = nS > 1 ? (j - (nS - 1) / 2) * (k === 'cast' ? 22 : 8) : 0;
            shoot(m, 'projectile', rig.speed * (nS > 1 && k === 'shoot' ? 0.9 + Math.random() * 0.2 : 1),
              { to: { x: DC.x - 4, y: DC.y + dy }, arc: rig.arc || 0, home: rig.home ? (i - 1) * 16 : 0, trailEvery: rig.trail || 0, exhaust: rig.exhaust, quiet: j > 0 && nS > 3 });
          }
        }
      }
    } else if (k === 'beam') {
      rot = -0.1; const m = muzzleAt(rot);
      if (once('cast', 0.1)) addFx('cast_fx', m.x, m.y);
      if (lt > 0.2 && lt < 1.0) {
        const dx = DC.x - m.x, dy = DC.y - m.y;
        drawFrame(ctx, w, 'beam_fx', lt * 20, m.x, m.y, { rot: Math.atan2(dy, dx), dw: Math.hypot(dx, dy), dh: sp.beam_fx.h, ax: 0, ay: sp.beam_fx.h / 2 });
        if (Math.floor(lt * 7) !== Math.floor((lt - dt) * 7)) hit(0.5);
      }
    } else if (k === 'nova') {
      rot = 0; const m = muzzleAt(rot);
      if (once('cast', 0.15)) addFx('cast_fx', m.x, m.y);
      const p = (lt - 0.25) / 0.7;
      if (p > 0 && p < 1) { const s = 0.12 + p * 2.15; drawFrame(ctx, w, 'nova_fx', lt * 14, PLAYER.x, PLAYER.y - 13, { s, alpha: 1.25 - p }); }
      if (once('nh', 0.25 + 0.7 * 0.78)) hit();
    } else if (k === 'meteor') {
      rot = -0.3; const m = muzzleAt(rot);
      if (once('cast', 0.1)) addFx('cast_fx', m.x, m.y);
      if (once('fall', 0.25)) shoot({ x: DC.x - 70, y: -20 }, 'projectile', 200, { to: { x: DC.x - 2, y: DC.y }, boom: true });
    } else if (k === 'rain') {
      rot = 0; const m = muzzleAt(rot);
      if (once('cast', 0.1)) addFx('cast_fx', m.x, m.y - 6);
      for (let i = 0; i < 6; i++) if (once('r' + i, 0.25 + i * 0.13)) {
        const x = DC.x - 14 + ((i * 11) % 28); shoot({ x: x - 10, y: -10 }, 'projectile', 240, { to: { x, y: DC.y + 2 } });
      }
    } else if (k === 'erupt') {
      rot = 0; const m = muzzleAt(rot);
      if (once('cast', 0.1)) addFx('cast_fx', m.x, m.y);
      if (once('er', 0.3)) addFx('erupt_fx', DUMMY.x, GROUND + 2, { ay: sp.erupt_fx.h, ax: sp.erupt_fx.w / 2 });
      if (once('eh', 0.42)) hit();
    } else if (k === 'cloud') {
      rot = 0; const m = muzzleAt(rot);
      if (once('cast', 0.1)) addFx('cast_fx', m.x, m.y);
      if (once('cl', 0.25)) addFx('cloud_fx', DC.x, DC.y - 2, { s: 1.0 });
      for (let i = 0; i < 4; i++) if (once('ch' + i, 0.45 + i * 0.22)) hit(0.6);
    } else if (k === 'radial') {
      rot = 0; const m = muzzleAt(rot);
      if (once('cast', 0.15)) {
        addFx('cast_fx', m.x, m.y);
        for (let i = 0; i < 8; i++) { const a = i / 8 * Math.PI * 2;
          if (i === 0) shoot(m, 'projectile', 200);
          else shoot(m, 'projectile', 200, { to: { x: m.x + Math.cos(a) * 60, y: m.y + Math.sin(a) * 60 }, quiet: true, fade: true }); }
      }
    } else if (k === 'summon') { rot = -0.1; summonStep(lt, once); }
    else if (k === 'whip') { showIcon = false; whipStep(lt, once); }

    if (icon && showIcon) {
      ctx.save();
      if (rig.hang) { ctx.translate(HAND.x + 2, HAND.y - 4); ctx.rotate(Math.sin(lt * 4) * 0.15); ctx.drawImage(icon, -rig.grip[0], -rig.grip[1]); }
      else { ctx.translate(HAND.x + off, HAND.y); ctx.rotate(rot); ctx.drawImage(icon, -rig.grip[0], -rig.grip[1]); }
      ctx.restore();
    }

    projs = projs.filter(p => {
      p.t += dt;
      let u = Math.min(1, p.t / p.dur);
      let back = false;
      if (p.ret && p.t > p.dur) { back = true; u = Math.max(0, 1 - (p.t - p.dur) / p.dur); }
      const pos = uu => { let x = p.x0 + (p.x1 - p.x0) * uu, y = p.y0 + (p.y1 - p.y0) * uu;
        if (p.arc) y -= Math.sin(uu * Math.PI) * p.arc; if (p.home) y += Math.sin(uu * Math.PI) * p.home; return [x, y]; };
      const [x, y] = pos(u), [x2, y2] = pos(Math.min(1, u + 0.01));
      const ang = Math.atan2(y2 - y, x2 - x);
      if (p.trailEvery && sp.trail_fx) { p.trailT += dt; if (p.trailT > p.trailEvery) { p.trailT = 0; addFx('trail_fx', x - Math.cos(ang) * 6, y - Math.sin(ang) * 6); } }
      if (p.key === 'ICON') {
        ctx.save(); ctx.translate(Math.round(x), Math.round(y)); ctx.rotate(p.t * 22); ctx.drawImage(icon, -10, -10, 20, 20); ctx.restore();
      } else {
        if (p.exhaust) drawFrame(ctx, w, 'exhaust_fx', p.t * 18, x - Math.cos(ang) * 8, y - Math.sin(ang) * 8, { rot: ang, ax: 12, ay: 5 });
        const psp = sp[p.key];
        const spin = p.key === 'projectile' && psp && psp.n > 1 && (w.rig.proj === 'shard' || k === 'radial') && k !== 'radial';
        drawFrame(ctx, w, p.key, p.t * (psp ? psp.fps : 12), x, y, { rot: spin ? 0 : ang, loop: true, alpha: p.fade ? 1.3 - u : 1 });
      }
      if (u >= 1 && !back && !p.hitDone) {
        p.hitDone = true;
        if (!p.quiet && !p.fade) { if (p.boom || w.rig.boom) { hit(); } else hit(p.mult || 1); }
        if (!p.ret) return false;
      }
      if (back && u <= 0) return false;
      return true;
    });
    fx = fx.filter(e => {
      e.t += dt; const s = sp[e.key]; const fr = e.t * s.fps;
      if (fr >= s.n) return false; drawFrame(ctx, w, e.key, fr, e.x, e.y, e.o); return true;
    });
    nums = nums.filter(n => { n.t += dt; if (n.t > 0.7) return false;
      drawNumber(ctx, n.v, n.x, n.y - n.t * 16, n.t < 0.1 ? '#ffffff' : '#f6e0a0'); return true; });
  }

  const PORTAL = { x: 86, y: GROUND };
  function summonStep(lt, once) {
    const mode = rig.mode;
    if (once('cast', 0.05)) addFx('cast_fx', mode === 'sentry' ? 100 : PORTAL.x, PORTAL.y - 10);
    const ms = sp.minion; if (lt < 0.3) return;
    const a = lt - 0.3; let x, y, fr = a * ms.fps, flip = false;
    const pj = sp.projectile ? 'projectile' : null;
    if (mode === 'hop') {
      x = PORTAL.x + Math.min(1, a / 0.9) * 40; y = GROUND - 16;
      if (a > 0.9) fr = (a * 3) % 2 < 1 ? 0 : 5;
      if (pj && once('m1', 1.3)) shoot({ x: x + 8, y: y - 2 }, pj, 130, { arc: 6 });
    } else if (mode === 'float') {
      x = PORTAL.x + 22 + Math.cos(a * 3) * 14; y = GROUND - 38 + Math.sin(a * 6) * 5;
      if (pj && once('m1', 0.8)) shoot({ x: x + 4, y }, pj, 170);
      if (pj && once('m2', 1.35)) shoot({ x: x + 4, y }, pj, 170);
    } else if (mode === 'fly') {
      const g = Math.min(1, a / 0.7);
      x = PORTAL.x + g * 40 + Math.sin(a * 9) * 2; y = GROUND - 14 - g * 30 + Math.sin(a * 12) * 2;
      if (pj && once('m1', 1.05)) shoot({ x: x + 10, y: y + 2 }, pj, 220);
      if (pj && once('m2', 1.45)) shoot({ x: x + 10, y: y + 2 }, pj, 220);
    } else if (mode === 'dash') {
      const b = (a % 0.8) / 0.8;
      const hx = PORTAL.x + 34, hy = GROUND - 44;
      if (a < 0.4) { x = PORTAL.x + a / 0.4 * 34; y = GROUND - 14 - a / 0.4 * 30; }
      else { const u = Math.sin(b * Math.PI); x = hx + (DC.x - 10 - hx) * u; y = hy + (DC.y - hy) * u; }
      if (once('d1', 0.3 + 0.4 + 0.4)) hit(); if (once('d2', 0.3 + 0.4 + 1.2)) hit();
    } else if (mode === 'crawl') {
      x = PORTAL.x + Math.min(1, a / 1.0) * 38; y = GROUND - 16;
      if (a > 1.0) fr = 0;
      if (pj && once('m1', 1.4)) shoot({ x: x + 10, y: y + 4 }, pj, 180);
    } else if (mode === 'sentry') {
      x = 100; y = GROUND - 16;
      if (pj) for (let i = 0; i < 3; i++) if (once('m' + i, 0.6 + i * 0.4)) shoot({ x, y: y - 6 }, pj, 220);
    }
    const fade = lt > PERIOD - 0.25 ? (PERIOD - lt) / 0.25 : Math.min(1, a / 0.15);
    drawFrame(ctx, w, 'minion', fr, x, y, { alpha: fade, loop: true });
  }

  function whipStep(lt, once) {
    const s0 = 0.15, d = 0.5, p = (lt - s0) / d;
    let ext = 0, lift = 0;
    const reach = rig.whip === 'chain' ? 1.0 : 0.92;
    if (p > 0 && p < 1) { ext = Math.sin(Math.min(1, p / 0.6) * Math.PI / 2) * (p < 0.6 ? 1 : 1 - (p - 0.6) / 0.4) * reach; lift = (1 - p) * 22; }
    const hx = HAND.x, hy = HAND.y;
    ctx.save(); ctx.translate(hx, hy); ctx.rotate(p > 0 && p < 1 ? -0.6 + p * 0.9 : 0.5);
    drawFrame(ctx, w, 'whip_handle', 0, 0, 0, { ax: 4, ay: sp.whip_handle.h / 2 });
    ctx.restore();
    if (ext <= 0.02) { for (let i = 1; i <= 6; i++) drawFrame(ctx, w, 'whip_segment', 0, hx + 6 + i * 1.5, hy + i * 2.4, { rot: 1.2 }); return; }
    const tx = hx + (DC.x - 6 - hx) * ext, ty = hy + (DC.y - hy) * ext;
    const cx = hx + (tx - hx) * 0.45, cy = Math.min(hy, ty) - 12 - lift;
    const N = Math.max(4, Math.floor(20 * ext)); let px = hx + 8, py = hy;
    for (let i = 1; i <= N; i++) { const u = i / N;
      const x = (1 - u) ** 2 * (hx + 8) + 2 * (1 - u) * u * cx + u * u * tx, y = (1 - u) ** 2 * hy + 2 * (1 - u) * u * cy + u * u * ty;
      drawFrame(ctx, w, i === N ? 'whip_tip' : 'whip_segment', 0, x, y, { rot: Math.atan2(y - py, x - px) }); px = x; py = y; }
    if (once('crack', s0 + d * 0.6)) hit();
  }
  return { step, reset, canvas };
}

