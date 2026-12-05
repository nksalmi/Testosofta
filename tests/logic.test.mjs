import test from 'node:test';
import assert from 'node:assert/strict';
import * as L from '../js/logic.js';
import { mapProduct, searchFoods, lookupBarcode } from '../js/off.js';

// Wednesday 7 October 2026.
const DAY = '2026-10-07';
const settings = { ...L.DEFAULT_SETTINGS, trainingWeekdays: [3] };
const base = { foods: [], meals: [], supplements: [], suppLogs: [], workouts: [], settings, day: DAY };

test('dates: keys, arithmetic across month ends, weekday numbering', () => {
  assert.equal(L.addDays('2026-10-31', 1), '2026-11-01');
  assert.equal(L.addDays('2026-03-01', -1), '2026-02-28');
  assert.equal(L.weekday('2026-10-07'), 3);
  assert.equal(L.weekday('2026-10-11'), 7);
  assert.equal(L.weekday('2026-10-05'), 1);
});

test('nutritionDay: servings scale the food macros', () => {
  const foods = [{ id: 'f1', name: 'Kaura', servingLabel: '100 g', kcal: 200, protein: 30, carbs: 20, fat: 4 }];
  const meals = [{ id: 'm1', day: DAY, meal: 'breakfast', foodId: 'f1', servings: 1.5, ts: 1 }];
  const d = L.nutritionDay({ ...base, foods, meals });
  assert.deepEqual(d.total, { kcal: 300, protein: 45, carbs: 30, fat: 6 });
  assert.equal(d.entries.length, 1);
  assert.equal(d.entries[0].name, 'Kaura');
});

test('nutritionDay: empty day, and entries of unknown foods are skipped', () => {
  const empty = L.nutritionDay(base);
  assert.deepEqual(empty.total, L.zero());
  assert.deepEqual(empty.week.map((w) => w.kcal), [0, 0, 0, 0, 0, 0, 0]);
  const orphan = L.nutritionDay({ ...base, meals: [{ id: 'm', day: DAY, meal: 'lunch', foodId: 'gone', servings: 1 }] });
  assert.equal(orphan.entries.length, 0);
});

test('nutritionDay: other days stay out of the totals but count in the week', () => {
  const foods = [{ id: 'f', name: 'Riisi', servingLabel: '1', kcal: 100, protein: 0, carbs: 0, fat: 0 }];
  const at = (day, servings, id) => ({ id, day, meal: 'lunch', foodId: 'f', servings, ts: 1 });
  const meals = [
    at(DAY, 1, 'a'),
    at(L.addDays(DAY, -1), 2, 'b'),
    at(L.addDays(DAY, -6), 3, 'c'),
    at(L.addDays(DAY, -7), 9, 'd'), // outside the 7 days
  ];
  const d = L.nutritionDay({ ...base, foods, meals });
  assert.equal(d.total.kcal, 100);
  assert.deepEqual(d.week.map((w) => w.kcal), [300, 0, 0, 0, 0, 200, 100]);
});

test('nutritionDay: supplements count only when taken, and add to the week', () => {
  const supplements = [
    { id: 's1', name: 'Heraproteiini', kcal: 120, protein: 24, carbs: 2, fat: 1 },
    { id: 's2', name: 'Kreatiini' },
  ];
  const suppLogs = [{ id: 'l', supplementId: 's2', day: DAY }];
  assert.deepEqual(L.nutritionDay({ ...base, supplements, suppLogs }).supp, L.zero());
  suppLogs.push({ id: 'l2', supplementId: 's1', day: DAY });
  const d = L.nutritionDay({ ...base, supplements, suppLogs });
  assert.deepEqual(d.supp, { kcal: 120, protein: 24, carbs: 2, fat: 1 });
  assert.equal(d.week[6].kcal, 120);
});

