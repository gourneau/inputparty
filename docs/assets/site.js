// InputParty site. Everything on this page is a demonstration: nothing here touches your
// Mac, and a controller you connect is read by this page only, to play with the drawing.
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
const calm = matchMedia('(prefers-reduced-motion: reduce)'), roomy = matchMedia('(min-width: 67.5em)');   // as in site.css
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const mix = (a, b, t) => a + (b - a) * t;
const ease = t => 1 - Math.pow(1 - t, 4);
// One broken demo shouldn't take the others with it.
const part = (name, run) => { try { run(); } catch (e) { console.error('InputParty page:', name, e); if (name === 'hero') noToys(); } };

/* Jobs, all of them things InputParty can put on a button or a stick: name, note, group */
const JOBS = {
  none: ['Nothing yet'],
  left: ['Click', 'Press twice to double-click', 'Mouse'], right: ['Right click', 'Opens a menu', 'Mouse'], tab: ['New tab', '⌘T', 'Try one of these'],
  close: ['Close tab', '⌘W', 'Try one of these'], mission: ['Show all windows', 'Mission Control', 'Try one of these'], space: ['Space bar', 'Plays and pauses video', 'Try one of these'],
  lastapp: ['Last app', '⌘Tab', 'Try one of these'], esc: ['Escape', 'Backs out of things', 'Try one of these'],
  middle: ['Middle click', '', 'Mouse'], lock: ['Click and hold on', 'Drag lock', 'Mouse'], slow: ['Slow the pointer', 'While you hold it', 'Mouse'],
  back: ['Back', '⌘[', 'Keyboard'], fwd: ['Forward', '⌘]', 'Keyboard'], reload: ['Reload', '⌘R', 'Keyboard'], find: ['Find', '⌘F', 'Keyboard'],
  ret: ['Return', '', 'Keyboard'], bksp: ['Backspace', 'Can repeat', 'Keyboard'], copy: ['Copy', '⌘C', 'Keyboard'], paste: ['Paste', '⌘V', 'Keyboard'],
  undo: ['Undo', '⌘Z', 'Keyboard'], redo: ['Redo', '⇧⌘Z', 'Keyboard'], save: ['Save', '⌘S', 'Keyboard'], vfull: ['Full-screen video', 'F, in many players', 'Keyboard'], full: ['Full-screen window', '⌃⌘F', 'Keyboard'],
  desktop: ['Show the desktop', '', 'Mac'], expose: ['This app’s windows', 'App Exposé', 'Mac'], prevsp: ['Desktop to the left', 'Previous Space', 'Mac'], nextsp: ['Desktop to the right', 'Next Space', 'Mac'], nextwin: ['Next window', '⌘`', 'Mac'],
  scrollheld: ['Scroll while held', 'Let go to point again', 'The stick'], scrollgo: ['Switch to scrolling', '', 'The stick'],
};
const STICKS = {
  follow: ['Move the pointer', 'Press it in to scroll'], point: ['Always move the pointer', ''], scroll: ['Always scroll', ''], volume: ['Change the volume', ''], apps: ['Switch apps', ''], spaces: ['Switch desktops', ''],
};
const MODE = { next: ['Switch to scrolling', 'And back'] };   // the app's mode button
const PAIRS = {
  DLR: { arrows: ['Arrow keys', 'Left and right'], tabs: ['Switch tabs', '⌃Tab'], spaces: ['Switch desktops', ''], histo: ['Back and forward', ''], word: ['Word by word', '⌥← ⌥→'], none: ['Nothing yet'] },
  DUD: { arrows: ['Arrow keys', 'Up and down'], pages: ['Page up, page down', ''], ends: ['Top and bottom', 'Home and End'], none: ['Nothing yet'] },
};
// What a gamepad does the first time you use it with the app. The others are ideas.
const base = { LS: 'follow', RS: 'follow', L3: 'next', DLR: 'arrows', DUD: 'arrows', A: 'left', B: 'right', X: 'none', Y: 'none', LB: 'none', RB: 'none', LT: 'none', RT: 'none', VIEW: 'none', MENU: 'ret' };
const free = Object.fromEntries(Object.keys(base).map(k => [k, 'none']));
const SETUPS = {
  fresh: { app: 'web', jobs: base, key: ['LS', 'L3', 'A', 'B', 'Y'], cue: 'LS' },
  browse: { app: 'web', jobs: { ...base, RS: 'scroll', DLR: 'tabs', DUD: 'pages', X: 'close', Y: 'tab', LB: 'back', RB: 'fwd', LT: 'slow', RT: 'lastapp', VIEW: 'reload' }, key: ['LS', 'LB', 'DLR', 'A', 'X', 'Y', 'RS'], cue: 'Y', say: 'Tabs under your thumb.', hint: 'This one’s an idea. You’d set it up in the app, one button at a time.' },
  couch: { app: 'video', jobs: { ...base, RS: 'volume', A: 'space', B: 'esc', X: 'left', Y: 'vfull', VIEW: 'mission' }, names: { A: 'Play, pause', B: 'Leave full screen', DLR: 'Skip back, ahead', DUD: 'Volume up, down' }, key: ['LS', 'DLR', 'A', 'B', 'Y', 'RS'], cue: 'A', say: 'Lean back.', hint: 'An idea to set up in the app. It works in players that use these keys, and many do.' },
  one: { app: 'web', jobs: { ...free, LS: 'follow', L3: 'next', LB: 'left', LT: 'right', DLR: 'tabs', DUD: 'pages' }, key: ['LS', 'L3', 'LB', 'LT', 'DUD'], cue: 'LS', say: 'It’s all under your left hand.', hint: 'An idea to set up in the app. It can all be on the right instead.' },
};
SETUPS.oneProteus = { ...SETUPS.fresh, say: 'Built for this.', hint: 'Stick and buttons sit close enough for one hand, just as it comes.' };
const CONTROL = { LS: 'Left stick', RS: 'Right stick', L3: 'Left stick click', DLR: 'D-pad, left and right', DUD: 'D-pad, up and down' };
const ELEMENT = { L3: 'LS', DLR: 'DPAD', DUD: 'DPAD' };
const table = id => id === 'LS' || id === 'RS' ? STICKS : id === 'L3' ? MODE : PAIRS[id] || JOBS;

