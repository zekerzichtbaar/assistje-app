// Rendert de bewegende tekeningen (Glyph met `playing`) voor glyph_motion.
// Zie tool/glyphs/README.md.
import { renderToStaticMarkup } from 'react-dom/server';
import Glyph from '/Users/patrickvansetten/Sites/assistje-server/resources/js/Components/Glyph';

const names = ['agenda', 'ranking', 'poule', 'football', 'hockey', 'volleyball', 'korfball'] as const;
const out: Record<string, string> = {};
for (const name of names) {
    out[name] = renderToStaticMarkup(<Glyph name={name} tone="color" size={24} playing />);
}
process.stdout.write(JSON.stringify(out));
