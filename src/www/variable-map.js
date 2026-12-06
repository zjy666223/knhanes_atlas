// Interactive map of exposure and phenotype groups of the three atlases (About page).
(() => {
  const HUE = {exposures: '#3B7A84', phenotypes: '#A5683A'};
  const css = `
.variable-map{border:1px solid #DDE4EA;border-radius:8px;padding:14px 16px 12px;background:#fff;font-size:13px;color:#1F2D3A;min-width:0}
.variable-map h3{font-size:17px;font-weight:600;margin:0 0 2px}
.variable-map .vm-sub{color:#5B6875;margin:0 0 10px;font-size:12.5px}
.vm-controls{display:flex;flex-wrap:wrap;gap:8px 12px;margin-bottom:10px}
.vm-seg{display:inline-flex;border:1px solid #C9D3DD;border-radius:6px;overflow:hidden}
.variable-map .vm-seg button{border:0!important;border-radius:0!important;background:#fff!important;padding:4px 11px!important;font:inherit;font-size:12.5px;color:#3D4B57!important;cursor:pointer;margin:0}
.variable-map .vm-seg button+button{border-left:1px solid #C9D3DD!important}
.variable-map .vm-seg button[aria-pressed="true"]{background:#1F2D3A!important;color:#fff!important}
.vm-tree{position:relative;width:100%;height:290px;user-select:none}
.vm-tree svg{display:block;width:100%;height:100%}
.vm-tree rect{cursor:pointer;transition:opacity .12s}
.vm-tree g.dim rect{opacity:.35}
.vm-tree g.on rect{stroke:#1F2D3A;stroke-width:2}
.vm-tree text{pointer-events:none;fill:#fff;font-size:11.5px}
.vm-tree text.n{font-size:10.5px;opacity:.85}
.vm-tip{position:absolute;z-index:5;pointer-events:none;background:#fff;border:1px solid #DDE4EA;border-radius:6px;box-shadow:0 4px 14px rgba(31,45,58,.14);padding:8px 10px;max-width:280px;font-size:12px;line-height:1.4}
.vm-tip b{display:block;font-size:12.5px;margin-bottom:2px}
.vm-tip .muted,.variable-map .muted{color:#5B6875}
.vm-tip ul{margin:4px 0 0;padding-left:16px}
.vm-head{display:flex;align-items:center;gap:8px;margin:12px 0 6px}
.vm-head input{flex:1;min-width:0;border:1px solid #C9D3DD;border-radius:6px;padding:5px 9px;font:inherit;font-size:12.5px}
.vm-crumb{display:flex;flex-wrap:wrap;align-items:baseline;gap:4px 10px;margin:0 0 6px;font-size:12.5px}
.vm-crumb strong{font-size:13px}
.variable-map .vm-link{background:none!important;border:0!important;padding:0!important;color:#2F7EB5!important;cursor:pointer;font:inherit;font-size:12.5px}
.variable-map .vm-link:hover{text-decoration:underline}
.vm-list{list-style:none;margin:0;padding:0;max-height:300px;overflow-y:auto;border-top:1px solid #EEF1F4}
.vm-list li{display:grid;grid-template-columns:minmax(0,1fr) auto;gap:2px 10px;align-items:center;padding:5px 4px;border-bottom:1px solid #EEF1F4;cursor:pointer}
.vm-list li:hover,.vm-list li.on{background:#F5F7FA}
.vm-list .bar{grid-column:1/3;height:4px;border-radius:2px;background:#EEF1F4;overflow:hidden}
.vm-list .bar i{display:block;height:100%;border-radius:2px}
.vm-list .id{font-family:ui-monospace,Menlo,monospace;font-size:11px;color:#5B6875}
.vm-list .tag{font-size:11px;color:#5B6875;grid-column:1/3}
.vm-list .cnt{font-variant-numeric:tabular-nums;color:#3D4B57}
.vm-foot{color:#5B6875;font-size:11.5px;margin:6px 0 0}
.about-hero{display:grid;grid-template-columns:minmax(0,1.5fr) minmax(330px,1fr);gap:22px;align-items:start;margin:20px 0 12px}
.about-hero .study-flowchart{margin:0!important;max-width:100%!important}
@media(max-width:991px){.about-hero{grid-template-columns:1fr}}`;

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
    const state = {cohort: data.cohorts.some(c => c.id === current) ? current : data.cohorts[0].id,kind: 'exposures', group: null, query: '', hover: null};
    el.innerHTML = `
      <h3>What each atlas measures</h3>
      <p class="vm-sub">Variable groups of each cohort. Box area is the number of variables. Hover a box, click it to list its variables, or search all variables.</p>
      <div class="vm-controls">
        <div class="vm-seg" role="group" aria-label="Cohort">${data.cohorts.map(c => `<button type="button" data-cohort="${c.id}">${esc(c.name)}</button>`).join('')}</div>
        <div class="vm-seg" role="group" aria-label="Variable type"><button type="button" data-kind="exposures">Exposures</button><button type="button" data-kind="phenotypes">Phenotypes</button></div>
      </div>
      <div class="vm-tree"><svg role="img"></svg><div class="vm-tip" hidden></div></div>
      <div class="vm-head"><input type="search" placeholder="Search variables by name or ID…" aria-label="Search variables"></div>
      <div class="vm-crumb"></div>
      <ul class="vm-list"></ul>
      <p class="vm-foot">Click a variable to open its associations in the interactive atlas.</p>`;
    const svg = el.querySelector('svg'), tip = el.querySelector('.vm-tip'), tree = el.querySelector('.vm-tree');
    const list = el.querySelector('.vm-list'), crumb = el.querySelector('.vm-crumb'), input = el.querySelector('input');
    const cohort = () => data.cohorts.find(c => c.id === state.cohort);
    const groups = () => cohort()[state.kind];
    const total = () => groups().reduce((s, g) => s + g.vars.length, 0);
    const vtype = () => state.kind === 'exposures' ? 'exposure' : 'phenotype';

    function drawTree() {
      const W = tree.clientWidth || 420, H = tree.clientHeight || 290;
      svg.setAttribute('viewBox', `0 0 ${W} ${H}`);
      const gs = groups().map(g => ({g, value: g.vars.length})).sort((a, b) => b.value - a.value);
      const cells = squarify(gs, 0, 0, W, H);
      const hue = HUE[state.kind];
      svg.setAttribute('aria-label', `${cohort().name} ${state.kind}: ${gs.length} groups, ${fmt(total())} variables`);
      svg.innerHTML = cells.map((c, i) => {
        const g = c.d.g, gap = 1;
        const w = Math.max(c.w - 2 * gap, 0), h = Math.max(c.h - 2 * gap, 0);
        const fits = w > 46 && h > 30, chars = Math.floor((w - 10) / 6.2);
        const name = g.name.length > chars ? g.name.slice(0, Math.max(chars - 1, 3)) + '…' : g.name;
        const cls = state.group ? (state.group === g.name ? 'on' : 'dim') : '';
        return `<g data-i="${i}" class="${cls}"><rect x="${c.x + gap}" y="${c.y + gap}" width="${w}" height="${h}" rx="3" fill="${hue}" fill-opacity="${0.55 + 0.45 * Math.sqrt(c.d.value / gs[0].value)}"/>` +
          (fits ? `<text x="${c.x + gap + 6}" y="${c.y + gap + 15}">${esc(name)}</text><text class="n" x="${c.x + gap + 6}" y="${c.y + gap + 28}">${fmt(c.d.value)}</text>` : '') + '</g>';
      }).join('');
      svg.querySelectorAll('g').forEach(node => {
        const c = cells[+node.dataset.i], g = c.d.g;
        node.addEventListener('mousemove', ev => showTip(ev, g));
        node.addEventListener('mouseleave', () => { tip.hidden = true; });
        node.addEventListener('click', () => { state.group = state.group === g.name ? null : g.name; state.query = ''; input.value = ''; render(); });
      });
    }
    function showTip(ev, g) {
      const n = g.vars.length, pct = 100 * n / total();
      const sample = g.vars.slice(0, 4).map(v => `<li>${esc(v[1])}</li>`).join('');
      tip.innerHTML = `<b>${esc(g.name)}</b>${g.super ? `<span class="muted">${esc(g.super)} · </span>` : ''}` +
        `${fmt(n)} variable${n > 1 ? 's' : ''} <span class="muted">(${pct < 1 ? pct.toFixed(1) : Math.round(pct)}% of ${state.kind})</span>` +
        `<ul>${sample}</ul>${n > 4 ? `<span class="muted">… and ${fmt(n - 4)} more. Click to list all.</span>` : ''}`;
      tip.hidden = false;
      const r = tree.getBoundingClientRect();
      let x = ev.clientX - r.left + 14, y = ev.clientY - r.top + 14;
      if (x + tip.offsetWidth > r.width) x = ev.clientX - r.left - tip.offsetWidth - 10;
      if (y + tip.offsetHeight > r.height + 60) y = ev.clientY - r.top - tip.offsetHeight - 10;
      tip.style.left = `${Math.max(x, 0)}px`; tip.style.top = `${y}px`;
    }
    function varItem(v, g) {
      return `<li data-id="${esc(v[0])}" title="Open ${esc(v[1])}"><span>${esc(v[1])}</span><span class="id">${esc(v[0])}</span>` +
        (g ? `<span class="tag">${esc(g)}</span>` : '') + '</li>';
    }
    function drawList() {
      const gs = groups(), q = state.query.trim().toLowerCase();
      list.scrollTop = 0;
      if (q) {
        const hits = [];
        gs.forEach(g => g.vars.forEach(v => { if (v[0].toLowerCase().includes(q) || v[1].toLowerCase().includes(q)) hits.push([v, g.name]); }));
        crumb.innerHTML = `<strong>${fmt(hits.length)} match${hits.length === 1 ? '' : 'es'}</strong><span class="muted">in ${cohort().name} ${state.kind}</span>`;
        list.innerHTML = hits.slice(0, 400).map(([v, g]) => varItem(v, g)).join('') +
          (hits.length > 400 ? `<li class="muted">Showing the first 400 matches; refine the search.</li>` : '');
      } else if (state.group) {
        const g = gs.find(x => x.name === state.group);
        crumb.innerHTML = `<button type="button" class="vm-link" data-back>← All groups</button><strong>${esc(g.name)}</strong>` +
          `<span class="muted">${fmt(g.vars.length)} variable${g.vars.length > 1 ? 's' : ''}</span>` +
          (state.kind === 'exposures' ? `<button type="button" class="vm-link" data-group>Open group page →</button>` : '');
        list.innerHTML = g.vars.map(v => varItem(v)).join('');
      } else {
        const sorted = [...gs].sort((a, b) => b.vars.length - a.vars.length), max = sorted[0].vars.length;
        crumb.innerHTML = `<strong>${gs.length} groups</strong><span class="muted">${fmt(total())} ${state.kind} in ${cohort().name}</span>`;
        list.innerHTML = sorted.map(g => `<li data-group-name="${esc(g.name)}"><span>${esc(g.name)}</span><span class="cnt">${fmt(g.vars.length)}</span>` +
          `<span class="bar"><i style="width:${Math.max(100 * g.vars.length / max, 1.5)}%;background:${HUE[state.kind]}"></i></span></li>`).join('');
      }
    }
    function render() {
      el.querySelectorAll('[data-cohort]').forEach(b => b.setAttribute('aria-pressed', b.dataset.cohort === state.cohort));
      el.querySelectorAll('[data-kind]').forEach(b => b.setAttribute('aria-pressed', b.dataset.kind === state.kind));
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
      const i = [...groups()].sort((a, b) => b.vars.length - a.vars.length).findIndex(g => g.name === li.dataset.groupName);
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
      el.innerHTML = '<p class="vm-sub">Loading variable groups…</p>';
      fetch(url).then(r => { if (!r.ok) throw new Error(r.status); return r.json(); })
        .then(data => mount(el, data))
        .catch(() => { el.innerHTML = '<p class="vm-sub">The variable map could not be loaded. Use the E and P catalogs instead.</p>'; });
    });
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();
  document.addEventListener('shiny:connected', init);
})();