const state = { pad: 'xbox', setup: 'fresh', on: 'LS', layer: 'pointer', jobs: { ...base }, names: {}, all: false, picked: false };
const spoken = id => CONTROL[id] || PADS[state.pad].keys[id];
const jobName = id => id === 'L3' && state.layer === 'scroll' ? 'Switch to pointing' : state.names[id] || ((id === 'LS' || id === 'RS') && state.jobs[id] === 'follow' && state.layer === 'scroll' ? 'Scroll' : (table(id)[state.jobs[id]] || JOBS.none)[0]);
const chip = id => {
  if (state.pad === 'playstation' && FACE[id]) return `<svg viewBox="-13 -13 26 26" class="shape">${SHAPES[FACE[id]]}</svg>`;
  if (id === 'DLR' || id === 'DUD') return `<svg viewBox="-13 -13 26 26"><path class="arr" d="${id === 'DLR' ? 'M-9,0 l7,-5.500 v11z M9,0 l-7,-5.500 v11z' : 'M0,-9 l5.500,7 h-11z M0,9 l5.500,-7 h-11z'}"/></svg>`;
  if (id === 'LS' || id === 'RS') return `<svg viewBox="-13 -13 26 26"><circle r="9" class="o"/><circle r="4.500" class="arr"/></svg>`;
  if (id === 'L3') return `<svg viewBox="-13 -13 26 26"><path class="arr" d="M0,3 l-5.500,-7 h11z M-7,6 h14 v2.500 h-14z"/></svg>`;
  const t = PADS[state.pad].keys[id];
  return t === 'Minus' ? '−' : t === 'Plus' ? '+' : t;
};

let press = () => {}, onPad = [], live = { press: null, stick: null };