test('training day: scheduled weekday, or a finished workout on a rest day', () => {
  assert.equal(L.nutritionDay(base).isTraining, true); // Wednesday is scheduled
  assert.equal(L.nutritionDay(base).kcalTarget, settings.trainingKcal);
  const tuesday = L.addDays(DAY, -1);
  assert.equal(L.nutritionDay({ ...base, day: tuesday }).isTraining, false);
  assert.equal(L.nutritionDay({ ...base, day: tuesday }).kcalTarget, settings.restKcal);
  const workouts = [{ id: 'w', day: tuesday, finishedAt: 5, exercises: [] }];
  assert.equal(L.nutritionDay({ ...base, day: tuesday, workouts }).isTraining, true);
  // an unfinished workout with nothing done does not count
  const idle = [{ id: 'w', day: tuesday, finishedAt: null, exercises: [{ name: 'x', sets: [{ done: false }] }] }];
  assert.equal(L.nutritionDay({ ...base, day: tuesday, workouts: idle }).isTraining, false);
});

test('supplement stock follows ticking and un-ticking, and is bounded', () => {
  const s = { containerServings: 30, servingsLeft: 30 };
  assert.equal(L.nextStock(s, true), 29);
  assert.equal(L.nextStock({ ...s, servingsLeft: 29 }, false), 30);
  assert.equal(L.nextStock(s, false), 30); // never above a full container
  assert.equal(L.nextStock({ ...s, servingsLeft: 0 }, true), 0); // never below zero
  assert.equal(L.nextStock({ containerServings: 0, servingsLeft: 0 }, true), 0); // untracked
});

test('checklist: ordered by timing then name, low stock flagged', () => {
  const supplements = [
    { id: '1', name: 'Magnesium', timing: 'evening', containerServings: 0, servingsLeft: 0 },
    { id: '2', name: 'Kreatiini', timing: 'morning', containerServings: 30, servingsLeft: 5 },
    { id: '3', name: 'Kofeiini', timing: 'pre', containerServings: 60, servingsLeft: 40 },
    { id: '4', name: 'Aamu-C', timing: 'morning', containerServings: 0, servingsLeft: 0 },
  ];
  const c = L.checklist({ supplements, suppLogs: [{ supplementId: '3', day: DAY }], day: DAY });
  assert.deepEqual(c.rows.map((r) => r.supplement.name), ['Aamu-C', 'Kreatiini', 'Kofeiini', 'Magnesium']);
  assert.equal(c.takenCount, 1);
  assert.deepEqual(c.low.map((r) => r.supplement.name), ['Kreatiini']);
});

test('foodLibrary: latest eaten first, then by name', () => {
  const foods = [{ id: 'a', name: 'Banaani' }, { id: 'b', name: 'Omena' }, { id: 'c', name: 'Kirsikka' }];
  const meals = [{ foodId: 'a', ts: 10 }, { foodId: 'c', ts: 5 }, { foodId: 'c', ts: 2 }];
  assert.deepEqual(L.foodLibrary(foods, meals).map((f) => f.name), ['Banaani', 'Kirsikka', 'Omena']);
});

const lift = (id, day, finishedAt, name, sets) => ({
  id,
  day,
  finishedAt,
  exercises: [{ name, sets: sets.map(([weight, reps, done = true]) => ({ weight, reps, done })) }],
});

test('workouts: volume counts done sets only; 1RM estimate', () => {
  const w = lift('w', DAY, 1, 'Penkki', [[60, 10], [60, 10], [80, 5, false]]);
  assert.equal(L.workoutVolume(w), 1200);
  assert.equal(L.est1RM(60, 0), 0);
  assert.ok(Math.abs(L.est1RM(100, 5) - 116.67) < 0.01);
});

test('lastPerformance: latest finished workout with the exercise, case-insensitive', () => {
  const workouts = [
    lift('a', '2026-09-01', 100, 'Penkki', [[50, 8]]),
    lift('b', '2026-09-08', 200, 'penkki', [[55, 8]]),
    lift('c', '2026-09-15', 300, 'Maastaveto', [[100, 5]]),
    lift('d', '2026-09-20', null, 'Penkki', [[999, 1]]), // unfinished
  ];
  assert.deepEqual(L.lastPerformance(workouts, 'Penkki').map((s) => s.weight), [55]);
  assert.equal(L.lastPerformance(workouts, 'Soutu'), null);
  assert.equal(L.lastPerformance(workouts, 'Penkki', 'b').at(0).weight, 50); // excluding b
});

