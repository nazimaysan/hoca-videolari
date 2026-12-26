import i4 from '@fontsource/inter/files/inter-latin-400-normal.woff2?url';
import i4x from '@fontsource/inter/files/inter-latin-ext-400-normal.woff2?url';
import i6 from '@fontsource/inter/files/inter-latin-600-normal.woff2?url';
import i6x from '@fontsource/inter/files/inter-latin-ext-600-normal.woff2?url';
import i8 from '@fontsource/inter/files/inter-latin-800-normal.woff2?url';
import i8x from '@fontsource/inter/files/inter-latin-ext-800-normal.woff2?url';
import an from '@fontsource/anton/files/anton-latin-400-normal.woff2?url';
import anx from '@fontsource/anton/files/anton-latin-ext-400-normal.woff2?url';
import be from '@fontsource/bebas-neue/files/bebas-neue-latin-400-normal.woff2?url';
import bex from '@fontsource/bebas-neue/files/bebas-neue-latin-ext-400-normal.woff2?url';
import mo from '@fontsource/montserrat/files/montserrat-latin-800-normal.woff2?url';
import mox from '@fontsource/montserrat/files/montserrat-latin-ext-800-normal.woff2?url';
import po from '@fontsource/poppins/files/poppins-latin-700-normal.woff2?url';
import pox from '@fontsource/poppins/files/poppins-latin-ext-700-normal.woff2?url';
import pl from '@fontsource/playfair-display/files/playfair-display-latin-700-normal.woff2?url';
import plx from '@fontsource/playfair-display/files/playfair-display-latin-ext-700-normal.woff2?url';
import type { Font } from '../project/types';

const LATIN = 'U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+2000-206F,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215,U+FEFF,U+FFFD';
const EXT = 'U+0100-0130,U+0132-0151,U+0154-02BA,U+1E00-1E9F,U+1EF2-1EFF,U+20A0-20AB,U+20AD-20C0';
const FILES: [string, string, string, string][] = [['Inter', '400', i4, i4x], ['Inter', '600', i6, i6x], ['Inter', '800', i8, i8x], ['Anton', '400', an, anx], ['Bebas Neue', '400', be, bex], ['Montserrat', '800', mo, mox], ['Poppins', '700', po, pox], ['Playfair Display', '700', pl, plx]];
/** The heaviest weight shipped for each family, used for titles. */
export const WEIGHT: Record<Font, number> = { Inter: 800, Anton: 400, 'Bebas Neue': 400, Montserrat: 800, Poppins: 700, 'Playfair Display': 700 };

let ready: Promise<void> | null = null;
/** Works on the page and in a worker. Turkish letters live in the latin-ext files. */
export function loadFonts(): Promise<void> {
  const set = (self as unknown as { document?: Document; fonts?: FontFaceSet }).document?.fonts ?? (self as unknown as { fonts: FontFaceSet }).fonts;
  return (ready ??= Promise.all(FILES.flatMap(([family, weight, a, b]) => [[a, LATIN], [b, EXT]].map(async ([url, unicodeRange]) => {
    const data = await (await fetch(new URL(url, self.location.href))).arrayBuffer();
    const f = new FontFace(family, data, { weight, unicodeRange }); await f.load(); set.add(f);
  }))).then(() => undefined));
}
