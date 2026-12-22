// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// The working controller at the top of the page: its stick moves a pretend Mac's pointer.
// Drag it, use the arrow keys while it's selected, or use a real controller.
(() => {
  const $ = (q, from = document) => from.querySelector(q);
  const play = $('#play'), mac = $('.mac', play), arrow = $('.arrow', mac), list = $('.guests', mac);
  const rows = [...list.children], count = $('.count', mac), layerTag = $('.layer', mac);
  const hud = $('.hud', mac), menu = $('.menu', mac), rig = $('.rig', play), stick = $('.stick', rig), say = $('.say', play);
  const calm = matchMedia('(prefers-reduced-motion: reduce)');
  const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));

  const layers = [
    { name: 'Pointer', icon: '#i-pointer', hint: 'Pointer: push the stick to move, A clicks.' },
    { name: 'Scroll', icon: '#i-scroll', hint: 'Scroll: push up or down, and hold to keep going.' },
    { name: 'Volume', icon: '#i-volume', hint: 'Volume: up is louder, down is quieter.' },
  ];
  let layer = 0, volume = .4;
  let at = { x: .8, y: .8 };            // the pointer, as a fraction of the screen
  let tilt = { x: 0, y: 0 };            // where the stick is being pushed, -1...1
  let cap = { x: 0, y: 0, vx: 0, vy: 0 }; // where its cap is drawn: it springs back
  let demo = null, touched = false, last = 0, frame = 0;

  const tell = text => { if (say.textContent !== text) say.textContent = text; };

  // ---- moving

  function wake() { if (!frame) { last = performance.now(); frame = requestAnimationFrame(tick); } }

  function tick(now) {
    const dt = Math.min(.04, (now - last) / 1000);
    last = now; frame = 0;
    readPads();
    if (demo) demo(now);

    const push = Math.min(1, Math.hypot(tilt.x, tilt.y));
    if (push > .04) {
      const gain = push ** 1.7 / push, w = mac.clientWidth, h = mac.clientHeight;
      if (layer === 0) {
        at.x = clamp(at.x + tilt.x * gain * 520 * dt / w, .01, .985);
        at.y = clamp(at.y + tilt.y * gain * 520 * dt / h, .01, .97);
        for (const r of rows) r.classList.remove('sel');   // the pointer takes over from the D-pad
      } else if (layer === 1) list.scrollTop += tilt.y * gain * 420 * dt;
      else volume = clamp(volume - tilt.y * gain * .8 * dt, 0, 1);
      draw();
    }

    // The cap follows the push, and springs back when it's let go.
    const goal = { x: tilt.x, y: tilt.y };
    if (calm.matches) { cap = { ...goal, vx: 0, vy: 0 }; }
    else for (const a of ['x', 'y']) {
      const v = 'v' + a;
      cap[v] += ((goal[a] - cap[a]) * 900 - cap[v] * 38) * dt;
      cap[a] += cap[v] * dt;
    }
    const travel = rig.clientWidth / 3 * .11;
    stick.style.setProperty('--tx', (cap.x * travel).toFixed(2));
    stick.style.setProperty('--ty', (cap.y * travel).toFixed(2));

    const still = push <= .04 && Math.abs(cap.x) + Math.abs(cap.y) < .004 && Math.abs(cap.vx) + Math.abs(cap.vy) < .02;
    if (!still || demo || (pads && onScreen)) frame = requestAnimationFrame(tick);
  }

  function draw() {
    const x = at.x * mac.clientWidth, y = at.y * mac.clientHeight;
    arrow.style.transform = `translate(${x.toFixed(1)}px, ${y.toFixed(1)}px)`;
    const under = rowUnder();
    for (const r of rows) r.classList.toggle('over', r === under);
    $('i', hud).style.transform = `scaleX(${volume})`;
  }

  function rowUnder() {
    const m = mac.getBoundingClientRect(), box = list.getBoundingClientRect();
    const x = m.left + at.x * m.width, y = m.top + at.y * m.height;
    if (x < box.left || x > box.right || y < box.top || y > box.bottom) return null;
    return rows.find(r => { const b = r.getBoundingClientRect(); return y >= b.top && y < b.bottom; }) || null;
  }

  // ---- what the buttons do

  function toggle(row, how) {
    const here = row.classList.toggle('in');
    const n = rows.filter(r => r.classList.contains('in')).length;
    count.textContent = `${n} of ${rows.length} here`;
    if (n === rows.length) { tell("Everyone’s here!"); burst(); return; }
    tell(how ?? (here ? `${row.textContent} is here.` : `${row.textContent} stepped out.`));
  }

  function press(button) {
    if (button === 'A') {
      arrow.classList.add('tap');
      setTimeout(() => arrow.classList.remove('tap'), 120);
      const row = rows.find(r => r.classList.contains('sel')) || rowUnder();   // the D-pad's choice first
      if (row) toggle(row); else tell('Click! Point at a guest and press A to check them in.');
    } else if (button === 'B') {
      menu.hidden = false;
      const x = at.x * mac.clientWidth, y = at.y * mac.clientHeight;
      menu.style.left = clamp(x + 6, 6, mac.clientWidth - menu.offsetWidth - 6) + 'px';
      menu.style.top = clamp(y + 6, 6, mac.clientHeight - menu.offsetHeight - 6) + 'px';
      clearTimeout(menu.timer);
      menu.timer = setTimeout(() => { menu.hidden = true; }, 1600);
      tell('B is a right-click.');
    } else tell(`${button} is free. In the app, you choose what it does.`);
  }

  function arrowKey(way) {
    if (way === 'Up' || way === 'Down') {
      const now = rows.findIndex(r => r.classList.contains('sel'));
      const next = now < 0 ? (way === 'Down' ? 0 : rows.length - 1) : clamp(now + (way === 'Down' ? 1 : -1), 0, rows.length - 1);
      rows.forEach((r, i) => r.classList.toggle('sel', i === next));
      const r = rows[next], top = r.offsetTop - 5, bottom = r.offsetTop + r.offsetHeight + 5;
      if (top < list.scrollTop) list.scrollTop = top;
      else if (bottom > list.scrollTop + list.clientHeight) list.scrollTop = bottom - list.clientHeight;
      draw();
      tell(`${way} arrow: ${r.textContent}. Press A to ${r.classList.contains('in') ? 'send them home' : 'check them in'}.`);
      return;
    }
    tell(`The D-pad is your arrow keys. That was ${way.toLowerCase()}.`);
  }

  function nextLayer() {
    layer = (layer + 1) % layers.length;
    const l = layers[layer];
    $('use', layerTag).setAttribute('href', l.icon);
    $('span', layerTag).textContent = l.name;
    hud.hidden = layer !== 2;
    if (!calm.matches) stick.animate([{ scale: 1 }, { scale: .93 }, { scale: 1 }], { duration: 220, easing: 'ease-out' });
    tell(l.hint);
    draw();
  }

  /// Everyone has arrived: the parts of a controller fly out.
  function burst() {
    if (calm.matches) return;
    const colors = ['#ff5415', '#131517', '#ffffff'];
    const x = at.x * mac.clientWidth, y = at.y * mac.clientHeight;
    for (let i = 0; i < 22; i++) {
      const bit = document.createElement('div');
      bit.className = 'bit';
      bit.style.background = colors[i % colors.length];
      if (i % 3 === 0) bit.style.borderRadius = '50%';
      mac.append(bit);
      const a = Math.random() * Math.PI * 2, far = 90 + Math.random() * 190;
      const dx = Math.cos(a) * far, dy = Math.sin(a) * far, spin = (Math.random() - .5) * 540;
      bit.animate([
        { transform: `translate(${x - 11}px, ${y - 11}px) scale(.3)`, opacity: 1 },
        { transform: `translate(${x - 11 + dx}px, ${y - 11 + dy}px) rotate(${spin}deg) scale(1)`, opacity: 1, offset: .55 },
        { transform: `translate(${x - 11 + dx * 1.15}px, ${y - 11 + dy * 1.15 + 70}px) rotate(${spin * 1.4}deg) scale(.7)`, opacity: 0 },
      ], { duration: 1100 + Math.random() * 500, easing: 'cubic-bezier(.16, 1, .3, 1)' }).finished.then(() => bit.remove(), () => bit.remove());
    }
  }

  // ---- the page's own controller

  function hello() {   // someone's here: stop showing off
    if (touched) return;
    touched = true;
    if (demo) { demo = null; tilt = { x: 0, y: 0 }; }
    say.setAttribute('aria-live', 'polite');
  }

  let grab = null;
  stick.addEventListener('pointerdown', e => {
    if (e.button) return;
    hello();
    const b = stick.getBoundingClientRect();
    grab = { id: e.pointerId, x: b.left + b.width / 2, y: b.top + b.height / 2, reach: b.width * .42, sx: e.clientX, sy: e.clientY, moved: false };
    stick.setPointerCapture(e.pointerId);
    stick.style.setProperty('--press', .95);
  });
  stick.addEventListener('pointermove', e => {
    if (!grab || e.pointerId !== grab.id) return;
    if (!grab.moved && Math.hypot(e.clientX - grab.sx, e.clientY - grab.sy) < 5) return;
    grab.moved = true;
    let x = (e.clientX - grab.x) / grab.reach, y = (e.clientY - grab.y) / grab.reach;
    const far = Math.hypot(x, y);
    if (far > 1) { x /= far; y /= far; }
    tilt = { x, y };
    wake();
  });
  let dragged = false;
  const drop = e => {
    if (!grab || e.pointerId !== grab.id) return;
    dragged = grab.moved;
    grab = null; tilt = { x: 0, y: 0 };
    stick.style.setProperty('--press', 1);
    wake();
  };
  stick.addEventListener('pointerup', drop);
  stick.addEventListener('pointercancel', drop);
  // A press without a push (or Return or Space) is the stick pressed in.
  stick.addEventListener('click', e => {
    if (dragged && e.detail) { dragged = false; return; }
    dragged = false; hello(); nextLayer();
  });

  const arrows = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }, keys = new Set();
  const lean = () => {
    let x = 0, y = 0;
    for (const k of keys) { x += arrows[k][0]; y += arrows[k][1]; }
    const far = Math.hypot(x, y) || 1;
    tilt = { x: x / far * .85, y: y / far * .85 };
    wake();
  };
  stick.addEventListener('keydown', e => {
    if (!arrows[e.key] || e.metaKey || e.ctrlKey || e.altKey) return;
    e.preventDefault(); hello(); keys.add(e.key); lean();
  });
  stick.addEventListener('keyup', e => { if (keys.delete(e.key)) lean(); });
  stick.addEventListener('blur', () => { if (keys.size) { keys.clear(); lean(); } });

  for (const b of rig.querySelectorAll('[data-b]')) b.addEventListener('click', () => { hello(); press(b.dataset.b); });
  for (const b of rig.querySelectorAll('[data-d]')) b.addEventListener('click', () => { hello(); arrowKey(b.dataset.d); });
  for (const r of rows) r.addEventListener('click', () => { hello(); toggle(r, r.classList.contains('in') ? undefined : "You used a mouse. We’ll allow it."); });

  const shapes = { row: 'A row. Same controller, same buttons.', corner: 'A corner. Everything still works.', other: 'Stick on the right now. Everything still works.' };
  play.addEventListener('change', e => {
    if (e.target.name !== 'shape') return;
    hello(); rig.dataset.shape = e.target.value; tell(shapes[e.target.value]);
  });

  // ---- a real one

  let pads = 0, was = {}, usingPad = false, onScreen = true;
  const byButton = { 0: 'A', 1: 'B', 2: 'X', 3: 'Y' }, byWay = { 12: 'Up', 13: 'Down', 14: 'Left', 15: 'Right' };
  function readPads() {
    if (!pads) return;
    let push = null;
    for (const p of navigator.getGamepads()) {
      if (!p || !p.connected) continue;
      const before = was[p.index] ?? [], now = p.buttons.map(b => b.pressed);
      was[p.index] = now;
      const x = p.axes[0] ?? 0, y = p.axes[1] ?? 0;
      if (Math.hypot(x, y) > .16) push = { x, y };
      if (!onScreen) continue;
      now.forEach((down, i) => {
        const el = byButton[i] ? $(`[data-b="${byButton[i]}"]`, rig) : byWay[i] ? $(`[data-d="${byWay[i]}"]`, rig) : null;
        if (down === !!before[i]) return;
        el?.classList.toggle('down-now', down);
        if (!down) return;
        hello();
        if (byButton[i]) press(byButton[i]); else if (byWay[i]) arrowKey(byWay[i]); else if (i === 10) nextLayer();
      });
    }
    if (push && onScreen) { hello(); usingPad = true; const far = Math.max(1, Math.hypot(push.x, push.y)); tilt = { x: push.x / far, y: push.y / far }; }
    else if (usingPad) { usingPad = false; tilt = { x: 0, y: 0 }; }
  }
  addEventListener('gamepadconnected', () => { pads++; hello(); tell('A real controller! Go ahead, use that one.'); wake(); });
  addEventListener('gamepaddisconnected', e => {
    pads = Math.max(0, pads - 1); delete was[e.gamepad.index];
    if (usingPad) { usingPad = false; tilt = { x: 0, y: 0 }; }
    for (const el of rig.querySelectorAll('.down-now')) el.classList.remove('down-now');
  });
  new IntersectionObserver(([e]) => { onScreen = e.isIntersecting; if (onScreen && pads) wake(); }).observe(play);

  // ---- once, before anyone touches it: check in the Proteus

  function showOff() {
    if (touched || !onScreen || document.hidden) return;
    say.setAttribute('aria-live', 'off');   // not worth interrupting a screen reader for
    let resting = 0;
    demo = now => {
      const m = mac.getBoundingClientRect(), b = rows[0].getBoundingClientRect();
      const dx = b.left + 74 - (m.left + at.x * m.width), dy = b.top + b.height / 2 - (m.top + at.y * m.height), far = Math.hypot(dx, dy);
      if (far > 3 && !resting) { const p = clamp(far / 110, .24, .85); tilt = { x: dx / far * p, y: dy / far * p }; return; }
      tilt = { x: 0, y: 0 };
      resting ||= now;
      if (now - resting < 320) return;
      demo = null;
      const a = $('[data-b="A"]', rig);
      a.classList.add('down-now');
      setTimeout(() => a.classList.remove('down-now'), 170);
      press('A');
      tell('The Proteus is here. Your turn: push the stick.');
    };
    wake();
  }

  addEventListener('resize', draw);
  draw();
  if (!calm.matches) setTimeout(showOff, 1100);
})();
