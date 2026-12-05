// Pure logic: no DOM, no storage. Everything here is covered by tests/logic.test.mjs.

export const MEALS = [
  ['breakfast', 'Aamiainen'],
  ['lunch', 'Lounas'],
  ['dinner', 'Päivällinen'],
  ['snack', 'Välipalat'],
];

export const TIMINGS = [
  ['morning', 'Aamu'],
  ['withMeal', 'Aterian kanssa'],
  ['pre', 'Ennen treeniä'],
  ['post', 'Treenin jälkeen'],
  ['evening', 'Ilta'],
];

export const LOW_STOCK_DOSES = 7;

export const DEFAULT_SETTINGS = {
  trainingKcal: 2800,
  restKcal: 2500,
  protein: 160,
  carbs: 300,
  fat: 80,
  trainingWeekdays: [1, 3, 5],
};

// ---- Dates ("YYYY-MM-DD" keys in local time) ----

export function dayKey(date = new Date()) {
  const d = new Date(date);
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${d.getFullYear()}-${m}-${day}`;
}

export function addDays(key, n) {
  const [y, m, d] = key.split('-').map(Number);
  return dayKey(new Date(y, m - 1, d + n));
}

/** Monday = 1 … Sunday = 7. */
export function weekday(key) {
  const [y, m, d] = key.split('-').map(Number);
  const w = new Date(y, m - 1, d).getDay();
  return w === 0 ? 7 : w;
}

// ---- Macros ----

export const zero = () => ({ kcal: 0, protein: 0, carbs: 0, fat: 0 });

export const add = (a, b) => ({
  kcal: a.kcal + b.kcal,
  protein: a.protein + b.protein,
  carbs: a.carbs + b.carbs,
  fat: a.fat + b.fat,
});

export const scale = (m, f) => ({
  kcal: m.kcal * f,
  protein: m.protein * f,
  carbs: m.carbs * f,
  fat: m.fat * f,
});

/** Macros of one serving of a food or one dose of a supplement. */
export const macrosOf = (x) => ({
  kcal: Number(x.kcal) || 0,
  protein: Number(x.protein) || 0,
  carbs: Number(x.carbs) || 0,
  fat: Number(x.fat) || 0,
});

// ---- Nutrition day ----

export function isTrainingDay({ workouts, settings, day }) {
  const trained = workouts.some(
    (w) => w.day === day && (w.finishedAt || w.exercises.some((e) => e.sets.some((s) => s.done))),
  );
  return trained || settings.trainingWeekdays.includes(weekday(day));
}

export function nutritionDay({ foods, meals, supplements, suppLogs, settings, workouts, day }) {
  const foodById = new Map(foods.map((f) => [f.id, f]));
  const suppById = new Map(supplements.map((s) => [s.id, s]));

  const kcalOn = (key) => {
    let kcal = 0;
    for (const m of meals) {
      const f = m.day === key && foodById.get(m.foodId);
      if (f) kcal += macrosOf(f).kcal * m.servings;
    }
    for (const l of suppLogs) {
      const s = l.day === key && suppById.get(l.supplementId);
      if (s) kcal += macrosOf(s).kcal;
    }
    return kcal;
  };

  const entries = [];
  let food = zero();
  for (const m of meals) {
    if (m.day !== day) continue;
    const f = foodById.get(m.foodId);
    if (!f) continue;
    const macros = scale(macrosOf(f), m.servings);
    entries.push({
      id: m.id,
      meal: m.meal,
      name: f.name,
      servingLabel: f.servingLabel,
      servings: m.servings,
      macros,
      ts: m.ts || 0,
    });
    food = add(food, macros);
  }
  entries.sort((a, b) => a.ts - b.ts);

  let supp = zero();
  for (const l of suppLogs) {
    if (l.day !== day) continue;
    const s = suppById.get(l.supplementId);
    if (s) supp = add(supp, macrosOf(s));
  }

  const training = isTrainingDay({ workouts, settings, day });
  const week = [];
  for (let i = 6; i >= 0; i--) week.push({ day: addDays(day, -i), kcal: kcalOn(addDays(day, -i)) });

  return {
    day,
    entries,
    food,
    supp,
    total: add(food, supp),
    isTraining: training,
    kcalTarget: training ? settings.trainingKcal : settings.restKcal,
    week,
  };
}

// ---- Supplements ----

export function nextStock(s, taken) {
  if (!(s.containerServings > 0)) return s.servingsLeft || 0;
  const left = s.servingsLeft || 0;
  return taken ? Math.max(0, left - 1) : Math.min(s.containerServings, left + 1);
}

export const isLow = (s) => s.containerServings > 0 && s.servingsLeft <= LOW_STOCK_DOSES;

export function checklist({ supplements, suppLogs, day }) {
  const taken = new Set(suppLogs.filter((l) => l.day === day).map((l) => l.supplementId));
  const order = (t) => {
    const i = TIMINGS.findIndex(([k]) => k === t);
    return i < 0 ? TIMINGS.length : i;
  };
  const rows = supplements
    .map((s) => ({ supplement: s, taken: taken.has(s.id), low: isLow(s) }))
    .sort(
      (a, b) =>
        order(a.supplement.timing) - order(b.supplement.timing) ||
        a.supplement.name.localeCompare(b.supplement.name, 'fi'),
    );
  return {
    rows,
    takenCount: rows.filter((r) => r.taken).length,
    low: rows.filter((r) => r.low),
  };
}

// ---- Saved foods ----

/** Foods, most recently eaten first, never-eaten ones by name. */
export function foodLibrary(foods, meals) {
  const last = new Map();
  for (const m of meals) last.set(m.foodId, Math.max(last.get(m.foodId) || 0, m.ts || 0));
  return [...foods].sort(
    (a, b) => (last.get(b.id) || 0) - (last.get(a.id) || 0) || a.name.localeCompare(b.name, 'fi'),
  );
}

// ---- Workouts ----

export const est1RM = (weight, reps) => (reps > 0 ? weight * (1 + reps / 30) : 0);

const doneSets = (e) => e.sets.filter((s) => s.done && s.reps > 0);

export function workoutVolume(w) {
  let v = 0;
  for (const e of w.exercises) for (const s of doneSets(e)) v += (s.weight || 0) * s.reps;
  return v;
}

/** Done sets of an exercise from the most recent finished workout that had it. */
export function lastPerformance(workouts, name, excludeId) {
  const key = name.trim().toLowerCase();
  const past = workouts
    .filter((w) => w.finishedAt && w.id !== excludeId)
    .sort((a, b) => b.finishedAt - a.finishedAt);
  for (const w of past) {
    const e = w.exercises.find((x) => x.name.trim().toLowerCase() === key);
    const sets = e ? doneSets(e) : [];
    if (sets.length) return sets;
  }
  return null;
}

export function personalBests(workouts) {
  const best = new Map();
  for (const w of workouts) {
    if (!w.finishedAt) continue;
    for (const e of w.exercises) {
      const key = e.name.trim().toLowerCase();
      for (const s of doneSets(e)) {
        const cur = best.get(key) || { name: e.name, weight: 0, oneRM: 0, day: w.day };
        if (s.weight > cur.weight) cur.weight = s.weight;
        const rm = est1RM(s.weight, s.reps);
        if (rm > cur.oneRM) {
          cur.oneRM = rm;
          cur.day = w.day;
        }
        best.set(key, cur);
      }
    }
  }
  return [...best.values()].sort((a, b) => a.name.localeCompare(b.name, 'fi'));
}

/** Workouts and volume for the last `weeks` weeks (Monday-based), newest first. */
export function weeklySummary(workouts, today, weeks = 4) {
  const monday = addDays(today, -(weekday(today) - 1));
  const out = [];
  for (let i = 0; i < weeks; i++) {
    const start = addDays(monday, -7 * i);
    const end = addDays(start, 6);
    const ws = workouts.filter((w) => w.finishedAt && w.day >= start && w.day <= end);
    out.push({ start, count: ws.length, volume: ws.reduce((a, w) => a + workoutVolume(w), 0) });
  }
  return out;
}

/** A fresh workout using the exercises of an older one, sets copied but not done. */
export function workoutFrom(template, id, day, now) {
  return {
    id,
    day,
    name: template.name,
    startedAt: now,
    finishedAt: null,
    exercises: template.exercises
      .filter((e) => e.sets.length)
      .map((e) => ({
        name: e.name,
        sets: e.sets.map((s) => ({ weight: s.weight, reps: s.reps, done: false })),
      })),
  };
}

/** Drops sets that were never done and exercises left empty. Null when nothing is left. */
export function finishWorkout(w, now) {
  const exercises = w.exercises
    .map((e) => ({ ...e, sets: e.sets.filter((s) => s.done) }))
    .filter((e) => e.sets.length);
  return exercises.length ? { ...w, exercises, finishedAt: now } : null;
}
