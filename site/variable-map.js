// Interactive map of exposure and phenotype groups of the three atlases (About page).
(() => {
  // Validated categorical order (dataviz reference palette). Groups ranked 1–8 by size take the
  // full hue, 9–16 a light tint of the same hue, smaller groups a neutral; every box is labelled
  // in the list and on hover, so color is never the only cue.
  const HUES = ['#257de0', '#f47230', '#00b894', '#f2a600', '#ee7fac', '#008a17', '#6a4ce2', '#ec4647'];
  const TINTS = ['#9dc8f7', '#f9b48f', '#86dcc9', '#f6cf73', '#f5bad2', '#7fc48a', '#b3a4f0', '#f4a1a1'];
  const REST = '#c9d2da';
  const INK = '#1F2D3A';
  const css = `
.variable-map{font-size:13px;color:${INK};min-width:0}
.vm-controls{display:flex;flex-wrap:wrap;align-items:center;gap:10px 14px;margin-bottom:12px}
.vm-seg{display:inline-flex;border:1px solid #C9D3DD;border-radius:7px;overflow:hidden}
.variable-map .vm-seg button{border:0!important;border-radius:0!important;background:#fff!important;padding:6px 14px!important;font:inherit;font-size:13.5px;color:#3D4B57!important;cursor:pointer;margin:0}
.variable-map .vm-seg button+button{border-left:1px solid #C9D3DD!important}
.variable-map .vm-seg button[aria-pressed="true"]{background:${INK}!important;color:#fff!important}
.vm-total{color:#5B6875;font-size:13.5px}
.vm-total b{color:${INK};font-weight:600}
.vm-body{display:grid;grid-template-columns:minmax(0,1.75fr) minmax(300px,1fr);gap:20px;align-items:start}
.vm-tree{position:relative;width:100%;height:620px;user-select:none}
.vm-tree svg{display:block;width:100%;height:100%}
.vm-tree rect{cursor:pointer;transition:opacity .15s}
.vm-tree g:hover rect{filter:brightness(1.06)}
.vm-tree g.dim rect{opacity:.28}
.vm-tree g.on rect{stroke:${INK};stroke-width:2.5}
.vm-tree text{pointer-events:none;font-size:12.5px;font-weight:500}
.vm-tree text.n{font-size:11.5px;font-weight:400;opacity:.85}
.vm-tip{position:absolute;z-index:5;pointer-events:none;background:#fff;border:1px solid #DDE4EA;border-radius:7px;box-shadow:0 6px 18px rgba(31,45,58,.16);padding:9px 11px;max-width:300px;font-size:12.5px;line-height:1.45}
.vm-tip b{display:block;font-size:13px;margin-bottom:2px}
.vm-tip .muted,.variable-map .muted{color:#5B6875}
.vm-tip ul{margin:4px 0 0;padding-left:16px}
.vm-side{display:flex;flex-direction:column;height:620px;min-width:0}
.vm-side input{border:1px solid #C9D3DD;border-radius:7px;padding:7px 10px;font:inherit;font-size:13px;width:100%}
.vm-crumb{display:flex;flex-wrap:wrap;align-items:baseline;gap:4px 10px;margin:10px 0 6px;font-size:13px}
.vm-crumb strong{font-size:13.5px}
.vm-crumb .dot{display:inline-block;width:10px;height:10px;border-radius:3px;margin-right:2px}
.variable-map .vm-link{background:none!important;border:0!important;padding:0!important;color:#2F7EB5!important;cursor:pointer;font:inherit;font-size:13px}
.variable-map .vm-link:hover{text-decoration:underline}
.vm-list{list-style:none;margin:0;padding:0;overflow-y:auto;flex:1;border-top:1px solid #EEF1F4}
.vm-list li{display:grid;grid-template-columns:minmax(0,1fr) auto;gap:3px 10px;align-items:center;padding:6px 4px;border-bottom:1px solid #EEF1F4;cursor:pointer}
.vm-list li:hover,.vm-list li.on{background:#F5F7FA}
.vm-list .bar{grid-column:1/3;height:5px;border-radius:3px;background:#EEF1F4;overflow:hidden}
.vm-list .bar i{display:block;height:100%;border-radius:3px}
.vm-list .id{font-family:ui-monospace,Menlo,monospace;font-size:11px;color:#5B6875}
.vm-list .tag{font-size:11.5px;color:#5B6875;grid-column:1/3}
.vm-list .cnt{font-variant-numeric:tabular-nums;color:#3D4B57}
@media(max-width:991px){.vm-body{grid-template-columns:1fr}.vm-tree{height:420px}.vm-side{height:440px}}`;

  function siteRoot() {
    let w = window;
    for (let i = 0; i < 5; i++) {
      try { if (w.knhanesSiteRoot) return w.knhanesSiteRoot; } catch (e) { break; }
      if (w === w.parent) break;
      w = w.parent;
    }
    return null;
  }
  const esc = s => String(s).replace(/[&<>"]/g, c => ({'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;'}[c]));
  const fmt = n => n.toLocaleString('en-US');
  const colorOf = rank => rank < 8 ? HUES[rank] : rank < 16 ? TINTS[rank - 8] : REST;
  // Dark text where white would fall below 3:1.
  function textOn(hex) {
    const lin = c => { c /= 255; return c <= .03928 ? c / 12.92 : ((c + .055) / 1.055) ** 2.4; };
    const [r, g, b] = [1, 3, 5].map(i => lin(parseInt(hex.slice(i, i + 2), 16)));
    const L = .2126 * r + .7152 * g + .0722 * b;
    return 1.05 / (L + .05) >= 3 ? '#fff' : INK;
  }
  function wrap(text, maxChars, maxLines) {
    // Greedy word wrap; stops at the first cut and ends that line with an ellipsis.
    const words = text.split(/\s+/), lines = [];
    let line = '', cut = false;
    for (const w of words) {
      const next = line ? `${line} ${w}` : w;
      if (next.length <= maxChars) { line = next; continue; }
      if (!line || lines.length === maxLines - 1) { line = next; cut = true; break; }
      lines.push(line); line = w;
      if (w.length > maxChars) { cut = true; break; }
    }
    if (cut) line = line.slice(0, Math.max(maxChars - 1, 2)).replace(/[\s,;:&-]+$/, '') + '…';
    lines.push(line);
    return lines;
  }

  // Squarified treemap (Bruls et al.) on values sorted in decreasing order.
  function squarify(items, x, y, w, h) {
    const out = [];
    const total = items.reduce((s, d) => s + d.value, 0);
    const scale = w * h / total;
    let rest = items.map(d => ({d, a: d.value * scale}));
    while (rest.length) {
      const side = Math.min(w, h);
      let row = [rest[0]], best = worst(row, side), i = 1;
      while (i < rest.length) {
        const next = worst(row.concat(rest[i]), side);
        if (next > best) break;
        row.push(rest[i]); best = next; i++;
      }
      rest = rest.slice(i);
      const sum = row.reduce((s, r) => s + r.a, 0);
      if (w >= h) {
        const cw = sum / h; let cy = y;
        row.forEach(r => { const rh = r.a / cw; out.push({d: r.d, x, y: cy, w: cw, h: rh}); cy += rh; });
        x += cw; w -= cw;
      } else {
        const rh = sum / w; let cx = x;
        row.forEach(r => { const rw = r.a / rh; out.push({d: r.d, x: cx, y, w: rw, h: rh}); cx += rw; });
        y += rh; h -= rh;
      }
    }
    return out;
    function worst(row, side) {
      const s = row.reduce((t, r) => t + r.a, 0);
      const mx = Math.max(...row.map(r => r.a)), mn = Math.min(...row.map(r => r.a));
      return Math.max(side * side * mx / (s * s), s * s / (side * side * mn));
    }
  }

  function openVariable(cohort, type, id) {
    const tab = {exposure: 'Browse By Exposure', phenotype: 'Browse By Phenotype', group: 'Browse by Exposure Group'}[type];
    const msg = {cohort, type, id, nonce: Date.now()};
    if (window.Shiny?.setInputValue) { window.Shiny.setInputValue('atlas_map_open', msg, {priority: 'event'}); return; }
    if (typeof window.knhanesOpen === 'function' && window.knhanesOpen(msg, tab)) return;
    const base = siteRoot() || location.href.split(/[?#]/)[0];
    location.href = `${base.split(/[?#]/)[0]}?cohort=${encodeURIComponent(cohort)}&${type}=${encodeURIComponent(id)}`;
  }

  function mount(el, data) {
    const current = document.getElementById('cohort')?.value;
    const state = {cohort: data.cohorts.some(c => c.id === current) ? current : data.cohorts[0].id, kind: 'exposures', group: null, query: ''};
    el.innerHTML = `
      <div class="vm-controls">
        <div class="vm-seg" role="group" aria-label="Cohort">${data.cohorts.map(c => `<button type="button" data-cohort="${c.id}">${esc(c.name)}</button>`).join('')}</div>
        <div class="vm-seg" role="group" aria-label="Variable type"><button type="button" data-kind="exposures">Exposures</button><button type="button" data-kind="phenotypes">Phenotypes</button></div>
        <span class="vm-total"></span>
      </div>
      <div class="vm-body">
        <div class="vm-tree"><svg role="img"></svg><div class="vm-tip" hidden></div></div>
        <div class="vm-side">
          <input type="search" placeholder="Search variables by name or ID" aria-label="Search variables">
          <div class="vm-crumb"></div>
          <ul class="vm-list"></ul>
        </div>
      </div>`;
    const svg = el.querySelector('svg'), tip = el.querySelector('.vm-tip'), tree = el.querySelector('.vm-tree');
    const list = el.querySelector('.vm-list'), crumb = el.querySelector('.vm-crumb'), input = el.querySelector('input');
    const cohort = () => data.cohorts.find(c => c.id === state.cohort);
    // Groups ranked by size; the rank fixes each group's color in the treemap and the list.
    const ranked = () => cohort()[state.kind].map(g => g).sort((a, b) => b.vars.length - a.vars.length || a.name.localeCompare(b.name));
    const total = () => ranked().reduce((s, g) => s + g.vars.length, 0);
    const vtype = () => state.kind === 'exposures' ? 'exposure' : 'phenotype';

    function drawTree() {
      const W = tree.clientWidth || 700, H = tree.clientHeight || 620;
      svg.setAttribute('viewBox', `0 0 ${W} ${H}`);
      const gs = ranked();
      const cells = squarify(gs.map((g, rank) => ({g, rank, value: g.vars.length})), 0, 0, W, H);
      svg.setAttribute('aria-label', `${cohort().name} ${state.kind}: ${gs.length} groups, ${fmt(total())} variables`);
      svg.innerHTML = cells.map((c, i) => {
        const {g, rank} = c.d, gap = 1.5, fill = colorOf(rank), ink = textOn(fill);
        const w = Math.max(c.w - 2 * gap, 0), h = Math.max(c.h - 2 * gap, 0), x = c.x + gap, y = c.y + gap;
        let label = '';
        if (w > 44 && h > 30) {
          const maxLines = Math.max(1, Math.min(3, Math.floor((h - 22) / 15)));
          const lines = wrap(g.name, Math.floor((w - 14) / 7), maxLines);
          label = lines.map((l, k) => `<text x="${x + 8}" y="${y + 18 + 15 * k}" fill="${ink}">${esc(l)}</text>`).join('') +
            (h > 22 + 15 * lines.length ? `<text class="n" x="${x + 8}" y="${y + 18 + 15 * lines.length}" fill="${ink}">${fmt(g.vars.length)}</text>` : '');
        }
        const cls = state.group ? (state.group === g.name ? 'on' : 'dim') : '';
        return `<g data-i="${i}" class="${cls}"><rect x="${x}" y="${y}" width="${w}" height="${h}" rx="4" fill="${fill}"/>${label}</g>`;
      }).join('');
      svg.querySelectorAll('g').forEach(node => {
        const g = cells[+node.dataset.i].d.g;
        node.addEventListener('mousemove', ev => showTip(ev, g));
        node.addEventListener('mouseleave', () => { tip.hidden = true; });
        node.addEventListener('click', () => { state.group = state.group === g.name ? null : g.name; state.query = ''; input.value = ''; render(); });
      });
    }
    function showTip(ev, g) {
      const n = g.vars.length, pct = 100 * n / total();
      const sample = g.vars.slice(0, 4).map(v => `<li>${esc(v[1])}</li>`).join('');
      tip.innerHTML = `<b>${esc(g.name)}</b>${g.super ? `<span class="muted">${esc(g.super)} · </span>` : ''}` +
        `${fmt(n)} variable${n > 1 ? 's' : ''} <span class="muted">(${pct < 1 ? pct.toFixed(1) : Math.round(pct)}%)</span>` +
        `<ul>${sample}</ul>${n > 4 ? `<span class="muted">+ ${fmt(n - 4)} more</span>` : ''}`;
      tip.hidden = false;
      const r = tree.getBoundingClientRect();
      let x = ev.clientX - r.left + 14, y = ev.clientY - r.top + 14;
      if (x + tip.offsetWidth > r.width) x = ev.clientX - r.left - tip.offsetWidth - 10;
      if (y + tip.offsetHeight > r.height) y = ev.clientY - r.top - tip.offsetHeight - 10;
      tip.style.left = `${Math.max(x, 0)}px`; tip.style.top = `${Math.max(y, 0)}px`;
    }
    function varItem(v, g) {
      return `<li data-id="${esc(v[0])}" title="Open ${esc(v[1])}"><span>${esc(v[1])}</span><span class="id">${esc(v[0])}</span>` +
        (g ? `<span class="tag">${esc(g)}</span>` : '') + '</li>';
    }
    function drawList() {
      const gs = ranked(), q = state.query.trim().toLowerCase();
      list.scrollTop = 0;
      if (q) {
        const hits = [];
        gs.forEach(g => g.vars.forEach(v => { if (v[0].toLowerCase().includes(q) || v[1].toLowerCase().includes(q)) hits.push([v, g.name]); }));
        crumb.innerHTML = `<strong>${fmt(hits.length)} match${hits.length === 1 ? '' : 'es'}</strong>`;
        list.innerHTML = hits.slice(0, 400).map(([v, g]) => varItem(v, g)).join('') +
          (hits.length > 400 ? `<li class="muted">First 400 shown</li>` : '');
      } else if (state.group) {
        const rank = gs.findIndex(x => x.name === state.group), g = gs[rank];
        crumb.innerHTML = `<button type="button" class="vm-link" data-back>← All groups</button>` +
          `<strong><span class="dot" style="background:${colorOf(rank)}"></span>${esc(g.name)}</strong><span class="muted">${fmt(g.vars.length)}</span>` +
          (state.kind === 'exposures' ? `<button type="button" class="vm-link" data-group>Open group →</button>` : '');
        list.innerHTML = g.vars.map(v => varItem(v)).join('');
      } else {
        const max = gs[0].vars.length;
        crumb.innerHTML = `<strong>${gs.length} groups</strong>`;
        list.innerHTML = gs.map((g, rank) => `<li data-group-name="${esc(g.name)}"><span>${esc(g.name)}</span><span class="cnt">${fmt(g.vars.length)}</span>` +
          `<span class="bar"><i style="width:${Math.max(100 * g.vars.length / max, 1.5)}%;background:${colorOf(rank)}"></i></span></li>`).join('');
      }
    }
    function render() {
      el.querySelectorAll('[data-cohort]').forEach(b => b.setAttribute('aria-pressed', b.dataset.cohort === state.cohort));
      el.querySelectorAll('[data-kind]').forEach(b => b.setAttribute('aria-pressed', b.dataset.kind === state.kind));
      el.querySelector('.vm-total').innerHTML = `<b>${fmt(total())}</b> ${state.kind} in <b>${ranked().length}</b> groups`;
      tip.hidden = true;
      drawTree(); drawList();
    }
    el.addEventListener('click', ev => {
      const b = ev.target.closest('button, li');
      if (!b) return;
      if (b.dataset.cohort) { state.cohort = b.dataset.cohort; state.group = null; }
      else if (b.dataset.kind) { state.kind = b.dataset.kind; state.group = null; }
      else if (b.hasAttribute('data-back')) state.group = null;
      else if (b.hasAttribute('data-group')) return openVariable(state.cohort, 'group', state.group);
      else if (b.dataset.groupName) state.group = b.dataset.groupName;
      else if (b.dataset.id) return openVariable(state.cohort, vtype(), b.dataset.id);
      else return;
      render();
    });
    list.addEventListener('mouseover', ev => {
      const li = ev.target.closest('li[data-group-name]');
      svg.querySelectorAll('g').forEach(n => n.classList.remove('on'));
      if (!li || state.group) return;
      const i = ranked().findIndex(g => g.name === li.dataset.groupName);
      svg.querySelector(`g[data-i="${i}"]`)?.classList.add('on');
    });
    list.addEventListener('mouseleave', () => { if (!state.group) svg.querySelectorAll('g').forEach(n => n.classList.remove('on')); });
    let timer;
    input.addEventListener('input', () => { clearTimeout(timer); timer = setTimeout(() => { state.query = input.value; drawList(); }, 120); });
    let lastW = 0;
    new ResizeObserver(() => { if (tree.clientWidth && tree.clientWidth !== lastW) { lastW = tree.clientWidth; drawTree(); } }).observe(tree);
    render();
  }

  function init() {
    if (!document.getElementById('variable-map-css')) {
      const style = document.createElement('style');
      style.id = 'variable-map-css'; style.textContent = css;
      document.head.appendChild(style);
    }
    document.querySelectorAll('.variable-map:not([data-ready])').forEach(el => {
      el.dataset.ready = '1';
      const src = el.dataset.src || 'data/variable_map.json';
      const url = new URL(src, siteRoot() || document.baseURI).href;
      el.innerHTML = '';
      fetch(url).then(r => { if (!r.ok) throw new Error(r.status); return r.json(); })
        .then(data => mount(el, data))
        .catch(() => { el.innerHTML = '<p class="muted">Variable groups are listed in the E and P catalogs.</p>'; });
    });
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();
  document.addEventListener('shiny:connected', init);
})();