part('hero', () => {
/* The main drawing */
const stage = $('#stage'), svg = $('#drawing'), spot = $('#spot'), mac = new LittleMac($('#mac'));
const lists = { left: $('.labels.left'), right: $('.labels.right') };
const labels = {}, wires = {};
const NS = 'http://www.w3.org/2000/svg';

const paint = id => {
  const li = labels[id], name = jobName(id), who = spoken(id), printed = /^[A-Z]{1,2}$/.test(who) && !(state.pad === 'playstation' && FACE[id]);
  $('.chip', li).innerHTML = chip(id);
  $('small', li).textContent = printed || $('.chip', li).textContent === who ? '' : who;
  $('small', li).hidden = !$('small', li).textContent;
  $('.job', li).textContent = name;
  $('.label', li).setAttribute('aria-label', `${who}: ${name}`);
  $('.edit', li).setAttribute('aria-label', `Change ${who}`);
  const empty = state.jobs[id] === 'none';
  li.classList.toggle('empty', empty); wires[id].classList.toggle('empty', empty);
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
  const p = PADS[state.pad], box = stage.getBoundingClientRect(), q = spot.getBoundingClientRect();
  const s = Math.min((q.width - 8) / 570, q.height / 356) * p.scale;
  const cx = q.left - box.left + q.width / 2, cy = q.top - box.top + q.height * (state.pad === 'proteus' ? .42 : .47);
  const out = { cx, cy, s, el: {}, line: {}, top: {} };
  for (const id of [...BACK, ...FRONT]) { const a = p.at[id]; out.el[id] = a ? [...a, 1] : null; }
  if (roomy.matches) for (const side of ['left', 'right']) {
    const sign = side === 'left' ? -1 : 1;
    for (const [id, a, via, exit] of p[side]) {
      if (labels[id].hidden) continue;
      const px = v => [cx + v[0] * s, cy + v[1] * s], r = labels[id].getBoundingClientRect(), shift = labels[id]._dy || 0;
      const y = r.bottom - box.top - 1 - shift, x = (side === 'left' ? r.right : r.left) - box.left;
      out.top[id] = r.top - box.top - shift;
      const from = px(a), v = via.map(px), door = px([sign * p.edge, exit]);
      if (!v.length && Math.abs(y - door[1]) < 8) from[1] = door[1] = y;   // no tiny kinks
      const dx = Math.min(Math.abs(y - door[1]), Math.abs(x - door[0]));
      out.line[id] = [from, v[0] || from, v[1] || v[0] || from, door, [door[0] + sign * dx, y], [x, y]];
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
const setBody = d => { for (const q of ['.body', '.contour']) $('#shell ' + q).setAttribute('d', d); };
const settle = () => { cancelAnimationFrame(raf); raf = 0; for (const id in labels) { labels[id]._dy = 0; labels[id].style.transform = ''; } show(goal()); setBody(mirror(PADS[state.pad].body)); };

const setup = () => SETUPS[state.setup === 'one' && state.pad === 'proteus' ? 'oneProteus' : state.setup];
const order = () => {
  const p = PADS[state.pad], key = setup().key;
  for (const side of ['left', 'right']) {
    const have = p[side].map(l => l[0]);
    for (const [id] of PADS.xbox[side]) labels[id].hidden = !have.includes(id) || !(state.all || key.includes(id) || state.jobs[id] !== setup().jobs[id]);
    for (const id of have) lists[side].append(labels[id]);
  }
  const all = [...PADS.xbox.left, ...PADS.xbox.right].map(l => l[0]), have = [...p.left, ...p.right].map(l => l[0]);
  const away = all.filter(id => !have.includes(id) && state.jobs[id] !== 'none' && key.includes(id));
  $('#away').textContent = away.length ? `The Proteus drawn here has no ${away.map(spoken).join(', ').replace(/, ([^,]*)$/, ' or $1')}. Yours might.` : '';
};

/* What to try next, and what just happened. One step at a time. */
const words = { did: $('#did'), next: $('#next'), hint: $('#hint'), offer: $('#offer') };
const tell = (did, next, hint) => {
  if (did !== undefined && words.did.textContent !== did) words.did.textContent = did;
  if (next !== undefined && words.next.textContent !== next) words.next.textContent = next;
  if (hint !== undefined) words.hint.textContent = hint;
};
const offer = (...items) => {
  const had = words.offer.contains(document.activeElement);
  words.offer.textContent = '';
  for (const [text, run, quiet] of items) {
    const b = document.createElement('button');
    b.type = 'button'; b.className = 'button' + (quiet ? ' line' : ''); b.textContent = text;
    b.addEventListener('click', run); words.offer.append(b);
  }
  if (had && !items.length && !labels[state.on].hidden) $('.label', labels[state.on]).focus({ preventScroll: true });
};
const GIFTS = [['New tab', 'tab'], ['Show all windows', 'mission'], ['Last app', 'lastapp']];
let step = 0, missed = 0;
const lesson = did => {
  const n = id => PADS[state.pad].keys[id];
  const s = [
    ['LS', 'Push the stick.', 'Click the orange one. Or connect your own controller and use that. No download needed.'],
    ['A', `Now press ${n('A')}.`, 'That’s your click.'],
    ['L3', 'Press the stick in.', 'It clicks, like a button. Your thumb never leaves it.'],
    ['LS', 'Push it again.', 'Same stick. Now it scrolls.'],
    ['Y', `Now you pick. What should ${n('Y')} do?`, ''],
    ['Y', `Press ${n('Y')}.`, 'You just changed a button.'],
    [state.on, 'That’s the whole idea.', 'Every button works like this. Change any of them, or try one of the others here.'],
  ][step];
  if (step === 1 || step === 2) setLayer('pointer');
  tell(did, s[1], s[2]); light(s[0]);
  if (step === 4) offer(...GIFTS.map(([text, job]) => [text, () => { step = 5; give('Y', job); offer(); lesson(''); }]));
  else if (step === 6) offer(['Start again', () => chooseSetup('fresh'), true]);
  else offer();
};
// Did that press finish the step?
const advance = (id, did) => {
  if (state.setup !== 'fresh') return tell(did, 'Now try the others.');
  const kind = stickKind(id);
  if (step === 1 && state.jobs[id] === 'left' && /Nothing under/.test(did) && !missed++) return tell(did, undefined, `Push the stick until the pointer’s on the cuttlefish, then press ${spoken(id)}.`);
  const done = [kind === 'pointer' || kind === 'scroll', state.jobs[id] === 'left', id === 'L3' && state.layer === 'scroll', kind === 'scroll', false, id === 'Y', false][step];
  if (done) { step++; lesson(did); } else tell(did);
};

/* Pressing things */
const stickKind = id => ({ follow: state.layer, point: 'pointer' }[state.jobs[id]] || (id === 'LS' || id === 'RS' ? state.jobs[id] : ''));
const setLayer = to => { state.layer = to; mac.job(to === 'scroll' ? 'Scroll' : 'Pointer'); for (const id of ['LS', 'RS', 'L3']) paint(id); };
const LEAN = { up: [0, -9], down: [0, 9], left: [-9, 0], right: [9, 0] };
const cap = (id, x, y) => { const c = $(`[data-d=${id}] .cap`, svg); c.style.transform = x || y ? `translate(${x}px,${y}px)` : ''; };
const sink = (id, ms) => { const c = $(`[data-d=${ELEMENT[id] || id}]`, svg); c.classList.add('down'); if (ms) setTimeout(() => c.classList.remove('down'), ms); };
const pulse = id => {
  if (calm.matches || !now?.line[id]) return;
  const dot = $('.pulse', wires[id]);
  dot.style.offsetPath = `path("${$('.run', wires[id]).getAttribute('d')}")`;
  dot.animate([{ offsetDistance: '0%', opacity: 1 }, { offsetDistance: '100%', opacity: 1 }], { duration: 380, easing: 'cubic-bezier(.3,.2,.2,1)' });
};
press = (id, dir = 1, real = false) => {
  const job = state.jobs[id];
  light(id); pulse(id); if (!real) sink(id, 160);
  let did;
  if (id === 'LS' || id === 'RS') {
    const kind = stickKind(id);
    if (!real) { cap(id, ...(kind === 'pointer' ? [-7, -5] : LEAN[kind === 'volume' ? 'up' : 'down'])); setTimeout(() => cap(id), 320); }
    did = kind === 'pointer' ? mac.hop() : kind === 'scroll' ? mac.scroll(130, true) : kind ? mac.stick(kind, kind === 'volume' ? 'up' : 'right') : 'Nothing yet. Give it a job.';
  } else if (job === 'next') { setLayer(state.layer === 'scroll' ? 'pointer' : 'scroll'); did = state.layer === 'scroll' ? 'Click. Now the stick scrolls.' : 'Click. Now it moves the pointer.'; }
  else if (job === 'scrollgo') { setLayer('scroll'); did = 'Now the stick scrolls.'; }
  else if (job === 'scrollheld') did = 'While you hold it, the stick scrolls.';
  else if (job === 'slow') did = 'While you hold it, the pointer slows down.';
  else did = mac.do(id === 'DUD' && job === 'arrows' ? 'updown' : id === 'DLR' && job === 'spaces' ? (dir > 0 ? 'nextsp' : 'prevsp') : job, dir);
  if (did && words.did.textContent === did) words.did.textContent = '';   // so it's announced again
  advance(id, did);
};

// A line pulls back to its control, then runs out again to its new job.
const rerun = (id, wait = 0) => {
  const li = labels[id], text = $('.job', li).textContent;
  paint(id);
  const run = $('.run', wires[id]);
  if (calm.matches || li.hidden || !wires[id].getClientRects().length || $('.job', li).textContent === text) return;
  const n = run.getTotalLength();
  li.classList.add('swap');
  run.animate([{ strokeDasharray: `${n} ${n}`, strokeDashoffset: 0 }, { strokeDasharray: `${n} ${n}`, strokeDashoffset: n }], { duration: 170, delay: wait, easing: 'ease-in', fill: 'both' })
    .finished.then(a => {
      a.cancel(); li.classList.remove('swap');
      run.animate([{ strokeDasharray: `${n} ${n}`, strokeDashoffset: n }, { strokeDasharray: `${n} ${n}`, strokeDashoffset: 0 }], { duration: 420, easing: 'cubic-bezier(.16,1,.3,1)' });
    }, () => li.classList.remove('swap'));
};
let crossed = {}, owner = null;
const letGo = () => {   // a new setup, demo or controller ends whatever was held down
  state.slow = false; crossed = {};
  if (state.holding) { state.holding = false; setLayer('pointer'); }
  for (const c of $$('.c.down', svg)) c.classList.remove('down');
  cap('LS'); cap('RS');
  if (owner) for (const id of ['B', 'LS', 'RS']) owner(id, false, 0, 0, 0);
};
const give = (id, job, name) => {
  letGo(); state.jobs[id] = job; state.names[id] = name;
  order(); settle(); rerun(id); light(labels[id].hidden ? setup().cue : id);
};

const chooseSetup = name => {
  letGo();
  state.setup = name;
  $(`[name=setup][value=${name}]`).checked = true;
  const s = setup();
  state.jobs = { ...s.jobs }; state.names = { ...s.names };
  mac.reset(s.app); setLayer('pointer');
  order(); settle();
  let i = 0;
  for (const id in labels) rerun(id, 18 * i++);
  step = missed = 0;
  if (name === 'fresh') return lesson('');
  light(s.cue); offer();
  tell(s.say, s.cue === 'LS' ? 'Push the stick.' : `Press ${spoken(s.cue)}.`, s.hint);
};

const choosePad = pad => {
  if (pad === state.pad) return;
  letGo();
  const from = now, was = sample(state.pad);
  state.pad = pad;
  if (state.setup === 'one') { state.jobs = { ...setup().jobs }; tell(setup().say, 'Push the stick.', setup().hint); }
  order();
  for (const id in labels) paint(id);
  for (const c of $$('.c', svg)) if (FACE[c.dataset.d]) c.innerHTML = '<circle class="hit" r="23"/>' + face(pad, c.dataset.d);
  for (const g of $$('[data-detail]', svg)) g.classList.toggle('here', g.dataset.detail === pad);
  light(labels[state.on].hidden ? 'A' : state.on);
  for (const run of onPad) run();
  if (state.setup === 'fresh') lesson(); else if (state.setup !== 'one' && setup().cue !== 'LS') tell(setup().say, `Press ${spoken(setup().cue)}.`);
  const to = goal(), will = sample(pad);
  cancelAnimationFrame(raf);
  if (calm.matches || !from) return settle();
  const start = performance.now(), D = 520;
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

/* Choosing a job */
const picker = $('#picker');
let asked = 'A';
picker.addEventListener('close', () => $('.edit', labels[asked]).focus({ preventScroll: true }));
picker.addEventListener('click', e => { if (e.target === picker) picker.close(); });
const openPicker = id => {
  asked = id;
  const t = table(id), groups = {}, few = 'Try one of these';
  for (const k in t) if (k !== 'none') (groups[t[k][2] || ''] ||= []).push(k);
  if (t === JOBS) groups.Mouse.splice(2, 0);
  if (t.none) (groups.Nothing ||= []).push('none');
  $('#picker-title').textContent = id === 'L3' ? 'What should pressing the stick do?' : `What should ${CONTROL[id] ? 'the ' + spoken(id).split(',')[0].replace(/^[LR]/, m => m.toLowerCase()) : spoken(id)} do?`;
  $('#picker-note').textContent = t === JOBS ? 'A few of the choices. In the app you can record any shortcut.' : t === MODE ? 'In the app, any button can do this, and it can step through more than two.' : t === STICKS ? 'One stick can point while the other scrolls.' : 'In the app, each direction is a button of its own.';
  const list = $('#picker-list'), names = t === JOBS ? [few, ...Object.keys(groups).filter(g => g !== few)] : Object.keys(groups);
  list.textContent = '';
  let rest = null;
  names.forEach((g, i) => {
    const box = document.createElement('div');
    box.className = 'group'; box.setAttribute('role', 'group');
    if (g) { const h = document.createElement('h3'); h.textContent = g; h.id = 'g' + i; box.append(h); box.setAttribute('aria-labelledby', h.id); }
    for (const k of groups[g]) {
      const b = document.createElement('button');
      b.type = 'button'; b.innerHTML = '<span></span><small></small>';
      b.firstChild.textContent = t[k][0]; b.lastChild.textContent = t[k][1] || '';
      if (state.jobs[id] === k) b.setAttribute('aria-current', 'true');
      b.addEventListener('click', () => {
        const was = state.jobs[id], named = state.names[id];
        picker.close();
        if (was === k) return;
        give(id, k);
        const say = k === 'none' ? `${spoken(id)} does nothing now.` : `Done. It’s “${jobName(id)}” now.`;
        if (state.setup === 'fresh') step = 6;
        tell(say, k === 'none' ? 'Change it back any time.' : id === 'LS' || id === 'RS' ? `Push the ${spoken(id).toLowerCase()}.` : id === 'L3' ? 'Press the stick in.' : `Press ${spoken(id).replace(/^D/, 'the D').split(',')[0]}.`, '');
        offer(['Undo', () => { give(id, was, named); offer(); tell('Changed back.', `${spoken(id)}: ${jobName(id)}`, ''); }, true]);
      });
      box.append(b);
    }
    if (t === JOBS && i === 1) {   // six to begin with, the rest one press away
      rest = document.createElement('div'); rest.hidden = !names.slice(1).some(n => groups[n].includes(state.jobs[id]) && state.jobs[id] !== 'none');
      const more = document.createElement('button');
      more.type = 'button'; more.className = 'button line'; more.textContent = 'More jobs'; more.hidden = !rest.hidden;
      more.addEventListener('click', () => { rest.hidden = false; more.hidden = true; $('button', rest).focus(); });
      list.append(more, rest);
    }
    (rest || list).append(box);
  });
  picker.style.margin = '';
  picker.showModal();
  picker.scrollTop = 0;
  if (roomy.matches) picker.style.margin = labels[id].parentNode === lists.left ? 'auto 24px auto auto' : 'auto auto auto 24px';   // clear of the button being changed
  const at = $('[aria-current]', list);
  (at && !at.closest('[hidden]') ? at : $('.group button', list)).focus();
};

/* Build it */
svg.removeAttribute('viewBox');
for (const side of ['left', 'right']) {
  lists[side].textContent = '';
  for (const [id] of PADS.xbox[side]) {
    const li = document.createElement('li');
    li.innerHTML = '<button type="button" class="label"><span class="chip" aria-hidden="true"></span><span><small></small><span class="job"></span></span></button><button type="button" class="edit" aria-haspopup="dialog">Change</button>';
    $('.label', li).addEventListener('click', () => press(id));
    $('.edit', li).addEventListener('click', () => { light(id); openPicker(id); });
    if (id === 'LS' || id === 'RS') $('.label', li).addEventListener('keydown', e => {
      const d = { ArrowUp: [0, -1], ArrowDown: [0, 1], ArrowLeft: [-1, 0], ArrowRight: [1, 0] }[e.key];
      if (!d || e.altKey || e.metaKey || e.ctrlKey) return;
      e.preventDefault(); steer(id, d[0], d[1], .05); cap(id, d[0] * 9, d[1] * 9); clearTimeout(li._t); li._t = setTimeout(() => cap(id), 160);
    });
    if (id === 'LS' || id === 'RS') $('.label', li).addEventListener('keyup', () => { crossed[id] = false; });
    labels[id] = li;
    const g = document.createElementNS(NS, 'g');
    g.setAttribute('class', 'wire');
    g.innerHTML = '<path class="run"/><circle class="end" r="3.500"/><circle class="pulse" r="7"/>';
    $('#wires').append(g);
    wires[id] = g;
  }
}
for (const el of $$('.c', svg)) if (FACE[el.dataset.d]) el.insertAdjacentHTML('afterbegin', '<circle class="hit" r="23"/>');

/* A stick held over: dragged here, or on a real controller. dt is in seconds. */
const steer = (id, x, y, dt) => {
  const kind = stickKind(id), far = Math.min(1, Math.hypot(x, y));
  if (!kind || kind === 'none') return;
  let did;
  if (kind === 'pointer') { const v = (state.slow ? 90 : 330) * far * dt; did = mac.move(x * v, y * v); }
  else if (kind === 'scroll') did = Math.abs(y) > .15 ? mac.scroll(y * far * 420 * dt) : undefined;
  else if (kind === 'volume') did = Math.abs(y) > .15 ? mac.loud(-y * 60 * dt) : undefined;
  else if (!crossed[id] && far > .6) { crossed[id] = true; did = mac.stick(kind, Math.abs(x) > Math.abs(y) ? (x > 0 ? 'right' : 'left') : y > 0 ? 'down' : 'up'); }
  if (did && state.on !== id && !(state.setup === 'fresh' && step < 6)) light(id);
  if (did) advance(id, did);
};
let drag = null;
const pull = last => t => {
  if (!drag) return;
  if (drag.moved) steer(drag.id, drag.x, drag.y, Math.min(.05, (t - last) / 1000));
  requestAnimationFrame(pull(t));
};
for (const el of $$('.c', svg)) {
  const id = el.dataset.d;
  if (id === 'LS' || id === 'RS') {
    el.addEventListener('pointerdown', e => { if (e.button || drag) return; el.setPointerCapture(e.pointerId); drag = { id, x: 0, y: 0, x0: e.clientX, y0: e.clientY }; svg.classList.add('live'); requestAnimationFrame(pull(performance.now())); });
    el.addEventListener('pointermove', e => {
      if (!drag || drag.id !== id) return;
      const dx = (e.clientX - drag.x0) / 34, dy = (e.clientY - drag.y0) / 34, d = Math.max(1, Math.hypot(dx, dy));
      if (Math.hypot(dx, dy) > .18) drag.moved = true;
      drag.x = dx / d; drag.y = dy / d; if (drag.moved) cap(id, drag.x * 11, drag.y * 11);
    });
    const end = e => { if (!drag || drag.id !== id) return; const { moved } = drag; drag = null; crossed = {}; svg.classList.remove('live'); cap(id); if (!moved && e.type === 'pointerup') press(id === 'LS' && (state.on === 'L3' || state.setup === 'fresh' && step === 2) ? 'L3' : id); };
    for (const t of ['pointerup', 'pointercancel', 'lostpointercapture']) el.addEventListener(t, end);
  } else el.addEventListener('click', e => {
    if (id !== 'DPAD') return press(id);
    const r = el.getBoundingClientRect(), x = e.clientX - r.left - r.width / 2, y = e.clientY - r.top - r.height / 2;
    Math.abs(x) >= Math.abs(y) ? press('DLR', Math.sign(x) || 1) : press('DUD', Math.sign(y) || 1);
  });
}
$('#mac').addEventListener('click', e => {   // your own mouse, on the drawn Mac
  const r = $('#mac svg').getBoundingClientRect();
  mac.at((e.clientX - r.left) / r.width * 480, (e.clientY - r.top) / r.height * 304);
  tell('Ha. Yes, your mouse still works.'); mac.do('left');
});

order();
for (const id in labels) paint(id);
settle(); lesson('');
let wide = 0;
new ResizeObserver(() => { const w = stage.clientWidth + stage.clientHeight * (raf ? 0 : 1); if (w !== wide) { wide = w; if (!raf) settle(); } }).observe(stage, { box: 'border-box' });
roomy.addEventListener('change', settle);
document.fonts?.ready.then(settle);
// Stacked on a small screen, a tapped choice would change things out of view. Keys keep their place.
let tapped = false;
addEventListener('pointerdown', () => { tapped = true; }, true); addEventListener('keydown', () => { tapped = false; }, true);
const reveal = () => { const say = $('.say'); if (tapped && !roomy.matches && say.getBoundingClientRect().top < 0) say.scrollIntoView({ block: 'start', behavior: calm.matches ? 'auto' : 'smooth' }); };
for (const r of $$('[name=pad]')) r.addEventListener('change', () => { state.picked = true; choosePad(r.value); reveal(); });
for (const r of $$('[name=setup]')) r.addEventListener('change', () => { chooseSetup(r.value); reveal(); });
$('#all').addEventListener('click', e => {
  state.all = !state.all;
  stage.classList.toggle('all', state.all);
  e.currentTarget.textContent = state.all ? 'Show just a few' : 'Show every button';
  order(); if (labels[state.on].hidden) light(setup().cue); settle();
});
{ // a reload can bring back other choices than the ones drawn
  const p = $('[name=pad]:checked'), s = $('[name=setup]:checked');
  if (p && p.value !== 'xbox') choosePad(p.value);
  if (s && s.value !== 'fresh') chooseSetup(s.value);
}

/* A real controller plays too. Standard layout, read by this page only. */
const STANDARD = ['A', 'B', 'X', 'Y', 'LB', 'RB', 'LT', 'RT', 'VIEW', 'MENU', 'L3', 'R3', 'DUD', 'DUD', 'DLR', 'DLR'];
const FLIP = { A: 'B', B: 'A', X: 'Y', Y: 'X' };
const name = i => (state.pad === 'switch' || state.pad === 'bitdo') && FLIP[STANDARD[i]] || STANDARD[i];
const held = new Map();
let polling = 0, last = 0;
const pads = () => [...navigator.getGamepads()].filter(p => p && p.connected && p.mapping === 'standard');
// Which demo the controller plays: the one in the middle of the window.
const facing = () => { const el = document.elementFromPoint(innerWidth / 2, innerHeight / 2)?.closest('.block'); return el && live[el.id] || null; };
const poll = t => {
  const all = pads(), dt = Math.min(.05, (t - last) / 1000); last = t;
  for (const i of [...held.keys()]) if (!all.some(g => g.index === i)) { held.delete(i); letGo(); }
  if (!all.length) { polling = 0; owner = null; svg.classList.remove('live'); return; }
  const there = facing();
  if (there !== owner) { letGo(); owner = there; }
  for (const g of all) {
    const was = held.get(g.index) || {}; held.set(g.index, was);
    g.buttons.forEach((b, i) => {
      if (b.pressed === !!was[i]) return;
      was[i] = b.pressed;
      const id = name(i);
      if (there) return there(id, b.pressed);
      if (!id) return;
      if (id === 'R3') { if (b.pressed) tell('That one isn’t in this drawing, but the app can give it a job.'); return; }
      if (state.jobs[id] === 'slow') state.slow = b.pressed;
      if (state.jobs[id] === 'scrollheld') { state.holding = b.pressed; setLayer(b.pressed ? 'scroll' : 'pointer'); }
      const el = $(`[data-d=${ELEMENT[id] || id}]`, svg); el.classList.toggle('down', b.pressed);
      if (b.pressed) press(id, i === 12 || i === 14 ? -1 : 1, true);
    });
    [['LS', 0], ['RS', 2]].forEach(([id, a]) => {
      const x = g.axes[a] || 0, y = g.axes[a + 1] || 0, far = Math.hypot(x, y) > .15;
      if (there) { if (far !== !!was[id] || far) there(id, far, x, y, dt); was[id] = far; return; }
      if (far) { cap(id, x * 10, y * 10); steer(id, x, y, dt); } else if (was[id]) { cap(id); crossed[id] = false; }
      was[id] = far;
    });
  }
  polling = requestAnimationFrame(poll);
};
addEventListener('gamepadconnected', e => {
  const g = e.gamepad, id = g.id.toLowerCase();
  if (g.mapping !== 'standard') return tell('Your browser sees your controller, but can’t tell its buttons apart.', undefined, 'That’s only this page. The app reads controllers through macOS. You can still click around here.');
  const pad = /2dc8|8bitdo/.test(id) ? 'bitdo' : /(^|vendor: ?)0?54c|dualsense|dualshock|playstation/.test(id) ? 'playstation' : /(^|vendor: ?)0?57e|switch|pro controller/.test(id) ? 'switch' : /(^|vendor: ?)0?45e|xbox/.test(id) ? 'xbox' : '';
  if (pad && !state.picked) { $(`[name=pad][value=${pad}]`).checked = true; choosePad(pad); }
  tell('Found your controller. Use it.', undefined, 'It works on the demos further down, too.');
  svg.classList.add('live');
  if (!polling) { last = performance.now(); polling = requestAnimationFrame(poll); }
});
addEventListener('gamepaddisconnected', () => { if (!pads().length) tell('Your controller’s gone. You can still click around.'); });
});

/* Button names further down the page follow the controller you chose */
part('names', () => {
  const put = () => { for (const el of $$('[data-key]')) {
    const id = el.dataset.key, ps = state.pad === 'playstation';
    if (ps && el.closest('.round')) el.innerHTML = `<svg viewBox="-13 -13 26 26" class="shape" aria-hidden="true">${SHAPES[FACE[id]]}</svg><span class="sr"></span>`;
    else el.textContent = PADS[state.pad].keys[id];
  }
  $('#press-x').setAttribute('aria-label', 'Press ' + PADS[state.pad].keys.X); };
  onPad.push(put); put();
});

/* The stick, one layer at a time */
part('stick', () => {
  const mac = new LittleMac($('#stick-mac')), told = $('#stick-told'), cap = $('#press-stick .cap');
  const NAMES = { pointer: 'Pointer', scroll: 'Scroll', volume: 'Volume', apps: 'Apps', spaces: 'Desktops' };
  const START = { pointer: 'Moves the pointer.', scroll: 'Scrolls the page.', volume: 'Up is louder. Down is quieter.', apps: 'Left and right go from app to app. Up and down go between an app’s windows.', spaces: 'Moves between desktops, and shows all your windows.' };
  const kind = () => $('[name=layer]:checked').value;
  const lean = (x, y) => { cap.style.transform = x || y ? `translate(${x * 9}px,${y * 9}px)` : ''; };
  const change = () => { mac.reset(); mac.job(NAMES[kind()]); told.textContent = START[kind()]; };
  const next = () => { const to = $(`[name=layer][value=${kind() === 'scroll' ? 'pointer' : 'scroll'}]`); to.checked = true; change(); told.textContent = `Click. ${START[to.value]}`; };
  const push = dir => { lean({ left: -1, right: 1 }[dir] || 0, { up: -1, down: 1 }[dir] || 0); setTimeout(lean, 260); told.textContent = mac.stick(kind(), dir); };
  for (const r of $$('[name=layer]')) r.addEventListener('change', change);
  for (const b of $$('.dir')) b.addEventListener('click', () => push(b.dataset.lean));
  $('#press-stick').addEventListener('click', next);
  change(); told.textContent = 'Push it a way, or press it in the middle.';
  let over = false;
  live.stick = (id, down, x, y, dt) => {
    if (id === 'L3' && down) return next();
    if (id !== 'LS' && id !== 'RS') return;
    lean(down ? x : 0, down ? y : 0);
    if (!down) { over = false; return; }
    if (kind() === 'pointer') mac.move(x * 330 * dt, y * 330 * dt);
    else if (kind() === 'scroll') mac.scroll(y * 420 * dt);
    else if (kind() === 'volume') mac.loud(-y * 60 * dt);
    else if (!over && Math.hypot(x, y) > .6) { over = true; told.textContent = mac.stick(kind(), Math.abs(x) > Math.abs(y) ? (x > 0 ? 'right' : 'left') : y > 0 ? 'down' : 'up'); }
  };
});

/* One button, two apps, and which remap wins: app counts 4, layer 2, controller 1, as in the app */
part('apps', () => {
  const mac = new LittleMac($('#apps-mac')), told = $('#apps-told');
  const x = () => PADS[state.pad].keys.X, front = () => $('[name=front]:checked').value;
  const start = () => { mac.reset(front()); mac.tabs = ['Octopus', 'Bread', 'Cuttlefish']; mac.tab = 1; mac.show(); };
  const enter = () => { start(); told.textContent = `Press ${x()}.`; };
  const go = () => { if (front() === 'web' && mac.tabs[0] === 'New tab') start(); told.textContent = mac.do(front() === 'web' ? 'close' : 'mission'); };
  for (const r of $$('[name=front]')) r.addEventListener('change', enter);
  $('#press-x').addEventListener('click', go);
  enter();
  live.apps = (id, down) => { if (id === 'X' && down) go(); };
  const RULES = $$('[data-rule]');
  const judge = () => {
    const pick = n => $(`[name=${n}]:checked`).value, at = { app: pick('app'), layer: pick('in-layer'), pad: pick('on-pad') };
    let best = null, top = -1;
    for (const r of RULES) {
      const [kind, value] = r.dataset.rule.split(':'), fits = kind === 'any' || at[kind] === value, score = fits ? { any: 0, pad: 1, layer: 2, app: 4 }[kind] : -1;
      r.className = fits ? 'fits' : 'misses';
      if (score > top) { top = score; best = r; }
    }
    best.className = 'wins';
    for (const r of RULES) $('.verdict', r).textContent = r === best ? 'This one’s used' : r.className === 'fits' ? 'Fits too, but another is closer' : 'Not right now';
    $('#ruling').textContent = `Right now, ${x()} is “${$('.does', best).textContent}”.`;
  };
  for (const r of $$('[name=app],[name=in-layer],[name=on-pad]')) r.addEventListener('change', judge);
  judge();
  onPad.push(() => {   // quietly: the change was made further up the page
    const said = [told, $('#ruling')];
    for (const e of said) e.setAttribute('aria-live', 'off');
    judge(); enter();
    setTimeout(() => { for (const e of said) e.removeAttribute('aria-live'); }, 500);
  });
});

/* Easier on your hands. Presses are [down, up] in seconds; what the Mac does follows from them. */
part('hands', () => {
const mac = new LittleMac($('#hands-mac')), scope = $('#scope'), told = $('#scope-said'), ring = $('#ring'), helper = $('#hold-for-me'), SPAN = 4;
const MODES = {
  lock: { app: 'files', say: 'Press once to pick up the photo.', eg: [[.5, .65], [2.7, 2.85]] },
  slow: { app: 'web', say: 'Hold it, and watch the pointer.', help: 'Hold it for me', eg: [[1, 2.9]], slider: ['Speed in slow mode', 10, 80, 5, 35, v => v + '%', 'Slower', 'Faster'] },
  hold: { app: 'web', say: 'Tap it. Then try holding it.', help: 'Hold it for me', eg: [[.45, .6], [1.7, 2.75]], slider: ['Counts as held after', .15, 1, .05, .3, v => v.toFixed(2) + ' s', 'Sooner', 'Later'] },
  repeat: { app: 'notes', say: 'Hold it to rub out the note.', help: 'Hold it for me', eg: [[.45, .55], [1.3, 3.2]] },
};
let mode = 'lock', presses = [], zero = 0, running = 0, down = false, stopped = 0, timer = 0, done = 0, dir = 1, before = 0, had = 0;
const setting = { hold: .3, slow: 35 };
const outcome = (list, end) => {   // blocks of [from, to, height 0...1, words]
  const out = [];
  if (mode === 'slow') {
    let at = -9;
    for (const [a, b = end] of list) { out.push([at, a, 1, '']); out.push([a, b, setting.slow / 100, `${setting.slow}% speed`]); at = b; }
    out.push([at, end, 1, 'Full speed']);
    return out;
  }
  if (mode === 'lock') { for (let i = 0; i < list.length; i += 2) out.push([list[i][0], list[i + 1] ? list[i + 1][0] : end, 1, 'Mouse button down']); return out; }
  for (const [a, b] of list) {
    const stop = b ?? end;
    if (mode === 'hold') {
      if (stop - a >= setting.hold) out.push([a + setting.hold, a + setting.hold + .09, 1, 'Last app']);
      else if (b !== undefined) out.push([b, b + .09, 1, 'Right click']);
    } else for (let t = a, i = 0; t < Math.min(stop, a + 10) || !i; t += i++ ? .09 : .42) out.push([t, t + .045, 1, i ? '' : 'Backspace']);
  }
  return out;
};
const trace = (blocks, left, w, y0, h, high, open) => {
  const X = t => clamp((t - left) / SPAN * w, 0, w).toFixed(1);
  let d = `M0,${y0 - (high ? h : 0)}`;
  for (const [a, b, v] of blocks) if (b > left && a < left + SPAN) d += ` H${X(a)} V${(y0 - h * v).toFixed(1)} H${X(b)}` + (high || open && b === blocks[blocks.length - 1][1] ? '' : ` V${y0}`);
  return d;
};
const draw = () => {
  const w = scope.clientWidth;
  if (!w) return;   // the timing is folded away
  const HH = 250, own = presses.length > 0, t = running ? performance.now() / 1000 - zero : own ? stopped : SPAN, left = Math.floor(Math.max(0, t - .001) / SPAN) * SPAN * (own ? 1 : 0);   // a full chart starts again at the left
  const list = own ? presses : MODES[mode].eg, end = t;
  const mine = list.map(([a, b = end]) => [a, b, 1, '']), its = outcome(list, end), X = v => (v - left) / SPAN * w;
  let s = '';
  for (let k = left * 2; k <= (left + SPAN) * 2; k++) s += `<path class="tick${k % 2 ? '' : ' s'}" d="M${X(k / 2).toFixed(1)},14 V${HH - 24}"/>`;
  if (mode === 'hold') for (const [a, b = end] of list) {
    const e = Math.min(a + setting.hold, end);
    if (e > left) s += `<rect class="wait" x="${Math.max(0, X(a)).toFixed(1)}" y="40" width="${Math.max(0, X(e) - Math.max(0, X(a))).toFixed(1)}" height="${HH - 84}"/>`;
  }
  const flat = own ? clamp(X(end), 0, w) : w;
  s += `<path class="you" d="${trace(mine, left, w, 100, 52)} H${flat}"/><path class="its" d="${trace(its, left, w, 206, 52, mode === 'slow', mode === 'lock' && list.length % 2)} H${flat}"/>`;
  let was = -99, row = 142;
  for (const [a, b, v, text] of its) if (text && b > left) {
    const x = clamp(X(Math.max(a, left)) + (mode === 'slow' || mode === 'lock' ? 10 : 0), 4, w - 110);
    row = x - was > 96 || row === 122 ? 142 : 122; was = x;
    s += `<text x="${x.toFixed(1)}" y="${mode === 'slow' && v < 1 ? 206 - 52 * v - 10 : row}">${text}</text>`;
  }
  scope.innerHTML = s; scope.setAttribute('viewBox', `0 0 ${w} ${HH}`);
};
const loop = () => {
  const t = performance.now() / 1000 - zero, p = presses[presses.length - 1], held = t - p[0];
  if (mode === 'hold' && down) {
    ring.style.strokeDasharray = `${Math.min(100, held / setting.hold * 100)} 100`;
    if (held >= setting.hold && !done) { done = 1; mac.do('lastapp'); told.textContent = 'Held: the last app.'; }
  }
  if (mode === 'repeat' && down) { const n = outcome([p], t).length; while (done < n) { done++; mac.do('bksp'); } }
  if (mode === 'slow' && !calm.matches) { const v = 260 * (down ? setting.slow / 100 : 1) * (t - before); if (mac.px + v * dir > 450) dir = -1; if (mac.px + v * dir < 20) dir = 1; mac.at(mac.px + v * dir, 170); }
  before = t;
  if (!calm.matches || !running) draw();
  if (down || t - (p[1] ?? t) < 2.2) running = requestAnimationFrame(loop);
  else { stopped = t; running = 0; draw(); }   // leaves your own presses on the chart
};
const jump = far => { if (mac.px + far * dir > 450 || mac.px + far * dir < 20) dir = -dir; mac.at(mac.px + far * dir, 170); };   // reduced motion: steps instead
const push = () => {
  if (down) return;
  const t = performance.now() / 1000;
  if (!running && !(mode === 'lock' && presses.length % 2)) { zero = t - .5; presses = []; before = .5; }
  down = true; done = 0; had = mac.text.length; presses.push([t - zero]);
  $('#big').classList.add('down');
  if (mode === 'lock') {
    const picked = presses.length % 2;
    picked ? mac.lift() : mac.drop();
    $('#big').setAttribute('aria-pressed', !!picked);
    told.textContent = picked ? 'Picked up. No need to hold on.' : 'Dropped.';
  } else if (mode === 'slow') { if (calm.matches) jump(120 * setting.slow / 100); told.textContent = calm.matches ? 'Slowed: a small step.' : 'Slow and steady.'; }
  if (!running) loop();
};
const release = () => {
  if (!down) return;
  down = false; clearTimeout(timer); ring.style.strokeDasharray = '';
  const p = presses[presses.length - 1];
  p[1] = Math.max(p[0] + .03, performance.now() / 1000 - zero);
  $('#big').classList.remove('down');
  const held = p[1] - p[0];
  if (mode === 'hold') { if (held < setting.hold) { mac.do('right'); told.textContent = 'Tapped: a right click.'; } else if (!done) { mac.do('lastapp'); told.textContent = 'Held: the last app.'; } }
  else if (mode === 'repeat') { const n = outcome([p], p[1]).length; while (done < n) { done++; mac.do('bksp'); } const gone = had - mac.text.length; told.textContent = !mac.text ? 'The whole note’s gone.' : `${gone === 1 ? 'One letter' : gone + ' letters'} gone.`; if (!mac.text) setTimeout(() => { if (mode === 'repeat' && !down) mac.reset('notes'); }, 900); }
  else if (mode === 'slow') { if (calm.matches) jump(120); told.textContent = calm.matches ? 'Full speed: the same push goes further.' : 'Back to full speed.'; }
};
const big = $('#big');
big.addEventListener('pointerdown', e => { if (e.button === 0) { big.setPointerCapture(e.pointerId); push(); } });
for (const t of ['pointerup', 'pointercancel', 'lostpointercapture', 'blur']) big.addEventListener(t, release);
big.addEventListener('contextmenu', e => e.preventDefault());
big.addEventListener('keydown', e => { if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); if (!e.repeat) push(); } });
big.addEventListener('keyup', e => { if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); release(); } });
big.addEventListener('click', e => { if (e.detail === 0 && !down) { push(); timer = setTimeout(release, 90); } });   // screen readers and switches
helper.addEventListener('click', () => { if (down) return; push(); timer = setTimeout(release, 1300); });
live.hands = (id, on) => { if (id === 'B') on ? push() : release(); };
const slider = $('#scope-slider');
const setMode = m => {
  mode = m; cancelAnimationFrame(running); clearTimeout(timer); running = 0; presses = []; down = false; big.classList.remove('down'); ring.style.strokeDasharray = '';
  m === 'lock' ? big.setAttribute('aria-pressed', 'false') : big.removeAttribute('aria-pressed');
  mac.reset(MODES[m].app); if (m === 'files') mac.file(110, 130);
  told.textContent = MODES[m].say; helper.hidden = !MODES[m].help;
  const s = MODES[m].slider;
  $('#scope-tune').hidden = !s;
  if (s) {
    $('#scope-tune label').textContent = s[0]; [slider.min, slider.max, slider.step] = [s[1], s[2], s[3]]; slider.value = setting[m]; slider.dataset.by = s[3]; slider.dataset.less = s[6]; slider.dataset.more = s[7];
    slider.dispatchEvent(new Event('named')); show();
  }
  draw();
};
const show = () => { const s = MODES[mode].slider[5](+slider.value); $('#scope-tune output').textContent = s; slider.setAttribute('aria-valuetext', s); };
slider.addEventListener('input', () => { setting[mode] = +slider.value; show(); if (!running) draw(); });
for (const r of $$('[name=mode]')) r.addEventListener('change', () => setMode(r.value));
const label = () => big.setAttribute('aria-label', `${PADS[state.pad].keys.B} button`);
label(); onPad.push(label);
setMode($('[name=mode]:checked').value);
new ResizeObserver(() => { if (!running) draw(); }).observe(scope.parentNode);
});

