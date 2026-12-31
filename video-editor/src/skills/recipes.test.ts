import { expect, it } from 'vitest';
import { existsSync } from 'node:fs';
import { isRecipe, KIND_OF, RECIPES } from './recipes';
it('gives every recipe rules, facts, an example and a poster', () => { for (const r of RECIPES) { expect(isRecipe(r.id)).toBe(true); expect(r.rules.split('\n').length).toBeGreaterThan(5); expect(r.facts).toBeTruthy(); for (const x of ['mp4', 'jpg']) expect(existsSync(`public/recipes/${r.id.slice(7)}.${x}`), `${r.id}.${x}`).toBe(true); } expect(new Set(RECIPES.map((r) => r.id)).size).toBe(RECIPES.length); });
it('only names kinds for recipes that exist', () => { for (const id of Object.keys(KIND_OF)) expect(RECIPES.some((r) => r.id === id)).toBe(true); });
