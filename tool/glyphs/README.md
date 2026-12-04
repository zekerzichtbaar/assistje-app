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
