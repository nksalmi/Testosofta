// Open Food Facts: free, no key, CORS-enabled, so it can be called straight from the browser.
// Data is per 100 g unless the product states a serving size.

const FIELDS = 'code,product_name,brands,nutriments,serving_size,serving_quantity';
const BASE = 'https://world.openfoodfacts.org';

/** Turns an Open Food Facts product into the app's food shape, or null if it has no energy data. */
export function mapProduct(p) {
  const n = p?.nutriments || {};
  const per100 = (k) => Number(n[`${k}_100g`]);
  const kcal100 =
    Number.isFinite(per100('energy-kcal')) ? per100('energy-kcal')
    : Number.isFinite(Number(n['energy_100g'])) ? Number(n['energy_100g']) / 4.184
    : NaN;
  if (!Number.isFinite(kcal100) || !p.product_name) return null;

  const grams = Number(p.serving_quantity);
  const useServing = grams > 0 && grams < 1000;
  const f = useServing ? grams / 100 : 1;
  const r = (x) => Math.round((Number.isFinite(x) ? x : 0) * f * 10) / 10;
  return {
    name: p.brands ? `${p.product_name} (${String(p.brands).split(',')[0].trim()})` : p.product_name,
    servingLabel: useServing ? p.serving_size || `${grams} g` : '100 g',
    kcal: Math.round(kcal100 * f),
    protein: r(per100('proteins')),
    carbs: r(per100('carbohydrates')),
    fat: r(per100('fat')),
    source: 'off',
    code: p.code || '',
  };
}

export async function searchFoods(query, fetchFn = fetch) {
  const url =
    `${BASE}/cgi/search.pl?search_simple=1&action=process&json=1&page_size=24` +
    `&fields=${FIELDS}&search_terms=${encodeURIComponent(query)}`;
  const res = await fetchFn(url);
  if (!res.ok) throw new Error(`Haku epäonnistui (${res.status})`);
  const data = await res.json();
  return (data.products || []).map(mapProduct).filter(Boolean);
}

export async function lookupBarcode(code, fetchFn = fetch) {
  const clean = String(code).replace(/\D/g, '');
  if (clean.length < 8) throw new Error('Viivakoodi on liian lyhyt');
  const res = await fetchFn(`${BASE}/api/v2/product/${clean}.json?fields=${FIELDS}`);
  if (!res.ok) throw new Error(`Haku epäonnistui (${res.status})`);
  const data = await res.json();
  const food = data.status === 1 ? mapProduct({ ...data.product, code: clean }) : null;
  if (!food) throw new Error('Tuotetta ei löytynyt tai siitä puuttuu ravintotieto');
  return food;
}
