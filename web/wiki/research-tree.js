// Progressive enhancement of the complete research tables in the article.
// Every node and edge comes from the wiki builder; only its layout is computed.
const UI = {
  en: {
    factions: 'Research faction', count: '{n} research nodes', noKinets: 'No Kinet branch survives',
    select: 'Select a node to trace its prerequisites. Spell icons open the encyclopedia.',
    cost: 'Cost', requires: 'Requires', start: 'Starting research', unlocks: 'Spell unlocks',
    prerequisite: 'Prerequisite', inferred: 'Likely typo repair', chain: 'Selected chain',
    missing: 'Missing spell definition', disabled: 'Disabled in the released game',
    stored: 'Original prerequisite', close: 'Clear selection', selected: 'Selected research',
    graph: 'Research ordered by prerequisites, from top to bottom',
  },
  ru: {
    factions: 'Раса', count: 'Исследований: {n}', noKinets: 'Ветка кинетов не сохранилась',
    select: 'Выберите узел, чтобы выделить его предшественников. Значки заклинаний открывают энциклопедию.',
    cost: 'Цена', requires: 'Требуется', start: 'Начальное исследование', unlocks: 'Открываемые заклинания',
    prerequisite: 'Зависимость', inferred: 'Вероятная правка опечатки', chain: 'Выбранная цепочка',
    missing: 'Нет описания заклинания', disabled: 'Отключено в вышедшей игре',
    stored: 'Исходная ссылка', close: 'Снять выделение', selected: 'Выбранное исследование',
    graph: 'Исследования по зависимостям, сверху вниз',
  },
};
const STORAGE = 'demiurges.wiki.research-tree';
const SVG = 'http://www.w3.org/2000/svg';

function element(tag, className = '', text = '') {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text) node.textContent = text;
  return node;
}

function vector(tag, attributes = {}) {
  const node = document.createElementNS(SVG, tag);
  for (const [key, value] of Object.entries(attributes)) node.setAttribute(key, value);
  return node;
}

