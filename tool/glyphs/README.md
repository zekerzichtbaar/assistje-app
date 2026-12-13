# Glyph-tekeningen opnieuw genereren

`lib/core/widgets/glyph_data.dart` komt uit vogels3 `resources/js/Components/Glyph.tsx`:
elk icoon in de tonen `color` en `quiet`, op 24 en 18 (lijndikte), via
`renderToStaticMarkup`. De grijze toon krijgt `{paper}`/`{ink}` als placeholder voor de
themakleuren.

```sh
V=~/Sites/vogels3
NODE_PATH=$V/node_modules $V/node_modules/.bin/esbuild tool/glyphs/render.tsx --bundle \
  --platform=node --jsx=automatic --outfile=/tmp/render.cjs --alias:@=$V/resources/js
NODE_PATH=$V/node_modules node /tmp/render.cjs > /tmp/glyphs.json
```

Zet daarna `/tmp/glyphs.json` om naar `glyph_data.dart` (vier maps `_color`, `_colorSmall`,
`_quiet`, `_quietSmall`, sleutel `GlyphName.<naam>`, waarde de SVG zonder `class`,
`aria-hidden`, `width` en `height`) en houd de enum in `glyph.dart` gelijk aan de namen.

`thermometer` ("Ziek" op de afmeld-sheet) staat niet in vogels3: die komt van het bord
`docs/slides/stijl-kern/ontwerp/Afmelden.dc.html` en is met de hand toegevoegd. Neem hem
over na het genereren.

## Bewegingsjes (`glyph_motion_data.dart`)

De tabbalk-tekeningen bewegen per onderdeel (`playing` in `Glyph.tsx`). Opnieuw genereren:

```sh
V=~/Sites/vogels3; S=/tmp/glyph
NODE_PATH=$V/node_modules $V/node_modules/.bin/esbuild tool/glyphs/motion.tsx --bundle \
  --platform=node --jsx=automatic --outfile=$S/motion.cjs --alias:@=$V/resources/js
NODE_PATH=$V/node_modules node $S/motion.cjs > $S/motion.json
```

Geef in `motion.json` elk element met `animate-glyph` een attribuut `data-m="<icoon>:<n>"`
(→ `motion_tagged.json`), zet alle SVG's in een HTML-pagina die per `[data-m]` `getBBox()`
opschrijft, en laat headless Chrome die uitrekenen
(`"Google Chrome" --headless=new --dump-dom file://…/bbox.html` → `bbox.json`). Dan:

```sh
python3 tool/glyphs/motion_to_dart.py $S/motion_tagged.json $S/bbox.json \
  lib/core/widgets/glyph_motion_data.dart
```

De keyframes, duur en curves staan met de hand in `glyph_motion.dart` (uit vogels3
`tailwind.config.js`, `glyph-*`); houd die gelijk als het web ze verandert.
