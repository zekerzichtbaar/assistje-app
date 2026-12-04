"""Zet de bewegende tekeningen om naar lib/core/widgets/glyph_motion_data.dart.

Invoer: motion_tagged.json (SVG per icoon, bewegende onderdelen met data-m) en
bbox.json (fill-box per onderdeel, uit headless Chrome). Zie README.md.
Gebruik: python3 motion_to_dart.py <motion_tagged.json> <bbox.json> <uit.dart>
"""
import json
import re
import sys
import xml.etree.ElementTree as ET

tagged, bboxes, target = sys.argv[1:4]
d = json.load(open(tagged))
bb = json.load(open(bboxes))


def ser(e):
    return ET.tostring(e, encoding='unicode', short_empty_elements=False)


def clean(e):
    c = ET.Element(e.tag, {k: v for k, v in e.attrib.items() if k not in ('class', 'style', 'data-m')})
    c.text = e.text
    for ch in e:
        cc = clean(ch)
        cc.tail = ch.tail
        c.append(cc)
    return c


def has_anim(e):
    return 'data-m' in e.attrib or any(has_anim(c) for c in e)


def fmt(v):
    return repr(float(round(v, 3)))


def layers(children):
    out, buf = [], []

    def flush():
        if buf:
            out.append("_SvgLayer(r'''" + ''.join(buf) + "''')")
            buf.clear()

    for ch in children:
        if 'data-m' in ch.attrib:
            flush()
            cls = ch.attrib['class']
            anim = re.search(r'animate-glyph-(\w+)', cls).group(1)
            origin = re.search(r' origin-([\w-]+)', cls).group(1)
            delay = int(re.search(r'animation-delay:(\d+)ms', ch.attrib.get('style', 'animation-delay:0ms')).group(1))
            x, y, w, h = bb[ch.attrib['data-m']]
            ox, oy = {
                'bottom': (x + w / 2, y + h),
                'center': (x + w / 2, y + h / 2),
                'left': (x, y + h / 2),
                'top-right': (x + w, y),
            }[origin]
            inner = layers(list(ch)) if ch.tag == 'g' else ["_SvgLayer(r'''" + ser(clean(ch)) + "''')"]
            out.append(f"_AnimLayer(_Anim.{anim}, {fmt(ox)}, {fmt(oy)}, {delay}, [{', '.join(inner)}])")
        else:
            assert not has_anim(ch), ch.tag
            buf.append(ser(clean(ch)))
    flush()
    return out


lines = [
    "// GEGENEREERD uit vogels3 resources/js/Components/Glyph.tsx met `playing`",
    "// (tool/glyphs/motion.tsx; draaipunten uit headless Chrome, getBBox).",
    "// Niet met de hand bewerken; zie tool/glyphs/README.md.",
    "// ignore_for_file: lines_longer_than_80_chars",
    "",
    "part of 'glyph.dart';",
    "",
    "const Map<GlyphName, _Scene> _motion = {",
]
for name, svg in d.items():
    root = ET.fromstring(svg)
    defs, kids = '', []
    for ch in root:
        if ch.tag == 'defs':
            defs = ser(clean(ch))
        else:
            kids.append(ch)
    lines.append(f"  GlyphName.{name}: _Scene(r'''{defs}''', [{', '.join(layers(kids))}]),")
lines.append("};")
open(target, 'w').write('\n'.join(lines) + '\n')