/* Scrolling, with the app's own arithmetic */
part('feel', () => {
  const mac = new LittleMac($('#feel-mac')), told = $('#feel-told'), curve = $('#curve');
  mac.job('Scroll');
  const v = n => +$('#t-' + n).value;
  const speed = x => Math.pow(Math.max(0, (x - v('dead') / 100) / (1 - v('dead') / 100)), v('curve')) * v('top');
  const tune = () => {
    const pts = [];
    for (let i = 0; i <= 80; i++) pts.push(`${(i * 7).toFixed(1)},${(360 - speed(i / 80) / 6000 * 360).toFixed(1)}`);
    $('.plot', curve).setAttribute('d', 'M' + pts.join('L')); $('.dead', curve).setAttribute('width', v('dead') * 5.6);
    const set = (n, text) => { $('#t-' + n).setAttribute('aria-valuetext', text); $(`output[for=t-${n}]`).textContent = text; };
    set('dead', v('dead') + '%'); set('curve', v('curve').toFixed(1)); set('top', v('top').toLocaleString('en-US') + ' px/s');
  };
  let raf = 0;
  const roll = x => {
    cancelAnimationFrame(raf);
    const px = speed(x), t0 = performance.now(), D = 1100;
    told.textContent = `${x < 1 ? 'Easy does it' : 'Off it goes'}: ${Math.round(px).toLocaleString('en-US')} px a second.`;
    if (mac.y > 340) { mac.y = 0; mac.show(); }
    if (calm.matches) return mac.scroll(px * .3);
    let was = t0;
    const go = t => { mac.scroll(px * .3 * Math.max(0, t - was) / 1000); was = t; if (t - t0 < D) raf = requestAnimationFrame(go); };
    raf = requestAnimationFrame(go);
  };
  for (const b of $$('[data-push]')) b.addEventListener('click', () => roll(+b.dataset.push));
  live.feel = (id, on, x, y, dt) => { if ((id === 'LS' || id === 'RS') && on) mac.scroll(Math.sign(y) * speed(Math.min(1, Math.abs(y))) * .3 * dt); };
  for (const id of ['dead', 'curve', 'top']) $('#t-' + id).addEventListener('input', tune);
  tune();
});

