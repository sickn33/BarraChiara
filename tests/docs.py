"""Check the English landing page, release links, product metadata and local assets."""
from html import unescape
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlsplit
import json
import re
import struct
import xml.etree.ElementTree as ET

class Page(HTMLParser):
    def __init__(self):
        super().__init__()
        self.tags = []

    def handle_starttag(self, tag, attrs):
        self.tags.append((tag, dict(attrs)))

page = Page()
source = Path('docs/index.html').read_text()
page.feed(source)
ids = [a['id'] for _, a in page.tags if 'id' in a]
assert len(ids) == len(set(ids))
assert ('html', {'lang': 'en'}) in page.tags
assert sum(tag == 'h1' for tag, _ in page.tags) == 1
product = json.loads(re.search(r'<script type="application/ld\+json">(.*?)</script>', source, re.S)[1])
assert product['name'] == 'BarraChiara' and product['@type'] == 'SoftwareApplication'
assert product['downloadUrl'] in Path('README.md').read_text()
assert product['softwareVersion'] in product['downloadUrl']
assert any(attrs.get('href') == product['downloadUrl'] for _, attrs in page.tags)
assert ET.parse('docs/sitemap.xml').findtext('.//{*}loc') == product['url']
assert any(attrs.get('rel') == 'canonical' and attrs['href'] == product['url'] for _, attrs in page.tags)
for tag, attrs in page.tags:
    if tag == 'img':
        assert 'alt' in attrs
    ref = attrs.get('href') or attrs.get('src')
    if not ref or ref.startswith('https://'):
        continue
    if ref.startswith('#'):
        assert ref[1:] in ids, ref
    else:
        local = urlsplit(ref)
        assert not local.scheme and not local.netloc and local.path, ref
        asset = Path('docs') / local.path
        if local.path.endswith("/"):
            asset = asset / "index.html"
        assert asset.is_file(), ref
        if attrs.get('as') == 'font':
            assert asset.read_bytes()[:4] == b'wOF2', ref
            assert local.path in Path('docs/kyoto.css').read_text(), ref
movie = product['video']
player, = [a for tag, a in page.tags if tag == 'video']
clip, = [a for tag, a in page.tags if tag == 'source' and a.get('type') == 'video/mp4']
captions, = [a for tag, a in page.tags if tag == 'track' and a.get('kind') == 'captions']
assert 'controls' in player and 'autoplay' not in player
assert player['aria-labelledby'] in ids
assert movie['contentUrl'] == product['url'] + clip['src']
assert movie['thumbnailUrl'] == product['url'] + player['poster']
assert (Path('docs') / player['poster']).is_file()
assert captions['srclang'] == 'en'
assert (Path('docs') / captions['src']).read_text().startswith('WEBVTT')
readme = Path('README.md').read_text()
assert product['url'] + '#demo' in readme and 'demo' in ids
assert movie['contentUrl'] in readme
assert re.search(r'^https://github.com/user-attachments/assets/[0-9a-f-]+$', readme, re.M)
version = product['softwareVersion']
release = f"https://github.com/sickn33/BarraChiara/releases/download/v{version}/"
archive = release + f"BarraChiara-{version}.zip"
dmg = release + f"BarraChiara-{version}-arm64.dmg"
assert product['downloadUrl'] == dmg and product['installUrl'] == product['url'] + '#install'
for url in (archive, dmg, dmg + '.sha256', release + 'SHA256SUMS'):
    assert url in readme and any(a.get('href') == url for _, a in page.tags), url
formula = Path('Formula/barrachiara.rb').read_text()
assert f'url "{archive}"' in formula and f'version "{version}"' in formula
assert re.search(r'sha256 "[0-9a-f]{64}"', formula)
command = unescape(re.search(r'<code id="brew-command">([^<]+)</code>', source)[1])
assert command in readme and command.endswith('&& barrachiara-install')
assert 'Gatekeeper' in source and 'Gatekeeper' in readme
base_version, beta = version.split("-beta.")
assert f"{base_version} BETA {beta}" in source and f"beta {beta}</em>" in source
assert 'Follow macOS Live Activities' in source and 'Follow macOS Live Activities' in readme
panel, = [a for tag, a in page.tags if tag == 'img' and a.get('src') == 'panel.png']
assert struct.unpack('>II', Path('docs/panel.png').read_bytes()[16:24]) == (int(panel['width']), int(panel['height']))
print('Documentation checks passed')
