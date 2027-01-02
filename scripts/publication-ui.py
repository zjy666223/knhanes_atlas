"""Keep the Shiny and static publication browsers on the same catalog."""
from pathlib import Path
from hashlib import sha256
from html import escape
import json
import re

ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / 'site/research'


def build():
    catalog = json.loads((SITE / 'publications.json').read_text())
    figures, tables = catalog['figures'], catalog['tables']
    version = sha256((SITE / 'publications.json').read_bytes()).hexdigest()[:16]
    (ROOT / 'src/data/publication_versions.json').write_text(json.dumps({
        'catalog': version, 'workbook': catalog['workbook']['sha256'][:16]}) + '\n')
    contents = []
    for group in ['Main figures', 'Extended Data figures', 'Supplementary figures', 'Cross-cohort figures', 'Tables', 'Supplementary tables']:
        items = [item for item in figures + tables if item['group'] == group]
        contents.append(f'<h2>{group}</h2><ul>' + ''.join(
            f'<li><a href="#{item["id"]}" title="{escape(item["title"], quote=True)}">{item["label"]}</a></li>' for item in items) + '</ul>')
    downloads = '<ul>' + ''.join(f'<li><a href="{escape(item["file"], quote=True)}" download="{item["source_file"]}">{item["label"]}</a></li>' for item in figures + tables) + '</ul>'
    page = (ROOT / 'scripts/publications.html').read_text()
    for kind in ['css', 'js']:
        data = (ROOT / f'scripts/publications.{kind}').read_bytes()
        (SITE / f'publications.{kind}').write_bytes(data)
        page = page.replace('__STYLE_VERSION__' if kind == 'css' else '__SCRIPT_VERSION__', sha256(data).hexdigest()[:16])
    page = page.replace('__MANIFEST_VERSION__', version).replace('__CONTENTS__', ''.join(contents)).replace('__DOWNLOADS__', downloads)
    assert not re.search(r'__[A-Z_]+__', page)
    (SITE / 'index.html').write_text(page)
    (ROOT / 'src/data/figures.json').write_text(json.dumps([{**item, 'title': item['label'] + ' · ' + item['title']} for item in figures], ensure_ascii=False, indent=2))
    (ROOT / 'src/data/tables.json').write_text(json.dumps(tables, ensure_ascii=False, indent=2))
    print(f'Publication browser updated: {len(figures)} figures, {len(tables)} tables.')


if __name__ == '__main__':
    build()
