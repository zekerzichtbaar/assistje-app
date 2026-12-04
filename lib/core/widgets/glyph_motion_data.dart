// GEGENEREERD uit vogels3 resources/js/Components/Glyph.tsx met `playing`
// (tool/glyphs/motion.tsx; draaipunten uit headless Chrome, getBBox).
// Niet met de hand bewerken; zie tool/glyphs/README.md.
// ignore_for_file: lines_longer_than_80_chars

part of 'glyph.dart';

const Map<GlyphName, _Scene> _motion = {
  GlyphName.agenda: _Scene(
    r'''''',
    [
      _AnimLayer(_Anim.flip, 12.0, 20.5, 0, [
        _SvgLayer(
          r'''<rect x="3.5" y="5" width="17" height="15.5" rx="3.2" fill="#ffffff" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></rect><path d="M3.5 8.2a3.2 3.2 0 0 1 3.2-3.2h10.6a3.2 3.2 0 0 1 3.2 3.2V10h-17Z" fill="#61f6a9" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></path><path d="M8.2 3.2v3.6M15.8 3.2v3.6" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></path>''',
        ),
        _AnimLayer(_Anim.pop, 8.7, 14.7, 180, [
          _SvgLayer(
            r'''<rect x="7" y="13" width="3.4" height="3.4" rx="1" fill="#ffc93c" stroke="#0c120d" stroke-width="1.2000000000000002" stroke-linecap="round" stroke-linejoin="round"></rect>''',
          ),
        ]),
        _SvgLayer(
          r'''<path d="M14 14.7h3" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></path>''',
        ),
      ]),
    ],
  ),
  GlyphName.ranking: _Scene(
    r'''''',
    [
      _AnimLayer(_Anim.grow, 5.8, 20.8, 0, [
        _SvgLayer(
          r'''<rect x="2.8" y="12.2" width="6" height="8.6" rx="1.2" fill="#8be6f2" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></rect>''',
        ),
      ]),
      _AnimLayer(_Anim.grow, 18.2, 20.8, 90, [
        _SvgLayer(
          r'''<rect x="15.2" y="14.4" width="6" height="6.4" rx="1.2" fill="#ffb3ab" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></rect>''',
        ),
      ]),
      _AnimLayer(_Anim.grow, 12.0, 20.8, 180, [
        _SvgLayer(
          r'''<rect x="8.8" y="8" width="6.4" height="12.8" rx="1.2" fill="#ffc93c" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></rect>''',
        ),
      ]),
      _AnimLayer(_Anim.pop, 12.0, 4.075, 380, [
        _SvgLayer(
          r'''<path d="M12 1.8l.75 1.5 1.65.25-1.2 1.15.3 1.65-1.5-.8-1.5.8.3-1.65-1.2-1.15 1.65-.25Z" fill="#ffc93c" stroke="#0c120d" stroke-width="1.0499999999999998" stroke-linecap="round" stroke-linejoin="round"></path>''',
        ),
      ]),
    ],
  ),
  GlyphName.poule: _Scene(
    r'''''',
    [
      _SvgLayer(
        r'''<rect x="4" y="3.5" width="16" height="17" rx="3" fill="#ffffff" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></rect><path d="M4 6.5a3 3 0 0 1 3-3h10a3 3 0 0 1 3 3V8H4Z" fill="#61f6a9" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></path>''',
      ),
      _AnimLayer(_Anim.slide, 6.6, 11.7, 60, [
        _SvgLayer(
          r'''<rect x="6.6" y="10.2" width="10.8" height="3" rx="1.5" fill="#ffc93c" stroke="#0c120d" stroke-width="1.2000000000000002" stroke-linecap="round" stroke-linejoin="round"></rect>''',
        ),
      ]),
      _AnimLayer(_Anim.slide, 7.5, 16.2, 160, [
        _SvgLayer(
          r'''<path d="M7.5 16.2h9" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></path>''',
        ),
      ]),
      _AnimLayer(_Anim.slide, 7.5, 18.6, 260, [
        _SvgLayer(
          r'''<path d="M7.5 18.6h6" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></path>''',
        ),
      ]),
    ],
  ),
  GlyphName.football: _Scene(
    r'''<defs><clipPath id="ball-R0"><circle cx="12" cy="11.8" r="8.6"></circle></clipPath></defs>''',
    [
      _AnimLayer(_Anim.shadow, 12.0, 21.4, 0, [
        _SvgLayer(
          r'''<ellipse cx="12" cy="21.4" rx="6.5" ry="1.3" fill="#61f6a9"></ellipse>''',
        ),
      ]),
      _AnimLayer(_Anim.bounce, 12.0, 21.5, 0, [
        _SvgLayer(
          r'''<circle cx="12" cy="11.8" r="8.6" fill="#ffffff"></circle><g clip-path="url(#ball-R0)"><path d="M12.00 6.30L9.24 4.30L10.30 1.05L13.70 1.05L14.76 4.30Z" fill="#0c120d"></path><path d="M17.23 10.10L18.28 6.86L21.69 6.86L22.75 10.10L19.99 12.10Z" fill="#0c120d"></path><path d="M15.23 16.25L18.64 16.25L19.70 19.49L16.94 21.50L14.18 19.49Z" fill="#0c120d"></path><path d="M8.77 16.25L9.82 19.49L7.06 21.50L4.30 19.49L5.36 16.25Z" fill="#0c120d"></path><path d="M6.77 10.10L4.01 12.10L1.25 10.10L2.31 6.86L5.72 6.86Z" fill="#0c120d"></path></g><path d="M12.00 8.90L14.76 10.90L13.70 14.15L10.30 14.15L9.24 10.90Z" fill="#0c120d" stroke="#0c120d" stroke-width="0.8999999999999999" stroke-linecap="round" stroke-linejoin="round"></path><path d="M12.00 8.90L12.00 6.20M14.76 10.90L17.33 10.07M13.70 14.15L15.29 16.33M10.30 14.15L8.71 16.33M9.24 10.90L6.67 10.07" fill="none" stroke="#0c120d" stroke-width="1.125" stroke-linecap="round" stroke-linejoin="round"></path><circle cx="12" cy="11.8" r="8.6" fill="none" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></circle>''',
        ),
      ]),
    ],
  ),
  GlyphName.hockey: _Scene(
    r'''''',
    [
      _AnimLayer(_Anim.swing, 16.5, 3.0, 0, [
        _SvgLayer(
          r'''<path d="M16.5 3 10 16.4c-.7 1.5-2.2 2.4-3.8 2.4H4.2" fill="none" stroke="#0c120d" stroke-width="4.6" stroke-linecap="round" stroke-linejoin="round"></path><path d="M16.5 3 10 16.4c-.7 1.5-2.2 2.4-3.8 2.4H4.2" fill="none" stroke="#ffc93c" stroke-width="1.5999999999999996" stroke-linecap="round" stroke-linejoin="round"></path>''',
        ),
      ]),
      _SvgLayer(
        r'''<circle cx="17.2" cy="17.8" r="2.7" fill="#ff9f5a" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></circle>''',
      ),
    ],
  ),
  GlyphName.volleyball: _Scene(
    r'''''',
    [
      _AnimLayer(_Anim.bounce, 12.0, 20.6, 0, [
        _SvgLayer(
          r'''<circle cx="12" cy="12" r="8.6" fill="#ffc93c" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></circle><path d="M12 3.4c-1.6 3.6-1 7.3 1.4 9.6M20.4 10.4c-3.6-1-7.2.2-9.4 3M5.6 17.8c3-.4 5.7-2.4 7-5.5" fill="none" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></path><path d="M13.4 13c2.6 1.8 4.9 2.3 6.6 1.8" fill="none" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></path>''',
        ),
      ]),
    ],
  ),
  GlyphName.korfball: _Scene(
    r'''''',
    [
      _AnimLayer(_Anim.bounce, 12.0, 20.6, 0, [
        _SvgLayer(
          r'''<circle cx="12" cy="12" r="8.6" fill="#ff9f5a" stroke="#0c120d" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"></circle><path d="M3.4 12h17.2M12 3.4v17.2M6.2 5.8c2.8 3.3 2.8 9.1 0 12.4M17.8 5.8c-2.8 3.3-2.8 9.1 0 12.4" fill="none" stroke="#0c120d" stroke-width="1.275" stroke-linecap="round" stroke-linejoin="round"></path>''',
        ),
      ]),
    ],
  ),
};
