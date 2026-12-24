// The little Mac on this page. It's a drawing: it acts out what a button would do, and
// touches nothing on your real one. Every method returns the sentence that says what happened.
window.LittleMac = (() => {
'use strict';
const W = 480, H = 304, calm = matchMedia('(prefers-reduced-motion: reduce)');
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
let count = 0;

const FISH = `<g class="fish">
  <path class="fin" d="M-104,0 C-98,-54 18,-60 58,-30 C66,-18 66,18 58,30 C18,60 -98,54 -104,0Z"/>
  <path class="arm" d="M82,-13 C98,-26 110,-24 122,-34 M87,-7 C104,-16 114,-12 128,-20 M89,0 C106,-4 114,2 130,-2 M87,7 C104,14 114,10 128,17 M82,13 C98,25 108,22 120,33"/><path class="arm thin" d="M89,-3 C120,-14 134,-2 160,-12 M89,4 C120,14 134,4 158,14"/>
  <path class="skin" d="M-92,0 C-84,-42 18,-48 52,-24 C62,-26 86,-20 90,0 C86,20 62,26 52,24 C18,48 -84,42 -92,0Z"/>
  <path class="mark" d="M-66,-20 C-56,-6 -56,6 -66,20 M-42,-29 C-30,-10 -30,10 -42,29 M-16,-33 C-4,-12 -4,12 -16,33 M10,-32 C22,-12 22,12 10,32 M34,-27 C42,-12 42,12 34,27"/>
  <circle class="eye" cx="68" cy="-6" r="9"/><path class="pupil" d="M63,-8 q2.500,6 5,1 q2.500,5 5,-1"/>
</g>`;
const bars = (y, widths) => widths.map((w, i) => `<rect class="bar" x="54" y="${y + i * 16}" width="${w}" height="7" rx="3.500"/>`).join('');
const PAGES = {
  Cuttlefish: `<rect class="sea" x="30" y="68" width="420" height="140"/><g transform="translate(228,138)">${FISH}</g>
    <text class="big" x="54" y="244">Cuttlefish</text><text x="54" y="270">Changes color in a blink. Click it.</text>
    ${bars(290, [360, 330, 350, 210])}<text class="mid" x="54" y="386">Three hearts</text>${bars(402, [340, 360, 240])}
    <text class="mid" x="54" y="484">W-shaped pupils</text>${bars(500, [360, 320, 350, 180])}
    <text class="mid" x="54" y="600">The end. Nice scrolling.</text>`,
  Octopus: `<text class="big" x="54" y="116">Octopus</text><text x="54" y="142">Also three hearts. Show-off.</text>${bars(164, [360, 340, 350, 330, 360, 200])}`,
  Bread: `<text class="big" x="54" y="116">Bread</text><text x="54" y="142">Flour, water, salt, patience.</text>${bars(164, [340, 360, 320, 350, 240])}`,
  'New tab': `<rect class="field" x="100" y="150" width="280" height="38" rx="19"/><text class="soft" x="122" y="174">Where to?</text>`,
};
const LONGEST = 372;   // how far the cuttlefish page scrolls

return class LittleMac {
  constructor(host, { app = 'web' } = {}) {
    const id = 'mac' + ++count;
    host.innerHTML = `<svg class="mac" viewBox="0 0 ${W} ${H}" aria-hidden="true" focusable="false">
      <defs><clipPath id="${id}s"><rect x="6" y="6" width="468" height="292" rx="9"/></clipPath><clipPath id="${id}p"><path d="M30,68 H450 V282 Q450,290 442,290 H38 Q30,290 30,282Z"/></clipPath></defs>
      <rect class="bezel" width="${W}" height="${H}" rx="15"/>
      <g clip-path="url(#${id}s)"><rect class="wall" x="6" y="6" width="468" height="292"/>
        <g class="slide spaces">
          <g class="slide win notes"><rect class="pane" x="150" y="64" width="270" height="190" rx="9"/><path class="line" d="M150,92 H420"/><g class="dots3"><circle cx="164" cy="78" r="4"/><circle cx="177" cy="78" r="4"/><circle cx="190" cy="78" r="4"/></g><text class="mid" x="212" y="84">Notes</text><text class="mid typed" x="168" y="126"></text>${[150, 172, 194, 216].map((y, i) => `<rect class="bar" x="168" y="${y}" width="${[220, 190, 208, 120][i]}" height="7" rx="3.500"/>`).join('')}</g>
          <g class="slide win web"><rect class="pane tabsbar" x="30" y="40" width="420" height="250" rx="9"/><g class="dots3"><circle cx="45" cy="54" r="4"/><circle cx="58" cy="54" r="4"/><circle cx="71" cy="54" r="4"/></g><g class="tabs"></g><g clip-path="url(#${id}p)"><rect class="paper" x="30" y="68" width="420" height="222"/><g class="page"></g></g><rect class="edge" x="30" y="40" width="420" height="250" rx="9"/></g>
          <g class="slide win video"><rect class="film" x="30" y="40" width="420" height="250" rx="9"/><g transform="translate(240,150)"><g class="swim">${FISH}</g></g><path class="go" d="M226,128 L262,150 L226,172Z"/><path class="track" d="M60,268 H420"/><path class="track done" d="M60,268 H420" pathLength="100"/></g>
          <g class="files"><g class="folder" transform="translate(330,120)"><path d="M0,10 Q0,4 6,4 H28 L36,14 H78 Q84,14 84,20 V64 Q84,70 78,70 H6 Q0,70 0,64Z"/><text x="42" y="90" text-anchor="middle">Keep</text></g><g class="file"><path d="M-22,-28 H10 L22,-16 V28 H-22Z M10,-28 V-16 H22"/><text y="48" text-anchor="middle">Photo</text></g></g>
          <g class="far"><rect class="pane" x="600" y="80" width="230" height="150" rx="9"/><text class="big" x="624" y="134">Desktop 2</text><text x="624" y="162">Same Mac, more room.</text></g>
        </g>
        <rect class="menubar" x="6" y="6" width="468" height="24"/><text class="name" x="20" y="23"></text><g class="stickjob"><circle cx="376" cy="18" r="6.500"/><circle class="in" cx="376" cy="18" r="3"/><text x="388" y="23">Pointer</text></g>
        <g class="menu"><rect width="118" height="78" rx="7"/><text x="14" y="23">Back</text><text x="14" y="46">Copy</text><text x="14" y="69">Reload</text></g>
        <g class="volume"><rect x="150" y="232" width="180" height="44" rx="12"/><path class="spk" d="M166,248 h7 l9,-8 v28 l-9,-8 h-7z"/><path class="track" d="M196,254 H314"/><path class="track done" d="M196,254 H314" pathLength="100"/></g>
        <g class="key"><rect x="140" y="118" width="200" height="56" rx="12"/><text x="240" y="153" text-anchor="middle"></text></g>
        <g class="pointer"><circle class="ping" r="16"/><path d="M0,0 V23 L6,18 L10,27 L14.500,25 L10.500,16.500 H18.500Z"/></g>
      </g></svg>`;
    this.svg = host.firstChild;
    this.home = app;
    this.reset(app);
  }
  $(q) { return this.svg.querySelector(q); }
  reset(app = this.home) {
    Object.assign(this, { app, back: false, tabs: ['Cuttlefish', 'Bread'], tab: 0, y: 0, skin: 0, desk: 0, vol: 50, seen: 30, playing: false, full: false, mission: false, bare: false, hops: 0, text: 'Buy snacks', carrying: false });
    this.px = 392; this.py = 246;
    this.shut(); this.show(); this.at(this.px, this.py); this.job('Pointer');
    this.file(110, 130);
    return this;
  }
  show() {
    const c = this.svg.classList;
    for (const a of ['web', 'notes', 'video', 'files']) c.toggle('app-' + a, a === this.app);
    c.toggle('playing', this.playing); c.toggle('full', this.full); c.toggle('mission', this.mission); c.toggle('bare', this.bare);
    this.$('.name').textContent = { web: 'Safari', notes: 'Notes', video: 'Video', files: 'Finder' }[this.app];
    this.$('.spaces').style.transform = `translateX(${this.desk * -W}px)`;
    const w = Math.min(118, 356 / this.tabs.length);
    this.$('.tabs').innerHTML = this.tabs.map((t, i) => `<g class="tab${i === this.tab ? ' now' : ''}" transform="translate(${84 + i * w},44)"><path d="M0,24 V8 Q0,0 8,0 H${w - 12} Q${w - 4},0 ${w - 4},8 V24Z"/>${w > 58 ? `<text x="11" y="18">${t}</text>` : ''}</g>`).join('');
    const page = this.tabs[this.tab];
    if (this.page !== page) { this.page = page; this.$('.page').innerHTML = PAGES[page]; this.y = 0; }
    this.$('.page').style.transform = `translateY(${-this.y}px)`;
    const f = this.$('.page .fish'); if (f) f.setAttribute('class', 'fish skin' + this.skin);
    this.$('.video .done').style.strokeDasharray = `${this.seen} 100`;
    this.$('.volume .done').style.strokeDasharray = `${this.vol} 100`;
    this.$('.typed').textContent = this.text;
  }
  job(name) { this.$('.stickjob text').textContent = name; }
  at(x, y, glide) {
    this.px = clamp(x, 10, 462); this.py = clamp(y, 10, 284);
    const p = this.$('.pointer');
    p.classList.toggle('glide', !!glide);
    p.style.transform = `translate(${this.px}px,${this.py}px)`;
    if (this.carrying) this.file(this.px - 4, this.py + 2, glide);
  }
  file(x, y, glide) { const f = this.$('.file'); f.classList.toggle('glide', !!glide); f.classList.remove('gone'); f.classList.toggle('held', !!this.carrying); f.style.transform = `translate(${x}px,${y}px)`; }
  flash(q, ms) { const e = this.$(q); e.classList.add('up'); clearTimeout(e._t); e._t = setTimeout(() => e.classList.remove('up'), ms); }
  shut() { this.$('.menu').classList.remove('up'); this.$('.key').classList.remove('up'); this.menuUp = false; }
  key(text) { this.$('.key text').textContent = text; this.flash('.key', 1300); }
  ping() { if (!calm.matches) this.$('.ping').animate([{ transform: 'scale(.3)', opacity: 1 }, { transform: 'scale(1.500)', opacity: 0 }], { duration: 420, easing: 'ease-out' }); }
  windows() { this.mission = this.bare = false; this.desk = 0; }

  /* The stick */
  hop() {   // one press of "move the pointer": on to the next thing worth clicking
    const to = this.app === 'web' ? [[236, 138], [84 + Math.min(118, 356 / this.tabs.length) * 1.5, 56], [330, 236]] : [[236, 138], [330, 200], [130, 90]];
    this.at(...to[this.hops++ % to.length], true);
    return 'The pointer moved.';
  }
  move(dx, dy) { this.at(this.px + dx, this.py + dy); return 'The pointer is moving.'; }
  scroll(d, jump) {
    if (this.page !== 'Cuttlefish' || this.app !== 'web') { this.app = 'web'; this.windows(); this.tab = Math.max(0, this.tabs.indexOf('Cuttlefish')); if (!this.tabs.includes('Cuttlefish')) this.tabs[this.tab] = 'Cuttlefish'; this.show(); }
    const was = this.y;
    if (jump && d > 0 && this.y >= LONGEST) this.y = 0; else this.y = clamp(this.y + d, 0, LONGEST);
    this.$('.page').classList.toggle('glide', !!jump);
    this.show();
    return this.y > was ? 'The page scrolled down.' : this.y < was ? 'The page scrolled up.' : 'That’s as far as it goes.';
  }
  loud(d) { this.vol = clamp(this.vol + d, 0, 100); this.show(); this.flash('.volume', 1300); return `Volume ${d > 0 ? 'up' : 'down'}.`; }
  stick(kind, dir) {   // one push in one direction: up, down, left or right
    this.shut();
    const x = { left: -1, right: 1 }[dir] || 0, y = { up: -1, down: 1 }[dir] || 0;
    if (kind === 'pointer') { this.at(this.px + x * 90, this.py + y * 60, true); return `The pointer moved ${dir}.`; }
    if (kind === 'scroll') return x ? 'Scrolls sideways, on pages wide enough.' : this.scroll(y * 120, true);
    if (kind === 'volume') return x ? 'Nothing here. Up and down do the work.' : this.loud(-y * 12);
    if (kind === 'apps') return x ? this.do('lastapp') : `Goes to the ${y > 0 ? 'next' : 'previous'} window of the same app.`;
    return this.do({ up: 'mission', down: 'expose', left: 'prevsp', right: 'nextsp' }[dir]);
  }

  /* What a button does */
  do(job, dir) {
    const menu = this.menuUp; this.shut();
    if (!['mission', 'expose', 'desktop', 'prevsp', 'nextsp'].includes(job) && !['follow', 'none'].includes(job)) this.windows();
    const say = (text, key) => { this.show(); if (key) this.key(key); return text; };
    switch (job) {
      case 'left': case 'lock': {
        this.ping();
        if (this.app === 'web') {
          const w = Math.min(118, 356 / this.tabs.length), i = Math.floor((this.px - 84) / w);
          if (this.py > 40 && this.py < 68 && i >= 0 && i < this.tabs.length) { this.tab = i; return say(`You clicked the ${this.page === this.tabs[i] ? 'same' : 'other'} tab.`); }
          if (this.page === 'Cuttlefish' && Math.hypot((this.px - 228) / 1.7, this.py + this.y - 138) < 72) { this.skin = (this.skin + 1) % 4; return say('Click! It changed color.'); }
        }
        if (this.app === 'video') { this.playing = !this.playing; return say(this.playing ? 'Click. It’s playing.' : 'Click. It’s paused.'); }
        return say(menu ? 'Click. The menu closed.' : 'Click! Nothing under the pointer, though.');
      }
      case 'right': { this.ping(); const m = this.$('.menu'); m.style.transform = `translate(${Math.min(this.px + 6, 350)}px,${Math.min(this.py + 6, 214)}px)`; m.classList.add('up'); this.menuUp = true; this.show(); return 'Right click. A menu opened.'; }
      case 'middle': this.ping(); return say('Middle click.', 'Middle click');
      case 'tab': this.app = 'web'; if (this.tabs.length > 5) this.tabs.splice(1, 4); this.tabs.push('New tab'); this.tab = this.tabs.length - 1; return say('A new tab opened.');
      case 'close': this.app = 'web'; this.tabs.splice(this.tab, 1); if (!this.tabs.length) this.tabs = ['New tab']; this.tab = Math.min(this.tab, this.tabs.length - 1); return say('The tab closed.');
      case 'back': case 'fwd': this.app = 'web'; this.tabs[this.tab] = job === 'back' ? 'Octopus' : 'Cuttlefish'; return say(job === 'back' ? 'Back a page.' : 'Forward a page.');
      case 'reload': this.app = 'web'; if (!calm.matches) this.$('.page').animate([{ opacity: 0 }, { opacity: 1 }], 500); return say('The page reloaded.');
      case 'tabs': this.app = 'web'; this.tab = (this.tab + (dir < 0 ? this.tabs.length - 1 : 1)) % this.tabs.length; return say(this.tabs.length > 1 ? 'On to the next tab.' : 'Only one tab open.');
      case 'pages': return this.scroll((dir || 1) * 190, true);
      case 'ends': return this.scroll((dir || 1) * 999, true);
      case 'arrows': case 'histo': case 'word':
        if (this.app === 'video') { this.seen = clamp(this.seen + (dir || 1) * 8, 2, 98); return say((dir || 1) > 0 ? 'Skipped ahead.' : 'Skipped back.'); }
        return say(job === 'word' ? 'One word along.' : job === 'histo' ? 'Back or forward a page.' : 'An arrow key.', job === 'word' ? '⌥ →' : (dir || 1) > 0 ? '→' : '←');
      case 'updown': if (this.app === 'video') return this.loud((dir || 1) * -8); return this.scroll((dir || 1) * 50, true);
      case 'space': if (this.app === 'video') { this.playing = !this.playing; return say(this.playing ? 'It’s playing.' : 'Paused.'); } return this.scroll(190, true);
      case 'vfull': case 'full': this.full = this.app === 'video' ? !this.full : false; return say(this.app === 'video' ? (this.full ? 'The video fills the screen.' : 'Back to a window.') : 'The window fills the screen.', this.app === 'video' ? '' : 'Full screen');
      case 'esc': { const was = this.full; this.full = false; return say(was ? 'Left full screen.' : 'Escape.', was ? '' : 'esc'); }
      case 'mission': this.mission = !this.mission; this.bare = false; return say(this.mission ? 'All your windows, side by side.' : 'Back to where you were.');
      case 'expose': this.mission = !this.mission; this.bare = false; return say('Every window of this app.');
      case 'desktop': this.bare = !this.bare; this.mission = false; return say(this.bare ? 'Windows out of the way.' : 'Windows back.');
      case 'nextsp': case 'prevsp': this.desk = job === 'nextsp' ? 1 : 0; this.mission = this.bare = false; return say(this.desk ? 'The desktop on the right.' : 'The desktop on the left.');
      case 'lastapp': case 'nextwin': this.app = this.app === 'notes' ? 'web' : 'notes'; return say(this.app === 'notes' ? 'Now you’re in Notes.' : 'Now you’re in Safari.');
      case 'bksp': this.text = this.text.slice(0, -1); return say('One letter gone.', '⌫');
      case 'none': return 'Nothing yet. Give it a job.';
      default: { const k = { ret: 'return', copy: '⌘C', paste: '⌘V', undo: '⌘Z', redo: '⇧⌘Z', save: '⌘S', find: '⌘F', f13: 'F13' }[job] || job; return say({ ret: 'Return.', copy: 'Copied.', paste: 'Pasted.', undo: 'Undone.', redo: 'Redone.', save: 'Saved.', find: 'Find.' }[job] || `${k}.`, k); }
    }
  }

  /* Picking something up with one press, and dropping it with another */
  lift() { this.app = 'files'; this.show(); this.file(110, 130); this.at(114, 128); this.ping(); this.carrying = true; requestAnimationFrame(() => this.carrying && this.at(366, 158, true)); }
  drop() { this.carrying = false; this.ping(); this.at(372, 160); const f = this.$('.file'); f.classList.add('gone'); }
};
})();