/* Plus and minus beside every slider, so nothing needs a drag */
part('sliders', () => {
  for (const r of $$('input[type=range]')) {
    const row = document.createElement('div'); row.className = 'slide-row';
    const lab = r.labels[0], said = document.createElement('span'); lab.id ||= r.id + '-l'; said.className = 'sr'; said.setAttribute('role', 'status'); r.replaceWith(row); row.after(said);
    const make = (sign, d) => { const b = document.createElement('button'); b.type = 'button'; b.setAttribute('aria-describedby', lab.id); b.innerHTML = `<svg viewBox="-9 -9 18 18" aria-hidden="true"><path d="${d}"/></svg>`; b.addEventListener('click', () => { r.value = +r.value + sign * r.dataset.by; r.dispatchEvent(new Event('input')); said.textContent = r.getAttribute('aria-valuetext'); }); return b; };
    const less = make(-1, 'M-7,0 H7'), more = make(1, 'M-7,0 H7 M0,-7 V7');
    const name = () => { less.setAttribute('aria-label', r.dataset.less || 'Less'); more.setAttribute('aria-label', r.dataset.more || 'More'); };
    r.addEventListener('named', name); name();
    row.append(less, r, more);
  }
});

/* Getting it: what happens after the click, or a way to your Mac from a phone */
part('download', () => {
  const phone = /iPhone|iPad|iPod|Android/.test(navigator.userAgent) || (/Mac/.test(navigator.platform) && navigator.maxTouchPoints > 1);
  for (const a of $$('[data-get]')) {
    const box = $('[data-got]', a.closest('section'));
    if (phone) {
      a.textContent = 'Send this to my Mac';
      a.addEventListener('click', async e => {
        e.preventDefault();
        const url = $('link[rel=canonical]').href;
        try {
          if (navigator.share) return await navigator.share({ title: 'InputParty', url });
          await navigator.clipboard.writeText(url); box.innerHTML = '<p><b>Link copied.</b> Open it on your Mac.</p>';
        } catch (err) { if (err.name !== 'AbortError') box.innerHTML = `<p>On your Mac, go to <b>${url.replace('https://', '')}</b></p>`; }
      });
    } else a.addEventListener('click', () => {
      box.innerHTML = '<p><b>InputParty is downloading.</b></p><ol><li>Look in your Downloads folder. If you see InputParty.zip, double-click it.</li><li>Move InputParty to Applications and open it.</li><li>Setup takes it from there.</li></ol>';
    });
  }
});
document.documentElement.classList.add('ready');
})();
