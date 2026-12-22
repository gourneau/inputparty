// InputParty site. Everything on this page is a demonstration: nothing here touches your
// Mac, and a controller you connect is read by this page only, to light up the drawing.
(() => {
'use strict';

/* DRAWING: plain data and strings, no DOM */
// Units: 0,0 is the middle of the controller. Every control is one element that moves
// from layout to layout, so the drawing changes and the jobs stay put.
// lines: id, start point, points on the way, height where it leaves the controller.
const PADS = {
  xbox: {
    name: 'Xbox', edge: 282, scale: 1,
    keys: { LT: 'LT', LB: 'LB', RT: 'RT', RB: 'RB', VIEW: 'View', MENU: 'Menu', A: 'A', B: 'B', X: 'X', Y: 'Y' },
    body: 'M0,-110 C40,-110 62,-112 88,-120 C128,-133 180,-126 202,-92 C228,-50 252,30 260,98 C267,150 248,184 215,184 C178,184 160,142 132,110 C118,94 100,86 76,86 L0,86',
    at: { LS: [-150, -44, 1], RS: [76, 38, 1], DPAD: [-76, 38, 1], Y: [150, -76, 1], X: [118, -44, 1], B: [182, -44, 1], A: [150, -12, 1], VIEW: [-32, -46, 1], MENU: [32, -46, 1], LB: [-150, -118, 1], RB: [150, -118, 1], LT: [-160, -134, 1], RT: [160, -134, 1] },
    left: [['LT', [-168, -158], [], -158], ['LB', [-176, -130], [], -130], ['VIEW', [-32, -46], [[-84, -98]], -98], ['LS', [-184, -58], [], -58], ['L3', [-150, -44], [[-176, -18]], -18], ['DLR', [-98, 38], [], 38], ['DUD', [-76, 60], [[-96, 80]], 80]],
    right: [['RT', [168, -158], [], -158], ['RB', [176, -130], [], -130], ['MENU', [32, -46], [[84, -98]], -98], ['Y', [150, -76], [], -76], ['X', [118, -44], [[149, -44], [166, -61]], -61], ['B', [182, -44], [], -44], ['A', [150, -12], [], -12], ['RS', [106, 38], [], 38]],
    detail: '<circle cx="0" cy="-82" r="14" class="d"/><circle cx="0" cy="-82" r="9" class="h"/><rect x="-11" y="-24" width="22" height="9" rx="4.5" class="d"/><path class="h" d="M-202,-90 C-160,-70 -110,-104 -60,-108 M202,-90 C160,-70 110,-104 60,-108"/><path class="h" d="M-236,64 C-196,76 -170,98 -152,128 M236,64 C196,76 170,98 152,128"/>',
  },
  bitdo: {
    name: '8BitDo', edge: 268, scale: 1.04,
    keys: { LT: 'L2', LB: 'L', RT: 'R2', RB: 'R', VIEW: 'Select', MENU: 'Start', A: 'A', B: 'B', X: 'X', Y: 'Y' },
    body: 'M0,-96 L132,-96 C204,-96 246,-50 246,8 C246,68 204,112 136,112 L0,112',
    at: { DPAD: [-160, -18, 1], LS: [-72, 50, .92], RS: [72, 50, .92], X: [160, -50, 1], Y: [128, -18, 1], A: [192, -18, 1], B: [160, 14, 1], VIEW: [-30, -28, 1], MENU: [30, -28, 1], LB: [-140, -94, .96], RB: [140, -94, .96], LT: [-146, -108, .96], RT: [146, -108, .96] },
    left: [['LT', [-154, -132], [], -132], ['LB', [-166, -104], [], -104], ['VIEW', [-30, -28], [[-76, -74]], -74], ['DLR', [-182, -18], [], -18], ['DUD', [-160, 4], [[-174, 18]], 18], ['LS', [-104, 50], [], 50], ['L3', [-72, 50], [[-106, 84]], 84]],
    right: [['RT', [154, -132], [], -132], ['RB', [166, -104], [], -104], ['MENU', [30, -28], [[76, -74]], -74], ['X', [160, -50], [], -50], ['Y', [128, -18], [[158, -18], [175, -35]], -35], ['A', [192, -18], [], -18], ['B', [160, 14], [], 14], ['RS', [104, 50], [], 50]],
    detail: '<path class="h" d="M-104,-96 L-104,-30 C-104,-6 -118,6 -118,24 M104,-96 L104,-30 C104,-6 118,6 118,24"/><circle cx="-160" cy="-18" r="58" class="h"/><circle cx="160" cy="-18" r="58" class="h"/><path class="h" d="M-14,-60 h28 M-9,-54 h18"/>',
  },
  playstation: {
    name: 'PlayStation', edge: 284, scale: .99,
    keys: { LT: 'L2', LB: 'L1', RT: 'R2', RB: 'R1', VIEW: 'Create', MENU: 'Options', A: 'Cross', B: 'Circle', X: 'Square', Y: 'Triangle' },
    body: 'M0,-116 L88,-116 C112,-126 164,-126 188,-108 C214,-88 228,-52 242,4 C254,54 268,112 262,150 C255,192 214,196 194,164 C178,138 170,110 146,98 C130,90 112,90 92,90 L0,90',
    at: { DPAD: [-160, -42, 1], LS: [-76, 42, 1], RS: [76, 42, 1], Y: [160, -74, 1], X: [128, -42, 1], B: [192, -42, 1], A: [160, -10, 1], VIEW: [-106, -92, .78], MENU: [106, -92, .78], LB: [-150, -118, .92], RB: [150, -118, .92], LT: [-154, -132, .92], RT: [154, -132, .92] },
    left: [['LT', [-162, -154], [], -154], ['LB', [-176, -129], [], -129], ['VIEW', [-106, -92], [], -92], ['DLR', [-182, -42], [], -42], ['DUD', [-160, -20], [[-174, -6]], -6], ['LS', [-110, 42], [], 42], ['L3', [-76, 42], [[-108, 74]], 74]],
    right: [['RT', [162, -154], [], -154], ['RB', [176, -129], [], -129], ['MENU', [106, -92], [], -92], ['Y', [160, -74], [], -74], ['X', [128, -42], [[158, -42], [175, -59]], -59], ['B', [192, -42], [], -42], ['A', [160, -10], [], -10], ['RS', [110, 42], [], 42]],
    detail: '<path class="d" d="M-88,-115 L88,-115 L78,-44 C76,-34 70,-28 60,-28 L-60,-28 C-70,-28 -76,-34 -78,-44Z"/><path class="h" d="M-96,-114 C-92,-60 -86,-14 -40,-8 L40,-8 C86,-14 92,-60 96,-114"/><path class="h" d="M-30,72 h60"/><path class="h" d="M-250,60 C-214,64 -176,86 -150,98 M250,60 C214,64 176,86 150,98"/>',
  },
  switch: {
    name: 'Switch Pro', edge: 280, scale: 1,
    keys: { LT: 'ZL', LB: 'L', RT: 'ZR', RB: 'R', VIEW: 'Minus', MENU: 'Plus', A: 'A', B: 'B', X: 'X', Y: 'Y' },
    body: 'M0,-118 C60,-118 104,-128 148,-122 C204,-112 230,-72 242,-10 C252,42 264,92 258,136 C251,182 214,188 190,156 C172,132 158,100 122,92 C80,84 40,84 0,84',
    at: { LS: [-150, -50, 1], DPAD: [-80, 34, 1], RS: [80, 34, 1], X: [150, -82, 1], Y: [118, -50, 1], A: [182, -50, 1], B: [150, -18, 1], VIEW: [-54, -82, .84], MENU: [54, -82, .84], LB: [-148, -122, .96], RB: [148, -122, .96], LT: [-154, -138, .96], RT: [154, -138, .96] },
    left: [['LT', [-162, -161], [], -161], ['LB', [-174, -133], [], -133], ['VIEW', [-54, -82], [[-76, -104]], -104], ['LS', [-184, -64], [], -64], ['L3', [-150, -50], [[-176, -24]], -24], ['DLR', [-102, 34], [], 34], ['DUD', [-80, 56], [[-100, 76]], 76]],
    right: [['RT', [162, -161], [], -161], ['RB', [174, -133], [], -133], ['MENU', [54, -82], [[76, -104]], -104], ['X', [150, -82], [], -82], ['Y', [118, -50], [[148, -50], [165, -67]], -67], ['A', [182, -50], [], -50], ['B', [150, -18], [], -18], ['RS', [110, 34], [], 34]],
    detail: '<rect x="-30" y="-52" width="14" height="14" rx="3" class="d"/><circle cx="24" cy="-45" r="8.5" class="d"/><path class="h" d="M-238,30 C-200,36 -168,72 -150,104 M238,30 C200,36 168,72 150,104"/><path class="h" d="M-214,-84 C-150,-120 150,-120 214,-84"/>',
  },
  proteus: {
    name: 'Proteus', edge: 250, scale: 1.12,
    keys: { LT: 'LT', LB: 'LB', RT: 'RT', RB: 'RB', VIEW: 'View', MENU: 'Menu', A: 'A', B: 'B', X: 'X', Y: 'Y' },
    body: 'M0,-78 L190,-78 C216,-78 230,-64 230,-38 L230,38 C230,64 216,78 190,78 L0,78',
    at: { DPAD: [-153, 0, 1.12], LS: [0, 0, 1.12], Y: [153, -32, 1], X: [121, 0, 1], B: [185, 0, 1], A: [153, 32, 1] },
    left: [['LS', [-14, -36], [[-42, -64]], -64], ['DLR', [-178, 0], [], 0], ['DUD', [-153, 25], [[-164, 36]], 36], ['L3', [0, 0], [[-64, 64]], 64]],
    right: [['Y', [153, -32], [], -32], ['X', [121, 0], [[151, 0], [168, -17]], -17], ['B', [185, 0], [], 0], ['A', [153, 32], [], 32]],
    detail: '<path class="h" d="M-76.500,-78 V78 M76.500,-78 V78"/><circle cx="-153" r="64" class="h"/><circle r="64" class="h"/><circle cx="153" r="64" class="h"/>',
  },
};
const FACE = { A: 'cross', B: 'circle', X: 'square', Y: 'triangle' };
const SHAPES = {
  cross: '<path d="M-6,-6 L6,6 M6,-6 L-6,6"/>', circle: '<circle r="7"/>',
  square: '<rect x="-6.200" y="-6.200" width="12.400" height="12.400"/>', triangle: '<path d="M0,-7.500 L7.200,5 L-7.200,5Z"/>',
};
const mirror = d => {   // the left half of a body, drawn back from the end of the right half
  const n = d.match(/[MCL]|-?[\d.]+/g), pts = [], segs = [];
  let c = '';
  for (let i = 0; i < n.length;) {
    if (/[MCL]/.test(n[i])) { c = n[i++]; continue; }
    const count = c === 'C' ? 3 : 1, p = [];
    for (let k = 0; k < count; k++) p.push([+n[i++], +n[i++]]);
    segs.push([c, p]); pts.push(p[count - 1]);
  }
  let out = d;
  for (let i = segs.length - 1; i > 0; i--) {
    const [cmd, p] = segs[i], to = pts[i - 1], f = q => `${-q[0]},${q[1]}`;
    out += cmd === 'C' ? ` C${f(p[1])} ${f(p[0])} ${f(to)}` : ` L${f(to)}`;
  }
  return out + 'Z';
};
const stick = () => '<path class="axis" d="M-56,0 H56 M0,-56 V56"/><circle r="38" class="well"/><g class="cap"><circle r="29" class="k"/><circle r="26.500" class="knurl"/><circle r="22" class="dots"/><circle r="18" class="dish"/></g>';
const DRAW = {
  LT: '<g transform="scale(-1,1)"><path class="k" d="M-36,20 C-40,-22 -20,-28 4,-26 C30,-24 40,-2 44,30Z"/><path class="kl" d="M-24,0 C-22,-16 -10,-18 4,-17 C20,-16 28,-6 32,6"/></g>',
  RT: '<path class="k" d="M-36,20 C-40,-22 -20,-28 4,-26 C30,-24 40,-2 44,30Z"/><path class="kl" d="M-24,0 C-22,-16 -10,-18 4,-17 C20,-16 28,-6 32,6"/>',
  LB: '<g transform="scale(-1,1)"><path class="g" d="M-70,10 C-62,-14 -34,-20 2,-19 C36,-18 56,4 64,34 L30,40 L-60,24Z"/></g>',
  RB: '<path class="g" d="M-70,10 C-62,-14 -34,-20 2,-19 C36,-18 56,4 64,34 L30,40 L-60,24Z"/>',
  VIEW: '<rect x="-15" y="-7.500" width="30" height="15" rx="7.500" class="k"/>',
  MENU: '<rect x="-15" y="-7.500" width="30" height="15" rx="7.500" class="k"/>',
  DPAD: '<path class="axis" d="M-46,0 H46 M0,-46 V46"/><path class="k" d="M-11,-33 H11 Q13,-33 13,-31 V-13 H31 Q33,-13 33,-11 V11 Q33,13 31,13 H13 V31 Q13,33 11,33 H-11 Q-13,33 -13,31 V13 H-31 Q-33,13 -33,11 V-11 Q-33,-13 -31,-13 H-13 V-31 Q-13,-33 -11,-33Z"/><circle r="7" class="kl"/><path class="arr" d="M0,-27 l4.500,6 h-9z M0,27 l4.500,-6 h-9z M-27,0 l6,-4.500 v9z M27,0 l-6,-4.500 v9z"/>',
  LS: stick(), RS: stick(),
};
const face = (pad, id) => `<circle r="16" class="k"/><circle r="12.800" class="kl"/>` +
  (pad === 'playstation' ? `<g class="shape">${SHAPES[FACE[id]]}</g>` : `<text class="ltr" y="6">${id}</text>`);
const controls = (pad, ids) => ids.map(id => {
  const p = PADS[pad].at[id];
  return `<g class="c" data-d="${id}" transform="translate(${p ? p[0] : 0},${p ? p[1] : 0}) scale(${p ? p[2] : 1})"${p ? '' : ' opacity="0"'}>${DRAW[id] || face(pad, id)}</g>`;
}).join('');
const BACK = ['LT', 'RT', 'LB', 'RB'], FRONT = ['VIEW', 'MENU', 'DPAD', 'LS', 'RS', 'Y', 'X', 'B', 'A'];
const bodyShapes = d => `<path class="body" d="${d}"/><path class="contour" transform="translate(0,1) scale(.968,.945)" d="${d}"/>`;
/* END DRAWING */

const $ = (q, el = document) => el.querySelector(q), $$ = (q, el = document) => [...el.querySelectorAll(q)];
const calm = matchMedia('(prefers-reduced-motion: reduce)'), roomy = matchMedia('(min-width: 48.8125em)');   // as in site.css
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const mix = (a, b, t) => a + (b - a) * t;
const ease = t => 1 - Math.pow(1 - t, 4);

/* Jobs, all of them things InputParty can put on a button or a stick */
const JOBS = {
  none: ['Not set'],
  left: ['Left click', '', 'Mouse'], right: ['Right click', '', 'Mouse'], middle: ['Middle click', '', 'Mouse'],
  back: ['Back', 'button 4', 'Mouse'], fwd: ['Forward', 'button 5', 'Mouse'],
  lock: ['Left click', 'drag lock', 'Mouse'], slow: ['Slow mode', 'held', 'Mouse'],
  ret: ['Return', '', 'Keyboard'], esc: ['Escape', '', 'Keyboard'], space: ['Space', '', 'Keyboard'], bksp: ['Backspace', 'repeats', 'Keyboard'],
  copy: ['Copy', '⌘C', 'Keyboard'], paste: ['Paste', '⌘V', 'Keyboard'], undo: ['Undo', '⌘Z', 'Keyboard'], redo: ['Redo', '⇧⌘Z', 'Keyboard'],
  save: ['Save', '⌘S', 'Keyboard'], close: ['Close tab', '⌘W', 'Keyboard'], tab: ['New tab', '⌘T', 'Keyboard'], find: ['Find', '⌘F', 'Keyboard'],
  reload: ['Reload', '⌘R', 'Keyboard'], full: ['Full screen', '⌃⌘F', 'Keyboard'], f13: ['F13', '', 'Keyboard'],
  mission: ['Mission Control', '', 'Mac'], expose: ['App Exposé', '', 'Mac'], desktop: ['Show Desktop', '', 'Mac'],
  prevsp: ['Previous Space', '', 'Mac'], nextsp: ['Next Space', '', 'Mac'], lastapp: ['Last app', '⌘Tab', 'Mac'], nextwin: ['Next window', '⌘`', 'Mac'],
  scrollheld: ['Scroll layer', 'held', 'Layer'], scrollgo: ['Scroll layer', 'switch', 'Layer'],
};
const STICKS = {   // "by layer" is the app's Follows the layer; the others stay the same in every layer
  follow: ['Pointer', 'by layer'], point: ['Pointer', 'always'], scroll: ['Scroll', 'always'], volume: ['Volume', 'always'],
  apps: ['Apps', 'always'], spaces: ['Spaces', 'always'],
};
const MODE = { next: ['Next layer'], nextheld: ['Next layer', 'held'] };   // the app's mode button
const PAIRS = {
  DLR: { arrows: ['Left, right', 'arrows'], tabs: ['Switch tabs', '⌃Tab'], spaces: ['Switch Spaces', ''], histo: ['Back, forward', ''], word: ['Word by word', '⌥←→'], none: ['Not set'] },
  DUD: { arrows: ['Up, down', 'arrows'], pages: ['Page up, down', ''], ends: ['Home, End', ''], undo: ['Redo, undo', ''], none: ['Not set'] },
};
const base = { LS: 'follow', RS: 'follow', L3: 'next', DLR: 'arrows', DUD: 'arrows', A: 'left', B: 'right', X: 'none', Y: 'none', LB: 'none', RB: 'none', LT: 'none', RT: 'none', VIEW: 'none', MENU: 'ret' };
const SETUPS = {
  fresh: base,
  browse: { ...base, RS: 'scroll', DLR: 'tabs', DUD: 'pages', X: 'close', Y: 'tab', LB: 'back', RB: 'fwd', LT: 'slow', RT: 'lastapp', VIEW: 'reload' },
  couch: { ...base, RS: 'volume', A: 'space', B: 'esc', X: 'left', Y: 'full', LB: 'prevsp', RB: 'nextsp', LT: 'slow', RT: 'scrollheld', VIEW: 'mission' },
  edit: { ...base, RS: 'scroll', A: 'lock', X: 'undo', Y: 'redo', LB: 'copy', RB: 'paste', LT: 'slow', RT: 'bksp', VIEW: 'save', DLR: 'word' },
};
const CONTROL = { LS: 'Left stick', RS: 'Right stick', L3: 'Stick click', DLR: 'D-pad', DUD: 'D-pad' };
const ELEMENT = { L3: 'LS', DLR: 'DPAD', DUD: 'DPAD' };
const table = id => id === 'LS' || id === 'RS' ? STICKS : id === 'L3' ? MODE : PAIRS[id] || JOBS;

const state = { pad: 'xbox', on: 'A', jobs: { ...SETUPS.browse } };
const say = text => { $('#said').textContent = text; };
const spoken = id => CONTROL[id] ? CONTROL[id] + (id === 'DLR' ? ' left and right' : id === 'DUD' ? ' up and down' : '') : PADS[state.pad].keys[id];
const jobWords = id => { const j = table(id)[state.jobs[id]]; return j[0] + (j[1] ? ` (${j[1]})` : ''); };
const chip = id => {
  if (state.pad === 'playstation' && FACE[id]) return `<svg viewBox="-13 -13 26 26" class="shape">${SHAPES[FACE[id]]}</svg>`;
  if (id === 'DLR' || id === 'DUD') return `<svg viewBox="-13 -13 26 26"><path class="arr" d="${id === 'DLR' ? 'M-9,0 l7,-5.500 v11z M9,0 l-7,-5.500 v11z' : 'M0,-9 l5.500,7 h-11z M0,9 l5.500,-7 h-11z'}"/></svg>`;
  if (id === 'LS' || id === 'RS') return `<svg viewBox="-13 -13 26 26"><circle r="9" class="o"/><circle r="4.500" class="arr"/></svg>`;
  if (id === 'L3') return `<svg viewBox="-13 -13 26 26"><path class="arr" d="M0,3 l-5.500,-7 h11z M-7,6 h14 v2.500 h-14z"/></svg>`;
  const t = PADS[state.pad].keys[id];
  return t === 'Minus' ? '−' : t === 'Plus' ? '+' : t;
};

/* The main drawing */
const stage = $('#stage'), svg = $('#drawing');
const lists = { left: $('.labels.left'), right: $('.labels.right') };
const labels = {}, wires = {};
const NS = 'http://www.w3.org/2000/svg';

const setup = () => {
  svg.removeAttribute('viewBox');
  for (const side of ['left', 'right']) {
    lists[side].textContent = '';
    for (const [id] of PADS.xbox[side]) {
      const li = document.createElement('li');
      li.innerHTML = '<button type="button" class="label" aria-haspopup="dialog"><span class="chip" aria-hidden="true"></span><span class="job"></span><span class="more"></span></button>';
      const b = li.firstChild;
      b.addEventListener('click', () => openPicker(id));
      b.addEventListener('pointerenter', () => light(id));
      b.addEventListener('focus', () => light(id));
      labels[id] = li;
      const g = document.createElementNS(NS, 'g');
      g.setAttribute('class', 'wire');
      g.innerHTML = '<path class="run"/><circle class="end" r="3.500"/><circle class="pulse" r="7"/>';
      $('#wires').append(g);
      wires[id] = g;
    }
  }
  for (const el of $$('.c', svg)) {
    const id = el.dataset.d;
    el.addEventListener('pointerenter', () => light(id === 'DPAD' ? 'DLR' : id));
    el.addEventListener('click', e => {
      let to = id;
      if (id === 'DPAD') {
        const r = el.getBoundingClientRect(), x = e.clientX - r.left - r.width / 2, y = e.clientY - r.top - r.height / 2;
        to = Math.abs(x) >= Math.abs(y) ? 'DLR' : 'DUD';
      }
      light(to); openPicker(to);
    });
  }
};

const paint = id => {
  const b = labels[id].firstChild, [name, more] = table(id)[state.jobs[id]];
  $('.chip', b).innerHTML = chip(id);
  $('.job', b).textContent = name;
  $('.more', b).textContent = more || '';
  b.setAttribute('aria-label', `${spoken(id)}: ${jobWords(id)}. Change`);
  const empty = state.jobs[id] === 'none';
  labels[id].classList.toggle('empty', empty);
  wires[id].classList.toggle('empty', empty);
};

const light = id => {
  state.on = id;
  for (const k in labels) { labels[k].classList.toggle('on', k === id); wires[k].classList.toggle('on', k === id); }
  $('#wires').append(wires[id]);
  const el = ELEMENT[id] || id;
  for (const c of $$('.c', svg)) c.classList.toggle('on', c.dataset.d === el);
};

// Where everything belongs for the chosen controller, in pixels.
const goal = () => {
  const p = PADS[state.pad], box = stage.getBoundingClientRect(), wide = roomy.matches;
  const L = lists.left.getBoundingClientRect(), R = lists.right.getBoundingClientRect();
  const room = wide ? R.left - L.right : box.width;
  const s = (wide ? Math.min(1.12, (room - 56) / 560) : Math.min(1, (box.width - 8) / 560)) * p.scale;
  const cx = wide ? (L.right + R.left) / 2 - box.left : box.width / 2;
  const cy = wide ? box.height / 2 + 26 * s : L.top - box.top - 26 - 184 * s / p.scale * (state.pad === 'proteus' ? .62 : 1);
  const out = { cx, cy, s, el: {}, line: {}, top: {} };
  for (const id of [...BACK, ...FRONT]) { const a = p.at[id]; out.el[id] = a ? [...a, 1] : null; }
  for (const side of ['left', 'right']) {
    const sign = side === 'left' ? -1 : 1;
    for (const [id, a, via, exit] of p[side]) {
      const px = q => [cx + q[0] * s, cy + q[1] * s];
      const r = labels[id].firstChild.getBoundingClientRect(), shift = labels[id]._dy || 0;
      const y = r.bottom - box.top - 1 - shift, x = (side === 'left' ? r.right : r.left) - box.left;
      out.top[id] = r.top - box.top - shift;
      const from = px(a), v = via.map(px);
      if (wide) {
        const door = px([sign * p.edge, exit]);
        if (!v.length && Math.abs(y - door[1]) < 8) from[1] = door[1] = y;   // no tiny kinks
        const dx = Math.min(Math.abs(y - door[1]), Math.abs(x - door[0]));
        out.line[id] = [from, v[0] || from, v[1] || v[0] || from, door, [door[0] + sign * dx, y], [x, y]];
      } else {
        const gx = box.width / 2, down = L.top - box.top - 14;
        // Down from the control, or first out to the side when another one is in the way.
        const aside = BACK.includes(id) ? sign * 274 / p.scale : FACE[id] && a[1] === Math.min(...Object.keys(FACE).map(k => p.at[k][1])) ? Math.max(...Object.keys(FACE).map(k => p.at[k][0])) + 25 : a[0];
        const out0 = px([aside, a[1]]);
        out.line[id] = [from, out0, [out0[0], down], [gx, down], [gx, y], [x, y]];
      }
    }
  }
  return out;
};

let now = null, raf = 0;
const polylines = {};
const sample = pad => polylines[pad] ||= (() => {
  const path = document.createElementNS(NS, 'path');
  path.setAttribute('d', mirror(PADS[pad].body));
  const len = path.getTotalLength(), n = 220;
  return Array.from({ length: n }, (_, i) => { const q = path.getPointAtLength(len * i / n); return [q.x, q.y]; });
})();
const show = f => {
  now = f;
  for (const g of $$('.pad', svg)) g.setAttribute('transform', `translate(${f.cx.toFixed(2)},${f.cy.toFixed(2)}) scale(${f.s.toFixed(4)})`);
  for (const c of $$('.c', svg)) {
    const e = f.el[c.dataset.d];
    c.style.display = e && e[3] > .01 ? '' : 'none';
    if (e) { c.setAttribute('transform', `translate(${e[0].toFixed(2)},${e[1].toFixed(2)}) scale(${e[2].toFixed(3)})`); c.setAttribute('opacity', e[3].toFixed(2)); }
  }
  for (const id in wires) {
    const l = f.line[id];
    wires[id].style.display = l ? '' : 'none';
    if (!l) continue;
    $('.run', wires[id]).setAttribute('d', 'M' + l.map(q => q.map(v => v.toFixed(1)).join(',')).join('L'));
    const e = $('.end', wires[id]);
    e.setAttribute('cx', l[0][0]); e.setAttribute('cy', l[0][1]);
  }
};
const settle = () => { cancelAnimationFrame(raf); for (const id in labels) { labels[id]._dy = 0; labels[id].style.transform = ''; } show(goal()); setBody(mirror(PADS[state.pad].body)); };
const setBody = d => { for (const q of ['.body', '.contour']) $('#shell ' + q).setAttribute('d', d); };

const order = () => {
  const p = PADS[state.pad];
  for (const side of ['left', 'right']) {
    const have = p[side].map(l => l[0]);
    for (const [id] of PADS.xbox[side]) labels[id].hidden = !have.includes(id);
    for (const id of have) lists[side].append(labels[id]);
  }
  const away = [...PADS.xbox.left, ...PADS.xbox.right].map(l => l[0]).filter(id => labels[id].hidden && state.jobs[id] !== 'none');
  $('#away').textContent = away.length ? `This build has no ${away.map(spoken).join(', ').replace(/, ([^,]*)$/, ' or $1')}. Their jobs are kept for your other controllers.` : '';
};

const choosePad = pad => {
  if (pad === state.pad) return;
  const from = now, was = sample(state.pad);
  state.pad = pad;
  order();
  for (const id in labels) paint(id);
  for (const c of $$('.c', svg)) if (FACE[c.dataset.d]) c.innerHTML = face(pad, c.dataset.d);
  for (const g of $$('[data-detail]', svg)) g.classList.toggle('here', g.dataset.detail === pad);
  if (labels[state.on].hidden) light('A'); else light(state.on);
  const to = goal(), will = sample(pad);
  say(`${PADS[pad].name} controller. The jobs stay the same.`);
  cancelAnimationFrame(raf);
  if (calm.matches || !from) return settle();
  const start = performance.now(), D = 620;
  const frame = t0 => {
    const raw = clamp((t0 - start) / D, 0, 1), t = ease(raw);
    const f = { cx: mix(from.cx, to.cx, t), cy: mix(from.cy, to.cy, t), s: mix(from.s, to.s, t), el: {}, line: {}, top: {} };
    for (const id in to.el) {
      const a = from.el[id], b = to.el[id];
      f.el[id] = a && b ? a.map((v, i) => mix(v, b[i], t)) : b ? [b[0], b[1], b[2], t] : a ? [a[0], a[1], a[2], a[3] * (1 - t)] : null;
    }
    for (const id in to.line) {
      const b = to.line[id], a = from.line[id] || b.map(() => b[0]);
      f.line[id] = a.map((q, i) => [mix(q[0], b[i][0], t), mix(q[1], b[i][1], t)]);
      const dy = from.top[id] === undefined ? 0 : (from.top[id] - to.top[id]) * (1 - t);
      labels[id]._dy = dy;
      labels[id].style.transform = dy ? `translateY(${dy.toFixed(1)}px)` : '';
      f.top[id] = to.top[id] + dy;
    }
    setBody('M' + was.map((q, i) => `${mix(q[0], will[i][0], t).toFixed(1)},${mix(q[1], will[i][1], t).toFixed(1)}`).join('L') + 'Z');
    show(f);
    if (raw < 1) raf = requestAnimationFrame(frame); else settle();
  };
  raf = requestAnimationFrame(frame);
};

// A line pulls back to its control, then runs out again to its new job.
const rerun = (id, wait = 0) => {
  const run = $('.run', wires[id]);
  if (calm.matches || !wires[id].getClientRects().length) return paint(id);
  const n = run.getTotalLength(), label = labels[id].firstChild;
  label.classList.add('swap');
  run.animate([{ strokeDasharray: `${n} ${n}`, strokeDashoffset: 0 }, { strokeDasharray: `${n} ${n}`, strokeDashoffset: n }], { duration: 170, delay: wait, easing: 'ease-in', fill: 'both' })
    .finished.then(a => {
      paint(id); a.cancel(); label.classList.remove('swap');
      run.animate([{ strokeDasharray: `${n} ${n}`, strokeDashoffset: n }, { strokeDasharray: `${n} ${n}`, strokeDashoffset: 0 }], { duration: 420, easing: 'cubic-bezier(.16,1,.3,1)' });
    }, () => {});
};
const chooseSetup = name => {
  const before = state.jobs;
  state.jobs = { ...SETUPS[name] };
  let i = 0;
  for (const id in labels) if (before[id] !== state.jobs[id]) rerun(id, 18 * i++);
  order();
};
const pulse = id => {
  if (!wires[id] || !now.line[id]) return;
  light(id);
  if (calm.matches) return;
  const dot = $('.pulse', wires[id]);
  dot.style.offsetPath = `path("${$('.run', wires[id]).getAttribute('d')}")`;
  dot.animate([{ offsetDistance: '0%', opacity: 1 }, { offsetDistance: '100%', opacity: 1 }], { duration: 380, easing: 'cubic-bezier(.3,.2,.2,1)' });
};

/* Choosing a job */
const picker = $('#picker');
const openPicker = id => {
  const t = table(id), groups = {};
  for (const k in t) if (k !== 'none') (groups[t[k][2] || ''] ||= []).push(k);
  if (t.none) (groups.Nothing ||= []).push('none');
  $('#picker-title').textContent = `What should ${CONTROL[id] ? 'the ' : ''}${id === 'L3' ? 'stick click' : spoken(id).replace(/^(Left|Right) stick/, m => m.toLowerCase())} do?`;
  $('#picker-note').textContent = t === JOBS ? 'A few of the choices. In the app you can record any shortcut.' : t === STICKS ? 'By layer: it starts as the pointer, and pressing the stick changes its job. One stick can point while the other scrolls.' : t === MODE ? 'One button steps through your layers. In the app it can be any button.' : 'In the app, each direction is a button of its own.';
  const list = $('#picker-list');
  list.textContent = '';
  for (const g in groups) {
    const box = document.createElement('div');
    box.className = 'group'; box.setAttribute('role', 'group');
    if (g) { const h = document.createElement('h3'); h.textContent = g; h.id = 'g-' + g; box.append(h); box.setAttribute('aria-labelledby', h.id); }
    for (const k of groups[g]) {
      const b = document.createElement('button');
      b.type = 'button';
      b.innerHTML = '<span></span><small></small>';
      b.firstChild.textContent = t[k][0]; b.lastChild.textContent = t[k][1] || '';
      if (state.jobs[id] === k) b.setAttribute('aria-current', 'true');
      b.addEventListener('click', () => {
        picker.close();
        if (state.jobs[id] === k) return;
        state.jobs[id] = k;
        rerun(id);
        for (const r of $$('[name=setup]')) r.checked = false;
        say(`${spoken(id)} is now ${jobWords(id)}.`);
      });
      box.append(b);
    }
    list.append(box);
  }
  picker.showModal();
  const r = labels[id].firstChild.getBoundingClientRect(), w = picker.offsetWidth, h = picker.offsetHeight;
  if (roomy.matches) {
    const left = labels[id].parentNode === lists.left ? r.left : r.right - w;
    picker.style.left = clamp(left, 12, innerWidth - w - 12) + 'px';
    picker.style.top = clamp(r.bottom + 6 + h > innerHeight ? r.top - h - 6 : r.bottom + 6, 12, Math.max(12, innerHeight - h - 12)) + 'px';
  } else picker.style.left = picker.style.top = '';
  picker.onclose = () => labels[id].firstChild.focus({ preventScroll: true });
  ($('[aria-current]', list) || $('button', list)).focus();
};
picker.addEventListener('click', e => { if (e.target === picker) picker.close(); });

setup(); order();
for (const id in labels) paint(id);
settle(); light('A');
new ResizeObserver(() => { cancelAnimationFrame(raf); settle(); }).observe(stage, { box: 'border-box' });
document.fonts?.ready.then(settle);
for (const r of $$('[name=pad]')) r.addEventListener('change', () => choosePad(r.value));
for (const r of $$('[name=setup]')) r.addEventListener('change', () => { chooseSetup(r.value); say('Setup changed.'); });
{ // a reload can bring back other choices than the ones drawn
  const p = $('[name=pad]:checked'), s = $('[name=setup]:checked');
  if (s && s.value !== 'browse') chooseSetup(s.value);
  if (p && p.value !== 'xbox') choosePad(p.value);
}
if (!calm.matches) Object.keys(wires).forEach((id, i) => {
  const run = $('.run', wires[id]), n = run.getTotalLength();
  run.animate([{ strokeDasharray: `${n} ${n}`, strokeDashoffset: n }, { strokeDasharray: `${n} ${n}`, strokeDashoffset: 0 }], { duration: 900, delay: 30 * i, easing: 'cubic-bezier(.16,1,.3,1)', fill: 'backwards' });
});

/* A real controller lights up the drawing. Standard layout, read by this page only. */
const STANDARD = ['A', 'B', 'X', 'Y', 'LB', 'RB', 'LT', 'RT', 'VIEW', 'MENU', 'L3', , 'DUD', 'DUD', 'DLR', 'DLR'];
const FLIP = { A: 'B', B: 'A', X: 'Y', Y: 'X' };
const pressed = i => (state.pad === 'switch' || state.pad === 'bitdo') && FLIP[STANDARD[i]] || STANDARD[i];
let held = [], polling = false;
const poll = () => {
  const g = [...navigator.getGamepads()].find(p => p && p.connected && p.mapping === 'standard');
  if (!g) { polling = false; held = []; for (const c of $$('.cap', svg)) c.style.transform = ''; return; }
  g.buttons.forEach((b, i) => { const id = pressed(i); if (b.pressed && !held[i] && id) { pulse(id); $('#hello').textContent = `${spoken(id)}: ${jobWords(id)}`; } held[i] = b.pressed; });
  [['LS', 0], ['RS', 2]].forEach(([id, a]) => {
    const x = g.axes[a] || 0, y = g.axes[a + 1] || 0, far = Math.hypot(x, y) > .15, cap = $(`[data-d=${id}] .cap`, svg);
    cap.style.transform = far ? `translate(${x * 9}px,${y * 9}px)` : '';
    if (far && !held[id]) { light(id); $('#hello').textContent = `${spoken(id)}: ${jobWords(id)}`; }
    held[id] = far;
  });
  requestAnimationFrame(poll);
};
addEventListener('gamepadconnected', e => {
  const id = e.gamepad.id.toLowerCase();
  const pad = /2dc8|8bitdo/.test(id) ? 'bitdo' : /054c|dualsense|dualshock|playstation/.test(id) ? 'playstation' : /057e|switch|pro controller/.test(id) ? 'switch' : /045e|xbox/.test(id) ? 'xbox' : '';
  if (pad) { $(`[name=pad][value=${pad}]`).checked = true; choosePad(pad); }
  $('#hello').textContent = 'Controller found. Press anything on it.';
  if (!polling) { polling = true; poll(); }
});

/* Layers: the same stick, closer */
const LAYERS = {
  pointer: ['Pointer', 'Pointer up', 'Pointer down', 'Pointer left', 'Pointer right', 'Arrow keys'],
  scroll: ['Scroll', 'Scroll up', 'Scroll down', 'Scroll left', 'Scroll right', 'Previous, next Space'],
  volume: ['Volume', 'Louder', 'Quieter', '', '', 'Arrow keys'],
  apps: ['Apps', 'Previous window', 'Next window', 'Previous app', 'Next app', 'Arrow keys'],
  spaces: ['Spaces', 'Mission Control', 'This app’s windows', 'Space to the left', 'Space to the right', 'Arrow keys'],
};
const zoom = $('#zoom'), cap = $('#zoom .cap');
let tour = 0;
const lean = d => {
  zoom.dataset.lean = d || '';
  cap.style.transform = d ? `translate(${{ left: -9, right: 9 }[d] || 0}px,${{ up: -9, down: 9 }[d] || 0}px)` : '';
};
const setLayer = (name, walk = true) => {
  const l = LAYERS[name];
  ['up', 'down', 'left', 'right', 'dpad'].forEach((d, i) => {
    const b = $(`[data-lean="${d}"].dir`) || $('#dpad-job');
    $('.what', b).textContent = l[i + 1] || 'Nothing';
    zoom.classList.toggle('no-' + d, !l[i + 1]);
    if (b.matches('button')) b.disabled = !l[i + 1];
  });
  clearInterval(tour); lean('');
  if (!walk || calm.matches) return;
  const way = ['up', 'right', 'down', 'left'].filter(d => l[{ up: 1, down: 2, left: 3, right: 4 }[d]]);
  let i = 0;
  tour = setInterval(() => { lean(way[i++]); if (i > way.length) { clearInterval(tour); lean(''); } }, 380);
};
for (const r of $$('[name=layer]')) r.addEventListener('change', () => setLayer(r.value));
for (const b of $$('.dir')) {
  const on = () => { clearInterval(tour); lean(b.dataset.lean); };
  b.addEventListener('pointerenter', on); b.addEventListener('focus', on); b.addEventListener('click', on);
  b.addEventListener('pointerleave', () => lean('')); b.addEventListener('blur', () => lean(''));
}
$('#press-stick').addEventListener('click', () => {
  const all = $$('[name=layer]'), at = all.findIndex(r => r.checked), to = all[(at + 1) % all.length];
  to.checked = true; setLayer(to.value);
  if (!calm.matches) $('#zoom .press').animate([{ transform: 'scale(1)' }, { transform: 'scale(.93)' }, { transform: 'scale(1)' }], { duration: 220 });
  $('#layer-said').textContent = `${LAYERS[to.value][0]} layer`;
});
setLayer($('[name=layer]:checked').value, false);

/* Which remap wins: app counts 4, layer 2, controller 1, as in the app */
const rules = $('#rules'), RULES = $$('[data-rule]', rules);
const routes = () => {
  const box = rules.getBoundingClientRect(), key = $('#rule-key').getBoundingClientRect();
  const side = key.right < RULES[0].getBoundingClientRect().left;
  $('#rule-wires').innerHTML = RULES.map((r, i) => {
    const q = r.getBoundingClientRect(), y = q.top + q.height / 2 - box.top, x = q.left - box.left;
    const y0 = (key.top + key.bottom) / 2 - box.top + (side ? (i - 1.5) * 13 : 0), x0 = (side ? key.right : key.left + 22) - box.left - (side ? 8 : 0);
    const d = side ? `M${x0},${y0} H${x0 + 34} L${Math.min(x - 12, x0 + 34 + Math.abs(y - y0))},${y} H${x}` : `M${x0},${key.bottom - box.top - 4} V${y} H${x}`;
    return `<path d="${d}" class="${r.className}"/>`;
  }).sort((a, b) => a.includes('wins') - b.includes('wins')).join('');
};
const judge = () => {
  const pick = n => $(`[name=${n}]:checked`).value, at = { app: pick('app'), layer: pick('in-layer'), pad: pick('on-pad') };
  let best = null, top = -1;
  for (const r of RULES) {
    const [kind, value] = r.dataset.rule.split(':'), fits = kind === 'any' || at[kind] === value;
    const score = fits ? { any: 0, pad: 1, layer: 2, app: 4 }[kind] : -1;
    r.className = fits ? 'fits' : 'misses';
    if (score > top) { top = score; best = r; }
  }
  best.className = 'wins';
  for (const r of RULES) $('.verdict', r).textContent = r === best ? 'This one runs' : r.className === 'fits' ? 'Fits, but outranked' : 'Doesn’t apply';
  $('#ruling').textContent = `X does this now: ${$('.does', best).textContent}.`;
  routes();
};
for (const r of $$('[name=app],[name=in-layer],[name=on-pad]')) r.addEventListener('change', judge);
judge();
new ResizeObserver(routes).observe(rules);

/* The timing instrument. Presses are [down, up] in seconds; what the Mac does follows from them. */
const scope = $('#scope'), SPAN = 4;
const MODES = {
  hold: { say: 'Tap it for a right click. Hold it to jump to the last app.', eg: [[.45, .6], [1.7, 2.75]], slider: ['Counts as held after', .15, 1, .05, .3, v => v.toFixed(2) + ' s'] },
  lock: { say: 'Press once and the mouse button stays down. Press again to let go.', eg: [[.5, .65], [2.7, 2.85]] },
  repeat: { say: 'Keep holding and the key repeats, at your Mac’s own key repeat speed.', eg: [[.45, .55], [1.3, 3.2]] },
  slow: { say: 'The pointer slows down while you hold the button, for small targets.', eg: [[1, 2.9]], slider: ['Slow mode speed', 10, 80, 5, 35, v => v + '%'] },
};
let mode = 'hold', presses = [], zero = 0, live = 0, down = false, stopped = 0;
const setting = { hold: .3, slow: 35 };
const mac = (list, end) => {   // blocks of [from, to, height 0...1, words]
  const out = [];
  if (mode === 'slow') {
    let at = -9;
    for (const [a, b = end] of list) { out.push([at, a, 1, '']); out.push([a, b, setting.slow / 100, `${setting.slow}% speed`]); at = b; }
    out.push([at, end, 1, 'Full speed']);
    return out;
  }
  if (mode === 'lock') {
    for (let i = 0; i < list.length; i += 2) out.push([list[i][0], list[i + 1] ? list[i + 1][0] : end, 1, 'Mouse button down']);
    return out;
  }
  for (const [a, b] of list) {
    const stop = b ?? end;
    if (mode === 'hold') {
      if (stop - a >= setting.hold) out.push([a + setting.hold, a + setting.hold + .09, 1, 'Last app']);
      else if (b !== undefined) out.push([b, b + .09, 1, 'Right click']);
    } else for (let t = a, i = 0; t < Math.min(stop, a + 10) || !i; t += i++ ? .09 : .42) out.push([t, t + .045, 1, i ? '' : 'Backspace']);
  }
  return out;
};
const trace = (blocks, left, w, y0, h, base, open) => {
  const X = t => clamp((t - left) / SPAN * w, 0, w).toFixed(1);
  let d = `M0,${y0 - (base ? h : 0)}`;
  for (const [a, b, v] of blocks) if (b > left && a < left + SPAN) d += ` H${X(a)} V${(y0 - h * v).toFixed(1)} H${X(b)}` + (base || open && b === blocks[blocks.length - 1][1] ? '' : ` V${y0}`);
  return d;
};
const draw = () => {
  const w = scope.clientWidth, H = 250, own = presses.length > 0, t = live ? performance.now() / 1000 - zero : own ? stopped : SPAN, left = Math.max(0, t - SPAN);
  const list = own ? presses : MODES[mode].eg, end = t;
  const mine = list.map(([a, b = end]) => [a, b, 1, '']), its = mac(list, end);
  const X = v => (v - left) / SPAN * w;
  let s = '';
  for (let k = Math.ceil(left * 2); k <= (left + SPAN) * 2; k++) s += `<path class="tick${k % 2 ? '' : ' s'}" d="M${X(k / 2).toFixed(1)},14 V${H - 24}"/>`;
  if (mode === 'hold') for (const [a, b = end] of list) {
    const e = Math.min(a + setting.hold, end);
    if (e > left) s += `<rect class="wait" x="${Math.max(0, X(a)).toFixed(1)}" y="40" width="${Math.max(0, X(e) - Math.max(0, X(a))).toFixed(1)}" height="${H - 84}"/>`;
  }
  const flat = own ? Math.min(w, X(end)) : w;
  s += `<g><path class="you" d="${trace(mine, left, w, 100, 52)} H${flat}"/><path class="its" d="${trace(its, left, w, 206, 52, mode === 'slow', mode === 'lock' && list.length % 2)} H${flat}"/></g>`;
  let last = -99, row = 142;
  for (const [a, b, v, words] of its) if (words) {
    const x = clamp(X(Math.max(a, left)) + (mode === 'slow' || mode === 'lock' ? 10 : 0), 4, w - 110);
    if (b > left) { row = x - last > 96 || row === 122 ? 142 : 122; s += `<text x="${x.toFixed(1)}" y="${mode === 'slow' && v < 1 ? 206 - 52 * v - 10 : row}">${words}</text>`; last = x; }
  }
  scope.innerHTML = s;
  scope.setAttribute('viewBox', `0 0 ${w} ${H}`);
};
const loop = () => {
  draw();
  const t = performance.now() / 1000 - zero, last = presses.length ? presses[presses.length - 1][1] ?? t : 0;
  const locked = mode === 'lock' && presses.length % 2;
  if (down || t - last < (locked ? 20 : 2.2)) live = requestAnimationFrame(loop);
  else { stopped = t; live = 0; draw(); }   // leaves your own presses on the chart
};
const press = () => {
  if (down) return;
  const t = performance.now() / 1000;
  if (!live) { zero = t - .5; presses = []; }
  down = true; presses.push([t - zero]);
  $('#big').classList.add('down');
  if (!live) loop();
};
const release = () => {
  if (!down) return;
  down = false;
  const p = presses[presses.length - 1];
  p[1] = Math.max(p[0] + .03, performance.now() / 1000 - zero);
  $('#big').classList.remove('down');
  const held = p[1] - p[0];
  $('#scope-said').textContent = mode === 'hold' ? `Held for ${held.toFixed(2)} s: ${held >= setting.hold ? 'last app' : 'right click'}.`
    : mode === 'lock' ? (presses.length % 2 ? 'Mouse button is down. Press again to let go.' : 'Mouse button let go.')
    : mode === 'repeat' ? `Held for ${held.toFixed(2)} s: Backspace ${mac([p], p[1]).length === 1 ? 'once' : mac([p], p[1]).length + ' times'}.` : 'Back to full speed.';
};
const big = $('#big');
big.addEventListener('pointerdown', e => { if (e.button === 0) { big.setPointerCapture(e.pointerId); press(); } });
for (const t of ['pointerup', 'pointercancel', 'lostpointercapture', 'blur']) big.addEventListener(t, release);
big.addEventListener('contextmenu', e => e.preventDefault());
big.addEventListener('keydown', e => { if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); if (!e.repeat) press(); } });
big.addEventListener('keyup', e => { if (e.key === ' ' || e.key === 'Enter') release(); });
big.addEventListener('click', e => { if (e.detail === 0 && !down) { press(); setTimeout(release, 90); } });   // screen readers and switches
$('#hold-for-me').addEventListener('click', () => { if (down) return; press(); setTimeout(release, 1100); });
const slider = $('#scope-slider');
const setMode = m => {
  mode = m; cancelAnimationFrame(live); live = 0; presses = []; down = false; big.classList.remove('down');
  $('#mode-say').textContent = MODES[m].say; $('#scope-said').textContent = 'An example. Press the button to make your own.';
  const s = MODES[m].slider;
  $('#scope-tune').hidden = !s;
  if (s) { $('#scope-tune .name').textContent = s[0]; [slider.min, slider.max, slider.step] = [s[1], s[2], s[3]]; slider.value = setting[m]; $('#scope-tune output').textContent = s[5](setting[m]); slider.setAttribute('aria-valuetext', s[5](setting[m])); }
  draw();
};
slider.addEventListener('input', () => { setting[mode] = +slider.value; const s = MODES[mode].slider[5](+slider.value); $('#scope-tune output').textContent = s; slider.setAttribute('aria-valuetext', s); if (!live) draw(); });
for (const r of $$('[name=mode]')) r.addEventListener('change', () => setMode(r.value));
setMode($('[name=mode]:checked').value);
new ResizeObserver(() => { if (!live) draw(); }).observe(scope.parentNode);

