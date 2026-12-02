"""Build the unused research tree's reader data and in-game reference tables."""
import html
import json
import re


MARKER = '<div data-research-tree="el1"></div>'
COLORS = ('Red', 'Black', 'Green')
FACTIONS = {'en': ('Chaots', 'Synthets', 'Vitals'), 'ru': ('Хаоты', 'Синтеты', 'Виталы')}
# These names do not resolve in the shipped table. Keep the original value and
# distinguish the likely intended edge in both readers.
INFERRED = {
    ('Cave Dwellers', 'Wings of Caves'): 'Wing of Caves',
    ('Natures Vitality', 'Natures Venm'): 'Natures Venom',
}
DISABLED = {
    'MNFL': {'en': 'Ether Flash', 'ru': 'Вспышка эфира'},
    'RSET': {'en': 'Reset', 'ru': 'Сброс'},
    'SMGS': {'en': 'Somnolent Gas', 'ru': 'Сонный газ'},
}


def build(source, catalog, language):
    """Resolve prerequisites and localized card links without inventing cards."""
    original = json.loads(source.read_text(encoding='utf-8'))
    if original.get('edition') != 'el1' or not isinstance(original.get('nodes'), list):
        raise ValueError('research-tree.json needs edition el1 and a list of nodes')
    records = original['nodes']
    by_id, by_name = {}, {}
    for row in records:
        if set(row) != {'id', 'name', 'color', 'cost', 'x', 'y', 'requires', 'spells'}:
            raise ValueError('research-tree.json: unexpected node fields')
        if (type(row['id']) is not int or row['id'] < 0 or row['id'] in by_id
                or not isinstance(row['name'], str) or not row['name'].strip()
                or row['name'].casefold() in by_name or row['color'] not in COLORS
                or any(type(row[key]) is not int or row[key] < 0 for key in ('cost', 'x', 'y'))
                or not isinstance(row['requires'], list) or not all(isinstance(p, str) for p in row['requires'])
                or not isinstance(row['spells'], list) or not row['spells']
                or not all(isinstance(code, str) and re.fullmatch('[A-Z0-9]{4}', code) for code in row['spells'])):
            raise ValueError(f'research-tree.json: invalid node {row.get("name")}')
        by_id[row['id']] = row
        by_name[row['name'].casefold()] = row
    pages = {page['key']: page for page in catalog}
    nodes = []
    for row in records:
        parents = []
        for requirement in row['requires']:
            corrected = INFERRED.get((row['name'], requirement), requirement)
            parent = by_name.get(corrected.casefold())
            if parent is None or parent['color'] != row['color']:
                raise ValueError(f'{row["name"]}: unresolved prerequisite {requirement!r}')
            parents.append({'id': parent['id'], 'name': parent['name'],
                            'original': requirement, 'inferred': corrected != requirement})
        spells = []
        for code in row['spells']:
            key = 'card-' + code.lower()
            page = pages.get(key)
            disabled = code in DISABLED
            spells.append({'code': code, 'name': page['title'] if page else DISABLED.get(code, {}).get(language, code),
                           'page': 'cut-content-el1' if disabled else key if page else '',
                           'status': 'disabled' if disabled else 'present' if page else 'missing'})
        nodes.append({key: row[key] for key in ('id', 'name', 'color', 'cost', 'x', 'y')} |
                     {'parents': parents, 'spells': spells})
    resolved = {node['id']: node for node in nodes}
    visiting = set()

    def depth(node):
        if 'depth' in node:
            return node['depth']
        if node['id'] in visiting:
            raise ValueError(f'{node["name"]}: cyclic research prerequisites')
        visiting.add(node['id'])
        node['depth'] = 1 + max(depth(resolved[p['id']]) for p in node['parents']) if node['parents'] else 0
        visiting.remove(node['id'])
        return node['depth']

    for node in nodes:
        depth(node)
    return {'edition': 'el1', 'nodes': nodes,
            'factions': [{'color': color, 'name': name} for color, name in zip(COLORS, FACTIONS[language])]}


def fallback(tree, language):
    """The complete, linked reference remains readable without the graph."""
    labels = ('Research', 'Cost', 'Prerequisites', 'Spell unlocks', 'None', 'missing', 'disabled') if language == 'en' else (
        'Исследование', 'Цена', 'Предшествующие исследования', 'Открываемые заклинания', 'Нет', 'нет данных', 'отключено')
    output = ['<div class="research-fallback">']
    for faction in tree['factions']:
        output.append('<h2>' + html.escape(faction['name']) + '</h2><table data-columns="4"><tr>')
        output.extend('<th>' + label + '</th>' for label in labels[:4])
        output.append('</tr>')
        for node in sorted((n for n in tree['nodes'] if n['color'] == faction['color']), key=lambda n: (n['depth'], n['x'], n['id'])):
            parents = ', '.join(html.escape(p['name']) + (' †' if p['inferred'] else '') for p in node['parents']) or labels[4]
            spells = []
            for spell in node['spells']:
                title = html.escape(spell['name'])
                if spell['page']:
                    title = f'<a href="wiki://{spell["page"]}">{title}</a>'
                if spell['status'] != 'present':
                    title += ' (' + labels[5 if spell['status'] == 'missing' else 6] + ')'
                spells.append(title)
            output.append(f'<tr><td>{html.escape(node["name"])}</td><td>{node["cost"]}</td>'
                          f'<td>{parents}</td><td>{", ".join(spells)}</td></tr>')
        output.append('</table>')
    output.append('</div>')
    return ''.join(output)


def web_data(tree, images, used):
    """Always use EL1's own card icon, including creature and disabled cards."""
    result = json.loads(json.dumps(tree))
    for node in result['nodes']:
        for spell in node['spells']:
            spell['icon'] = ''
            if spell['status'] == 'missing':
                continue
            path = f'el1/icon-{spell["code"]}.png'
            if path not in images:
                raise ValueError(f'Research tree icon missing: {path}; run tools/export_research_icons.gd')
            used.add(path)
            spell['icon'] = '/wiki/images/' + path
    return result
