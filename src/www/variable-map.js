// Interactive map of exposure and phenotype groups of the three atlases (About page).
(() => {
  // Validated categorical order (dataviz reference palette). Exposures: one fixed hue per Science
  // exposome domain (Vermeulen et al., Science 2020), groups shaded within it. Phenotypes: groups
  // ranked 1–8 take the full hue, 9–16 a tint, smaller ones a neutral. Every block and group is
  // labelled (in the box, the list and on hover), so color is never the only cue.
  const DOMAIN = {'Lifestyle': '#257de0', 'Social': '#f47230', 'Ecosystems': '#00b894', 'Physical\u2013chemical': '#6a4ce2',
    'Internal chemical environment': '#f2a600', 'Biological exposure and response': '#ee7fac'};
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
.vm-body{display:grid;grid-template-columns:minmax(0,2.1fr) minmax(320px,1fr);gap:22px;align-items:start}
.vm-tree{position:relative;width:100%;height:660px;user-select:none}
.vm-tree svg{display:block;width:100%;height:100%}
.vm-tree rect{cursor:pointer;transition:opacity .15s}
.vm-tree g:hover rect{filter:brightness(1.06)}
.vm-tree g.dim rect{opacity:.28}
.vm-tree g.on rect,.vm-tree g.hl rect{stroke:${INK};stroke-width:2.5}
.vm-tree text.dh{fill:${INK};font-size:13px;font-weight:600}
.vm-tree tspan.dn{font-weight:400;fill:#5B6875}
.vm-tree text{pointer-events:none;font-size:12.5px;font-weight:500}
.vm-tree text.n{font-size:11.5px;font-weight:400;opacity:.85}
.vm-tip{position:absolute;z-index:5;pointer-events:none;background:#fff;border:1px solid #DDE4EA;border-radius:7px;box-shadow:0 6px 18px rgba(31,45,58,.16);padding:9px 11px;max-width:300px;font-size:12.5px;line-height:1.45}
.vm-tip b{display:block;font-size:13px;margin-bottom:2px}
.vm-tip .muted,.variable-map .muted{color:#5B6875}
.vm-tip ul{margin:4px 0 0;padding-left:16px}
.vm-side{display:flex;flex-direction:column;height:660px;min-width:0}
.vm-side input{border:1px solid #C9D3DD;border-radius:7px;padding:7px 10px;font:inherit;font-size:13px;width:100%}
.vm-crumb{display:flex;flex-wrap:wrap;align-items:baseline;gap:4px 10px;margin:10px 0 6px;font-size:13px}
.vm-crumb strong{font-size:13.5px}
.variable-map .dot{display:inline-block;width:10px;height:10px;border-radius:3px;margin-right:5px;vertical-align:-1px}
.vm-legend{display:flex;flex-wrap:wrap;align-items:center;gap:4px 16px;margin:0 0 10px;font-size:13px}
.variable-map .vm-legend button{background:none!important;border:0!important;padding:2px 0!important;font:inherit;color:${INK}!important;cursor:pointer}
.variable-map .vm-legend button:hover,.variable-map .vm-legend button[aria-pressed="true"]{text-decoration:underline;text-underline-offset:3px}
.vm-list li.vm-dh{position:sticky;top:0;z-index:1;background:#F5F7FA;font-weight:600;border-bottom:1px solid #E3E9EF}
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

  // Mix a hex color toward white by t (0–1).
  function tint(hex, t) {
    const c = [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16));
    return '#' + c.map(v => Math.round(v + (255 - v) * t).toString(16).padStart(2, '0')).join('');
  }

  function mount(el, data) {
    const current = document.getElementById('cohort')?.value;
    const state = {cohort: data.cohorts.some(c => c.id === current) ? current : data.cohorts[0].id,
      kind: 'exposures', domain: null, group: null, query: ''};
    el.innerHTML = `
      <div class="vm-controls">
        <div class="vm-seg" role="group" aria-label="Cohort">${data.cohorts.map(c => `<button type="button" data-cohort="${c.id}">${esc(c.name)}</button>`).join('')}</div>
        <div class="vm-seg" role="group" aria-label="Variable type"><button type="button" data-kind="exposures">Exposures</button><button type="button" data-kind="phenotypes">Phenotypes</button></div>
        <span class="vm-total"></span>
      </div>
      <div class="vm-legend"></div>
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
    const legend = el.querySelector('.vm-legend');
    const cohort = () => data.cohorts.find(c => c.id === state.cohort);
    const bySize = (a, b) => b.n - a.n || a.name.localeCompare(b.name);
    const nested = () => state.kind === 'exposures' && cohort().exposures.every(g => g.super);
    const vtype = () => state.kind === 'exposures' ? 'exposure' : 'phenotype';
    // Blocks: Science domains holding their groups (exposures), or one block of all groups (phenotypes).
    // Each group gets its color here, so the treemap, list and legend always agree.
    function blocks() {
      const groups = cohort()[state.kind].map(g => ({name: g.name, super: g.super, vars: g.vars, n: g.vars.length}));
      if (!nested()) {
        groups.sort(bySize).forEach((g, r) => { g.color = r < 8 ? HUES[r] : r < 16 ? TINTS[r - 8] : REST; });
        return [{name: null, groups, n: groups.reduce((s, g) => s + g.n, 0)}];
      }
      const map = new Map();
      groups.forEach(g => { if (!map.has(g.super)) map.set(g.super, []); map.get(g.super).push(g); });
      return [...map].map(([name, gs]) => {
        const hue = DOMAIN[name] || '#5B6875';
        gs.sort(bySize).forEach((g, r) => { g.color = tint(hue, gs.length > 1 ? .62 * (r / (gs.length - 1)) ** .8 : 0); });
        return {name, hue, groups: gs, n: gs.reduce((s, g) => s + g.n, 0)};
      }).sort(bySize);
    }
    const total = () => blocks().reduce((s, b) => s + b.n, 0);
    const allGroups = () => blocks().flatMap(b => b.groups);

    function drawTree() {
      const W = tree.clientWidth || 900, H = tree.clientHeight || 640;
      svg.setAttribute('viewBox', `0 0 ${W} ${H}`);
      const bs = blocks(), head = 24, cells = [];
      let out = '';
      squarify(bs.map(b => ({b, value: b.n})), 0, 0, W, H).forEach(bc => {
        const b = bc.d.b;
        let inner = {x: bc.x, y: bc.y, w: bc.w, h: bc.h};
        if (b.name) {
          const x = bc.x + 2, y = bc.y + 2, w = Math.max(bc.w - 4, 0), h = Math.max(bc.h - 4, 0);
          const showHead = w > 60 && h > head + 24;
          const dim = state.domain && state.domain !== b.name ? ' dim' : '';
          out += `<g class="vm-domain${dim}" data-domain="${esc(b.name)}"><rect x="${x}" y="${y}" width="${w}" height="${h}" rx="6" fill="${tint(b.hue, .86)}"/>` +
            (showHead ? `<text class="dh" x="${x + 8}" y="${y + 17}">${esc(wrap(b.name, Math.max(4, Math.floor((w - 70) / 7.2)), 1)[0])}<tspan class="dn"> ${fmt(b.n)}</tspan></text>` : '') + '</g>';
          inner = showHead ? {x: x + 3, y: y + head, w: w - 6, h: h - head - 3} : {x: x + 2, y: y + 2, w: w - 4, h: h - 4};
        }
        if (inner.w > 0 && inner.h > 0) squarify(b.groups.map(g => ({g, b, value: g.n})), inner.x, inner.y, inner.w, inner.h).forEach(c => cells.push(c));
      });
      out += cells.map((c, i) => {
        const {g, b} = c.d, gap = 1.25, ink = textOn(g.color);
        const w = Math.max(c.w - 2 * gap, 0), h = Math.max(c.h - 2 * gap, 0), x = c.x + gap, y = c.y + gap;
        let label = '';
        if (w > 44 && h > 30) {
          const lines = wrap(g.name, Math.floor((w - 14) / 7), Math.max(1, Math.min(3, Math.floor((h - 22) / 15))));
          label = lines.map((l, k) => `<text x="${x + 7}" y="${y + 17 + 15 * k}" fill="${ink}">${esc(l)}</text>`).join('') +
            (h > 22 + 15 * lines.length ? `<text class="n" x="${x + 7}" y="${y + 17 + 15 * lines.length}" fill="${ink}">${fmt(g.n)}</text>` : '');
        }
        const off = (state.group && state.group !== g.name) || (state.domain && state.domain !== b.name);
        const cls = state.group === g.name ? 'on' : off ? 'dim' : '';
        return `<g class="vm-group ${cls}" data-i="${i}" data-name="${esc(g.name)}"><rect x="${x}" y="${y}" width="${w}" height="${h}" rx="3" fill="${g.color}"/>${label}</g>`;
      }).join('');
      svg.setAttribute('aria-label', `${cohort().name} ${state.kind}: ${allGroups().length} groups, ${fmt(total())} variables`);
      svg.innerHTML = out;
      svg.querySelectorAll('g.vm-group').forEach(node => {
        const {g, b} = cells[+node.dataset.i].d;
        node.addEventListener('mousemove', ev => showTip(ev, g, b));
        node.addEventListener('mouseleave', () => { tip.hidden = true; });
        node.addEventListener('click', () => { state.group = state.group === g.name ? null : g.name; state.domain = null; clearSearch(); render(); });
      });
      svg.querySelectorAll('g.vm-domain').forEach(node => {
        const b = bs.find(x => x.name === node.dataset.domain);
        node.addEventListener('mousemove', ev => showTip(ev, null, b));
        node.addEventListener('mouseleave', () => { tip.hidden = true; });
        node.addEventListener('click', () => toggleDomain(b.name));
      });
    }
    function showTip(ev, g, b) {
      const pct = v => { const p = 100 * v / total(); return p < 1 ? p.toFixed(1) : Math.round(p); };
      if (g) {
        const sample = g.vars.slice(0, 4).map(v => `<li>${esc(v[1])}</li>`).join('');
        tip.innerHTML = `<b>${esc(g.name)}</b>${b.name ? `<span class="muted">${esc(b.name)} · </span>` : ''}` +
          `${fmt(g.n)} variable${g.n > 1 ? 's' : ''} <span class="muted">(${pct(g.n)}%)</span>` +
          `<ul>${sample}</ul>${g.n > 4 ? `<span class="muted">+ ${fmt(g.n - 4)} more</span>` : ''}`;
      } else {
        tip.innerHTML = `<b>${esc(b.name)}</b>${fmt(b.n)} variables <span class="muted">(${pct(b.n)}%)</span> in ${b.groups.length} group${b.groups.length > 1 ? 's' : ''}`;
      }
      tip.hidden = false;
      const r = tree.getBoundingClientRect();
      let x = ev.clientX - r.left + 14, y = ev.clientY - r.top + 14;
      if (x + tip.offsetWidth > r.width) x = ev.clientX - r.left - tip.offsetWidth - 10;
      if (y + tip.offsetHeight > r.height) y = ev.clientY - r.top - tip.offsetHeight - 10;
      tip.style.left = `${Math.max(x, 0)}px`; tip.style.top = `${Math.max(y, 0)}px`;
    }
    function toggleDomain(name) { state.domain = state.domain === name ? null : name; state.group = null; clearSearch(); render(); }
    function clearSearch() { state.query = ''; input.value = ''; }
    function varItem(v, g) {
      return `<li data-id="${esc(v[0])}" title="Open ${esc(v[1])}"><span>${esc(v[1])}</span><span class="id">${esc(v[0])}</span>` +
        (g ? `<span class="tag">${esc(g)}</span>` : '') + '</li>';
    }
    function groupRow(g, max) {
      return `<li data-group-name="${esc(g.name)}"><span>${esc(g.name)}</span><span class="cnt">${fmt(g.n)}</span>` +
        `<span class="bar"><i style="width:${Math.max(100 * g.n / max, 1.5)}%;background:${g.color}"></i></span></li>`;
    }
    function drawList() {
      const bs = blocks(), q = state.query.trim().toLowerCase();
      list.scrollTop = 0;
      if (q) {
        const hits = [];
        bs.forEach(b => b.groups.forEach(g => g.vars.forEach(v => {
          if (v[0].toLowerCase().includes(q) || v[1].toLowerCase().includes(q)) hits.push([v, b.name ? `${b.name} › ${g.name}` : g.name]);
        })));
        crumb.innerHTML = `<strong>${fmt(hits.length)} match${hits.length === 1 ? '' : 'es'}</strong>`;
        list.innerHTML = hits.slice(0, 400).map(([v, g]) => varItem(v, g)).join('') +
          (hits.length > 400 ? `<li class="muted">First 400 shown</li>` : '');
      } else if (state.group) {
        const b = bs.find(x => x.groups.some(y => y.name === state.group)), g = b.groups.find(y => y.name === state.group);
        crumb.innerHTML = `<button type="button" class="vm-link" data-back>← All groups</button>` +
          (b.name ? `<span class="muted">${esc(b.name)} ›</span>` : '') +
          `<strong><span class="dot" style="background:${g.color}"></span>${esc(g.name)}</strong><span class="muted">${fmt(g.n)}</span>` +
          (state.kind === 'exposures' ? `<button type="button" class="vm-link" data-group>Open group →</button>` : '');
        list.innerHTML = g.vars.map(v => varItem(v)).join('');
      } else {
        const shown = state.domain ? bs.filter(b => b.name === state.domain) : bs;
        const max = Math.max(...shown.flatMap(b => b.groups.map(g => g.n)));
        crumb.innerHTML = state.domain
          ? `<button type="button" class="vm-link" data-back>← All domains</button><strong><span class="dot" style="background:${shown[0].hue}"></span>${esc(state.domain)}</strong><span class="muted">${shown[0].groups.length} groups</span>`
          : `<strong>${allGroups().length} groups</strong>${nested() ? `<span class="muted">in ${bs.length} Science exposome domains</span>` : ''}`;
        list.innerHTML = shown.map(b => (b.name && !state.domain ? `<li class="vm-dh" data-domain-name="${esc(b.name)}"><span><span class="dot" style="background:${b.hue}"></span>${esc(b.name)}</span><span class="cnt">${fmt(b.n)}</span></li>` : '') +
          b.groups.map(g => groupRow(g, max)).join('')).join('');
      }
    }
    function drawLegend() {
      if (!nested()) { legend.innerHTML = ''; legend.hidden = true; return; }
      legend.hidden = false;
      legend.innerHTML = `<span class="muted">Science exposome domains</span>` + blocks().map(b =>
        `<button type="button" data-legend="${esc(b.name)}" aria-pressed="${state.domain === b.name}"><span class="dot" style="background:${b.hue}"></span>${esc(b.name)} <span class="muted">${fmt(b.n)}</span></button>`).join('');
    }
    function render() {
      el.querySelectorAll('[data-cohort]').forEach(b => b.setAttribute('aria-pressed', b.dataset.cohort === state.cohort));
      el.querySelectorAll('[data-kind]').forEach(b => b.setAttribute('aria-pressed', b.dataset.kind === state.kind));
      el.querySelector('.vm-total').innerHTML = `<b>${fmt(total())}</b> ${state.kind} in <b>${allGroups().length}</b> groups`;
      tip.hidden = true;
      drawLegend(); drawTree(); drawList();
    }
    el.addEventListener('click', ev => {
      const b = ev.target.closest('button, li');
      if (!b) return;
      if (b.dataset.cohort) { state.cohort = b.dataset.cohort; state.group = state.domain = null; clearSearch(); }
      else if (b.dataset.kind) { state.kind = b.dataset.kind; state.group = state.domain = null; clearSearch(); }
      else if (b.dataset.legend) return toggleDomain(b.dataset.legend);
      else if (b.dataset.domainName) return toggleDomain(b.dataset.domainName);
      else if (b.hasAttribute('data-back')) { if (state.group) state.group = null; else state.domain = null; }
      else if (b.hasAttribute('data-group')) return openVariable(state.cohort, 'group', state.group);
      else if (b.dataset.groupName) state.group = b.dataset.groupName;
      else if (b.dataset.id) return openVariable(state.cohort, vtype(), b.dataset.id);
      else return;
      render();
    });
    list.addEventListener('mouseover', ev => {
      const li = ev.target.closest('li[data-group-name]');
      svg.querySelectorAll('g.vm-group.hl').forEach(n => n.classList.remove('hl'));
      if (!li || state.group) return;
      const idx = [...svg.querySelectorAll('g.vm-group')].findIndex(n => n.dataset.name === li.dataset.groupName);
      if (idx >= 0) svg.querySelectorAll('g.vm-group')[idx].classList.add('hl');
    });
    list.addEventListener('mouseleave', () => svg.querySelectorAll('g.vm-group.hl').forEach(n => n.classList.remove('hl')));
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