export function mountResearchTree(article, tree, language, href) {
  const mount = article.querySelector('[data-research-tree]');
  if (!mount) return null;
  const labels = UI[language] || UI.en;
  const byId = new Map(tree.nodes.map(node => [node.id, node]));
  const state = { faction: tree.factions[0].color, selected: null };
  try {
    const saved = JSON.parse(sessionStorage.getItem(STORAGE));
    if (tree.factions.some(faction => faction.color === saved?.faction)) {
      state.faction = saved.faction;
      state.selected = byId.get(saved.selected)?.color === state.faction ? saved.selected : null;
    }
  } catch { /* Storage is optional. */ }
  mount.className = 'research-tree';
  const navigation = element('div', 'research-tabs');
  navigation.setAttribute('role', 'tablist');
  navigation.setAttribute('aria-label', labels.factions);
  const tabs = tree.factions.map(faction => {
    const tab = element('button', 'research-tab');
    tab.type = 'button';
    tab.id = 'research-tab-' + faction.color;
    tab.dataset.faction = faction.color;
    tab.setAttribute('role', 'tab');
    tab.setAttribute('aria-controls', 'research-graph-panel');
    tab.append(element('span', '', faction.name), element('span', 'research-count', String(tree.nodes.filter(n => n.color === faction.color).length)));
    tab.addEventListener('click', () => {
      if (state.faction === faction.color) return;
      state.faction = faction.color;
      state.selected = null;
      renderFaction();
      save();
    });
    tab.addEventListener('keydown', event => {
      const current = tabs.indexOf(tab);
      const next = event.key === 'ArrowRight' ? (current + 1) % tabs.length
        : event.key === 'ArrowLeft' ? (current + tabs.length - 1) % tabs.length
          : event.key === 'Home' ? 0 : event.key === 'End' ? tabs.length - 1 : -1;
      if (next < 0) return;
      event.preventDefault();
      tabs[next].focus();
      tabs[next].click();
    });
    navigation.append(tab);
    return tab;
  });
  const panel = element('div', 'research-panel');
  panel.id = 'research-graph-panel';
  panel.setAttribute('role', 'tabpanel');
  const caption = element('div', 'research-caption');
  const count = element('strong');
  caption.append(count, element('span', '', labels.noKinets));
  const help = element('p', 'research-help', labels.select);
  const legend = element('div', 'research-legend');
  for (const [kind, label] of [['normal', labels.prerequisite], ['inferred', labels.inferred], ['active', labels.chain]]) {
    const item = element('span');
    const line = element('i', 'research-line research-line-' + kind);
    line.setAttribute('aria-hidden', 'true');
    item.append(line, document.createTextNode(label));
    legend.append(item);
  }
  const graph = element('div', 'research-graph');
  graph.setAttribute('role', 'group');
  graph.setAttribute('aria-label', labels.graph);
  const announced = element('div', 'sr-only');
  announced.setAttribute('role', 'status');
  announced.setAttribute('aria-live', 'polite');
  const detail = element('section', 'research-detail');
  detail.hidden = true;
  detail.id = 'research-selected-detail';
  detail.setAttribute('aria-labelledby', 'research-detail-title');
  panel.append(caption, help, legend, graph, announced);
  mount.replaceChildren(navigation, panel);

  let visible = [];
  let nodeElements = new Map();
  let positions = new Map();
  let edges = [];
  let svg;
  let width = 0;
  let scheduled = 0;
  let disposed = false;

  function save() {
    try { sessionStorage.setItem(STORAGE, JSON.stringify(state)); } catch { /* Private window. */ }
  }

  function spellIcon(spell, full = false) {
    const label = spell.name + (spell.status === 'disabled' ? ' — ' + labels.disabled : spell.status === 'missing' ? ' — ' + labels.missing : '');
    const item = element(spell.page ? 'a' : 'span', 'research-spell' + (full ? ' research-spell-full' : '') + ' research-spell-' + spell.status);
    item.dataset.spell = spell.code;
    item.title = label;
    item.setAttribute('aria-label', label);
    if (spell.page) item.href = href(spell.page);
    if (spell.icon) {
      const image = element('img');
      image.src = spell.icon;
      image.alt = '';
      image.width = image.height = 50;
      image.loading = 'lazy';
      item.append(image);
    } else {
      item.append(element('span', 'research-missing-code', spell.code));
    }
    if (full) {
      const description = element('span', 'research-spell-name', spell.name);
      if (spell.status !== 'present') description.append(element('small', '', spell.status === 'missing' ? labels.missing : labels.disabled));
      item.append(description);
    }
    return item;
  }

  function select(id, toggle = true) {
    state.selected = toggle && state.selected === id ? null : id;
    renderDetail();
    layout();
    save();
    announced.textContent = state.selected === null ? labels.close : labels.selected + ': ' + byId.get(state.selected).name;
  }

  function renderDetail() {
    detail.replaceChildren();
    const node = byId.get(state.selected);
    detail.hidden = !node;
    if (!node) return;
    const heading = element('div', 'research-detail-heading');
    const title = element('h3', '', node.name);
    title.id = 'research-detail-title';
    const close = element('button', 'research-detail-close', '×');
    close.type = 'button';
    close.setAttribute('aria-label', labels.close);
    close.addEventListener('click', () => {
      const selected = state.selected;
      select(null, false);
      nodeElements.get(selected)?.querySelector('button').focus({preventScroll: true});
    });
    heading.append(title, element('span', 'research-detail-cost', labels.cost + ' ' + node.cost), close);
    const requirements = element('div', 'research-requirements');
    requirements.append(element('span', 'research-detail-label', labels.requires + ':'));
    if (!node.parents.length) requirements.append(element('span', '', labels.start));
    for (const parent of node.parents) {
      const button = element('button', 'research-parent', parent.name + (parent.inferred ? ' †' : ''));
      button.type = 'button';
      button.addEventListener('click', () => {
        select(parent.id, false);
        nodeElements.get(parent.id).querySelector('button').focus({preventScroll: true});
        nodeElements.get(parent.id).scrollIntoView({block: 'nearest'});
      });
      requirements.append(button);
    }
    const spells = element('div', 'research-detail-spells');
    spells.setAttribute('aria-label', labels.unlocks);
    for (const spell of node.spells) spells.append(spellIcon(spell, true));
    detail.append(heading, requirements, element('div', 'research-detail-label', labels.unlocks), spells);
    for (const parent of node.parents.filter(parent => parent.inferred)) {
      detail.append(element('p', 'research-original-reference', '† ' + labels.stored + ': ' + parent.original));
    }
  }

  function prerequisiteChain(id) {
    const result = new Set();
    const visit = value => {
      if (result.has(value)) return;
      result.add(value);
      byId.get(value).parents.forEach(parent => visit(parent.id));
    };
    if (byId.has(id)) visit(id);
    return result;
  }

  function drawEdges(rows) {
    svg.replaceChildren();
    const defs = vector('defs');
    for (const kind of ['normal', 'active']) {
      const marker = vector('marker', {id: 'research-arrow-' + kind, orient: 'auto', markerUnits: 'userSpaceOnUse', refX: 7, refY: 4, markerWidth: 9, markerHeight: 8});
      marker.append(vector('path', {d: 'M1 1L7 4L1 7', fill: 'none', stroke: kind === 'active' ? 'var(--research-accent)' : 'var(--muted)', 'stroke-width': 1.5, 'stroke-linecap': 'round', 'stroke-linejoin': 'round'}));
      defs.append(marker);
    }
    svg.append(defs);
    const specifications = visible.flatMap(node => node.parents.map(parent => ({from: parent.id, to: node.id, inferred: parent.inferred})));
    const outgoing = new Map(), incoming = new Map();
    for (const edge of specifications) {
      if (!outgoing.has(edge.from)) outgoing.set(edge.from, []);
      if (!incoming.has(edge.to)) incoming.set(edge.to, []);
      outgoing.get(edge.from).push(edge);
      incoming.get(edge.to).push(edge);
    }
    for (const list of outgoing.values()) list.sort((a, b) => positions.get(a.to).cx - positions.get(b.to).cx);
    for (const list of incoming.values()) list.sort((a, b) => positions.get(a.from).cx - positions.get(b.from).cx);
    const chain = prerequisiteChain(state.selected);
    edges = specifications.map((edge, index) => {
      const source = positions.get(edge.from), target = positions.get(edge.to);
      const out = outgoing.get(edge.from), into = incoming.get(edge.to);
      const sx = source.cx + (out.indexOf(edge) - (out.length - 1) / 2) * 8;
      const tx = target.cx + (into.indexOf(edge) - (into.length - 1) / 2) * 11;
      const sy = source.y + source.height + 4, ty = target.y - 6;
      const y1 = rows[source.row].bottom + 12, y2 = target.y - 16;
      let path;
      if (target.row === source.row + 1 && !rows[source.row].detail) {
        const middle = (y1 + y2) / 2;
        path = `M${sx} ${sy}V${y1}C${sx} ${middle},${tx} ${middle},${tx} ${y2}V${ty}`;
      } else {
        const lane = 5 + (index % 4) * 4;
        const x = sx + tx < width ? lane : width - lane;
        path = `M${sx} ${sy}V${y1}H${x}V${y2}H${tx}V${ty}`;
      }
      const active = chain.has(edge.from) && chain.has(edge.to);
      const line = vector('path', {d: path, fill: 'none', class: 'research-edge' + (edge.inferred ? ' is-inferred' : '') + (active ? ' is-active' : ''), 'marker-end': `url(#research-arrow-${active ? 'active' : 'normal'})`, 'data-from': edge.from, 'data-to': edge.to});
      return {...edge, active, line};
    });
    for (const edge of edges.filter(edge => !edge.active)) svg.append(edge.line);
    for (const edge of edges.filter(edge => edge.active)) svg.append(edge.line);
    for (const [id, wrapper] of nodeElements) {
      wrapper.classList.toggle('is-selected', id === state.selected);
      wrapper.classList.toggle('is-prerequisite', chain.has(id) && id !== state.selected);
      wrapper.querySelector('button').setAttribute('aria-pressed', String(id === state.selected));
    }
  }

  function layout() {
    if (disposed || !graph.isConnected) return;
    width = Math.floor(graph.getBoundingClientRect().width);
    if (width < 1) return;
    const margin = 24, gap = width < 500 ? 14 : 22;
    const columns = Math.max(1, Math.min(4, Math.floor((width - margin * 2 + gap) / (120 + gap))));
    const nodeWidth = Math.min(218, (width - margin * 2 - (columns - 1) * gap) / columns);
    const levels = [...new Set(visible.map(node => node.depth))].sort((a, b) => a - b);
    const rows = [];
    positions = new Map();
    let y = 16;
    for (const depth of levels) {
      const level = visible.filter(node => node.depth === depth).sort((a, b) => a.x - b.x || a.id - b.id);
      for (let offset = 0; offset < level.length; offset += columns) {
        const chunk = level.slice(offset, offset + columns);
        const left = (width - chunk.length * nodeWidth - (chunk.length - 1) * gap) / 2;
        let maximumHeight = 0;
        for (const [slot, node] of chunk.entries()) {
          const wrapper = nodeElements.get(node.id);
          const x = left + slot * (nodeWidth + gap);
          wrapper.style.width = nodeWidth + 'px';
          wrapper.style.left = x + 'px';
          wrapper.style.top = y + 'px';
          const height = wrapper.getBoundingClientRect().height;
          maximumHeight = Math.max(maximumHeight, height);
          positions.set(node.id, {x, cx: x + nodeWidth / 2, y, height, row: rows.length, depth});
        }
        const selected = chunk.some(node => node.id === state.selected);
        const bottom = y + maximumHeight;
        rows.push({bottom, detail: selected});
        y = bottom + 64;
        if (selected) {
          detail.style.left = margin + 'px';
          detail.style.top = (bottom + 26) + 'px';
          detail.style.width = (width - 2 * margin) + 'px';
          y = bottom + 26 + detail.getBoundingClientRect().height + 64;
        }
      }
    }
    const lastRow = rows[rows.length - 1];
    const height = lastRow.detail ? y - 48 : lastRow.bottom + 16;
    graph.style.height = height + 'px';
    svg.setAttribute('width', width);
    svg.setAttribute('height', height);
    svg.setAttribute('viewBox', `0 0 ${width} ${height}`);
    drawEdges(rows);
  }

  function scheduleLayout() {
    cancelAnimationFrame(scheduled);
    scheduled = requestAnimationFrame(layout);
  }

  function renderFaction() {
    mount.dataset.faction = state.faction;
    visible = tree.nodes.filter(node => node.color === state.faction);
    for (const tab of tabs) {
      const active = tab.dataset.faction === state.faction;
      tab.setAttribute('aria-selected', String(active));
      tab.tabIndex = active ? 0 : -1;
      if (active) panel.setAttribute('aria-labelledby', tab.id);
    }
    count.textContent = labels.count.replace('{n}', visible.length);
    graph.replaceChildren();
    svg = vector('svg', {class: 'research-edges', 'aria-hidden': 'true'});
    graph.append(svg);
    nodeElements = new Map();
    for (const node of [...visible].sort((a, b) => a.depth - b.depth || a.x - b.x || a.id - b.id)) {
      const wrapper = element('div', 'research-node');
      wrapper.dataset.nodeId = node.id;
      const button = element('button', 'research-node-select');
      button.type = 'button';
      button.setAttribute('aria-pressed', String(node.id === state.selected));
      button.setAttribute('aria-controls', detail.id);
      button.setAttribute('aria-label', node.name + '. ' + labels.cost + ' ' + node.cost);
      const name = element('span', 'research-node-name', node.name + (node.parents.some(p => p.inferred) ? ' †' : ''));
      const cost = element('span', 'research-node-cost');
      cost.append(element('small', '', labels.cost), element('span', '', String(node.cost)));
      button.append(name, cost);
      button.addEventListener('click', () => select(node.id));
      const spells = element('div', 'research-node-spells');
      spells.setAttribute('aria-label', labels.unlocks);
      for (const spell of node.spells) spells.append(spellIcon(spell));
      wrapper.append(button, spells);
      nodeElements.set(node.id, wrapper);
      graph.append(wrapper);
    }
    graph.append(detail);
    renderDetail();
    layout();
  }

  renderFaction();
  // Remove the reference tables only after the interactive diagram succeeds.
  article.querySelector('.research-fallback')?.remove();
  const observer = new ResizeObserver(() => {
    if (Math.floor(graph.getBoundingClientRect().width) !== width) scheduleLayout();
  });
  observer.observe(graph);
  document.fonts?.ready.then(() => { if (!disposed) scheduleLayout(); });
  return () => { disposed = true; observer.disconnect(); cancelAnimationFrame(scheduled); };
}