test('personalBests: best weight and best estimated 1RM per exercise', () => {
  const workouts = [
    lift('a', '2026-09-01', 1, 'Penkki', [[60, 10], [80, 3]]),
    lift('b', '2026-09-08', 2, 'Penkki', [[70, 8]]),
  ];
  const [pb] = L.personalBests(workouts);
  assert.equal(pb.weight, 80);
  assert.equal(pb.day, '2026-09-08'); // 70 x 8 ~ 88.7 beats 80 x 3 ~ 88 and 60 x 10 ~ 80
});

test('weeklySummary: Monday-based weeks, newest first', () => {
  const workouts = [
    lift('a', '2026-10-05', 1, 'X', [[100, 10]]), // Monday this week
    lift('b', '2026-10-07', 2, 'X', [[50, 10]]),
    lift('c', '2026-09-30', 3, 'X', [[10, 10]]), // previous week
  ];
  const [thisWeek, lastWeek] = L.weeklySummary(workouts, DAY, 2);
  assert.equal(thisWeek.start, '2026-10-05');
  assert.deepEqual([thisWeek.count, thisWeek.volume], [2, 1500]);
  assert.deepEqual([lastWeek.count, lastWeek.volume], [1, 100]);
});

test('workoutFrom copies exercises as not done; finishWorkout drops undone sets', () => {
  const tpl = lift('t', DAY, 1, 'Kyykky', [[100, 5], [100, 5]]);
  tpl.name = 'Jalat';
  const w = L.workoutFrom(tpl, 'n', DAY, 9);
  assert.equal(w.finishedAt, null);
  assert.ok(w.exercises[0].sets.every((s) => s.done === false && s.weight === 100));

  w.exercises[0].sets[0].done = true;
  const fin = L.finishWorkout(w, 10);
  assert.equal(fin.exercises[0].sets.length, 1);
  assert.equal(fin.finishedAt, 10);
  assert.equal(L.finishWorkout(L.workoutFrom(tpl, 'n', DAY, 9), 10), null); // nothing done
});

test('Open Food Facts: per-100 g and per-serving mapping, missing data', () => {
  const p = {
    code: '123',
    product_name: 'Jogurtti',
    brands: 'Valio, Muu',
    nutriments: { 'energy-kcal_100g': 60, proteins_100g: 10, carbohydrates_100g: 4, fat_100g: 0.2 },
  };
  assert.deepEqual(mapProduct(p), {
    name: 'Jogurtti (Valio)',
    servingLabel: '100 g',
    kcal: 60,
    protein: 10,
    carbs: 4,
    fat: 0.2,
    source: 'off',
    code: '123',
  });
  const served = mapProduct({ ...p, serving_size: '200 g', serving_quantity: 200 });
  assert.equal(served.servingLabel, '200 g');
  assert.equal(served.kcal, 120);
  assert.equal(served.protein, 20);
  // kJ only
  assert.equal(mapProduct({ product_name: 'X', nutriments: { energy_100g: 418.4 } }).kcal, 100);
  // no energy or no name
  assert.equal(mapProduct({ product_name: 'X', nutriments: {} }), null);
  assert.equal(mapProduct({ nutriments: { 'energy-kcal_100g': 1 } }), null);
});

test('Open Food Facts: search and barcode use the API and handle failures', async () => {
  const product = { code: '1', product_name: 'A', nutriments: { 'energy-kcal_100g': 50 } };
  const ok = (body) => async () => ({ ok: true, json: async () => body });
  assert.equal((await searchFoods('a', ok({ products: [product, { product_name: 'no data' }] }))).length, 1);
  assert.equal((await lookupBarcode('6414893400012', ok({ status: 1, product }))).name, 'A');
  await assert.rejects(lookupBarcode('6414893400012', ok({ status: 0 })), /ei löytynyt/);
  await assert.rejects(lookupBarcode('123', ok({})), /lyhyt/);
  await assert.rejects(searchFoods('a', async () => ({ ok: false, status: 503 })), /503/);
});