/* The scroll curve, with the app's own arithmetic */
const curve = $('#curve');
const tune = () => {
  const v = n => +$('#t-' + n).value, dz = v('dead') / 100, k = v('curve'), top = v('top');
  const W = 560, H = 360, pts = [];
  for (let i = 0; i <= 80; i++) { const x = i / 80, t = Math.max(0, (x - dz) / (1 - dz)); pts.push(`${(x * W).toFixed(1)},${(H - Math.pow(t, k) * top / 6000 * H).toFixed(1)}`); }
  $('.plot', curve).setAttribute('d', 'M' + pts.join('L'));
  $('.dead', curve).setAttribute('width', dz * W);
  const half = Math.pow(Math.max(0, (.5 - dz) / (1 - dz)), k) * top, y = H - half / 6000 * H;
  $('.half', curve).setAttribute('d', `M${W / 2},${H} V${y} H0`);
  $('.at', curve).setAttribute('cy', y);
  const set = (n, text) => { $('#t-' + n).setAttribute('aria-valuetext', text); $(`[for=t-${n}] output`).textContent = text; };
  set('dead', v('dead') + '%'); set('curve', k.toFixed(1) + (k <= 1 ? ', linear' : k >= 3.5 ? ', precise' : '')); set('top', top.toLocaleString('en-US') + ' px/s');
  $('#half-speed').textContent = Math.round(half).toLocaleString('en-US');
};
for (const id of ['dead', 'curve', 'top']) $('#t-' + id).addEventListener('input', tune);
tune();
})();
