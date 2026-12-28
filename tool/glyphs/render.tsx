import { renderToStaticMarkup } from 'react-dom/server';
import Glyph from '/Users/patrickvansetten/Sites/assistje-server/resources/js/Components/Glyph';
import { readFileSync } from 'fs';
const src = readFileSync('/Users/patrickvansetten/Sites/assistje-server/resources/js/Components/Glyph.tsx', 'utf8');
const names = [...src.matchAll(/^\s*\| '([A-Za-z]+)'/gm)].map((m) => m[1]);
const out: Record<string, Record<string, string>> = {};
for (const name of names) {
  out[name] = {};
  for (const tone of ['color', 'quiet'] as const) {
    for (const size of [18, 24]) {
      out[name][`${tone}${size}`] = renderToStaticMarkup(<Glyph name={name as never} tone={tone} size={size} />);
    }
  }
}
process.stdout.write(JSON.stringify(out));
