import * as DB from './db.js';
import * as L from './logic.js';
import { searchFoods, lookupBarcode } from './off.js';

const STORES = ['foods', 'meals', 'supplements', 'suppLogs', 'workouts', 'weights', 'settings'];
const TABS = [
  ['today', 'Tänään'],
  ['workout', 'Treeni'],
  ['food', 'Ravinto'],
  ['supps', 'Lisät'],
  ['progress', 'Kehitys'],
];

const S = {
  foods: [],
  meals: [],
  supplements: [],
  suppLogs: [],
  workouts: [],
  weights: [],
  settings: { id: 'main', ...L.DEFAULT_SETTINGS },
};

const ui = { tab: 'today', nutDay: L.dayKey(), persisted: null };
let sheet = null;

// ---------- helpers ----------

const $ = (sel, root = document) => root.querySelector(sel);
const $$ = (sel, root = document) => [...root.querySelectorAll(sel)];
const esc = (s) =>
  String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
const n0 = (x) => Math.round(x).toLocaleString('fi-FI');
const n1 = (x) => (Math.round(x * 10) / 10).toLocaleString('fi-FI');
const n2 = (x) => (Math.round(x * 100) / 100).toLocaleString('fi-FI');
const num = (v) => Math.max(0, Number(String(v ?? '').replace(',', '.').trim()) || 0);
const uid = () => crypto.randomUUID();
const errMsg = (e) => (e && e.message) || String(e);
const today = () => L.dayKey();
const active = () => S.workouts.find((w) => !w.finishedAt);

function dateOf(key) {
  const [y, m, d] = key.split('-').map(Number);
  return new Date(y, m - 1, d);
}
const fmtDay = (key) => dateOf(key).toLocaleDateString('fi-FI', { weekday: 'long', day: 'numeric', month: 'long' });
const fmtShort = (key) => dateOf(key).toLocaleDateString('fi-FI', { day: 'numeric', month: 'numeric' });
const wdShort = (key) => ['su', 'ma', 'ti', 'ke', 'to', 'pe', 'la'][dateOf(key).getDay()];
const WD_LABELS = ['ma', 'ti', 'ke', 'to', 'pe', 'la', 'su'];

function guessMeal() {
  const h = new Date().getHours();
  return h < 10 ? 'breakfast' : h < 15 ? 'lunch' : h < 21 ? 'dinner' : 'snack';
}
const mealName = (k) => (L.MEALS.find(([key]) => key === k) || [0, k])[1];

// ---------- persistence ----------

async function save(store, obj, { redraw = true } = {}) {
  if (store === 'settings') S.settings = obj;
  else {
    const list = S[store];
    const i = list.findIndex((x) => x.id === obj.id);
    if (i < 0) list.push(obj);
    else list[i] = obj;
  }
  try {
    await DB.put(store, obj);
  } catch (e) {
    alert('Tallennus epäonnistui: ' + errMsg(e));
  }
  if (redraw) render();
}

async function remove(store, id, { redraw = true } = {}) {
  S[store] = S[store].filter((x) => x.id !== id);
  try {
    await DB.del(store, id);
  } catch (e) {
    alert('Poisto epäonnistui: ' + errMsg(e));
  }
  if (redraw) render();
}

async function loadAll() {
  for (const s of STORES) if (s !== 'settings') S[s] = await DB.all(s);
  const rows = await DB.all('settings');
  S.settings = { ...L.DEFAULT_SETTINGS, ...(rows.find((r) => r.id === 'main') || {}), id: 'main' };
}

// ---------- small view pieces ----------

const bar = (v, t) =>
  `<div class="bar ${t > 0 && v > t ? 'over' : ''}"><i style="width:${t > 0 ? Math.min(100, (v / t) * 100) : 0}%"></i></div>`;

const macroBlock = (label, v, t) =>
  `<div><span class="faint">${label}</span><b>${n0(v)} / ${n0(t)} g</b>${bar(v, t)}</div>`;

function totalsCard(d) {
  const t = S.settings;
  return `<div class="card">
    <div class="row between"><div><span class="big">${n0(d.total.kcal)}</span><span class="unit">kcal / ${n0(d.kcalTarget)}</span></div>
    <span class="badge ${d.isTraining ? 'on' : ''}">${d.isTraining ? 'Treenipäivä' : 'Lepopäivä'}</span></div>
    ${bar(d.total.kcal, d.kcalTarget)}
    <div class="macros">${macroBlock('Proteiini', d.total.protein, t.protein)}${macroBlock('Hiilihydr.', d.total.carbs, t.carbs)}${macroBlock('Rasva', d.total.fat, t.fat)}</div>
    ${d.supp.kcal > 0 ? `<p class="faint" style="margin:12px 0 0">Sisältää ${n0(d.supp.kcal)} kcal lisäravinteista</p>` : ''}
  </div>`;
}

function suppRow(r) {
  const s = r.supplement;
  const detail = [s.dose, s.containerServings > 0 ? `${s.servingsLeft} annosta jäljellä` : ''].filter(Boolean).join(' · ');
  return `<div>
    <button class="check ${r.taken ? 'on' : ''}" data-a="supp-toggle" data-id="${s.id}" aria-label="${esc(s.name)}" aria-pressed="${r.taken}">✓</button>
    <div class="grow"><b class="${r.taken ? 'taken' : ''}">${esc(s.name)}</b>${detail ? `<div class="faint ${r.low ? 'warn' : ''}">${esc(detail)}</div>` : ''}</div>
    <button class="icon ghost" data-a="supp-edit" data-id="${s.id}" aria-label="Muokkaa ${esc(s.name)}">✎</button>
  </div>`;
}

// ---------- views ----------

function viewToday() {
  const day = today();
  const d = nutritionDay(day);
  const cl = L.checklist({ supplements: S.supplements, suppLogs: S.suppLogs, day });
  const a = active();
  const done = S.workouts.filter((w) => w.finishedAt && w.day === day);

  let workoutCard;
  if (a) {
    workoutCard = `<div class="row between"><div><b>${esc(a.name)}</b><div class="faint">Treeni käynnissä, ${a.exercises.length} liikettä</div></div><button class="primary" data-a="tab" data-t="workout">Jatka</button></div>`;
  } else if (done.length) {
    workoutCard =
      done.map((w) => `<div class="row between"><b>${esc(w.name)}</b><span class="muted">${n0(L.workoutVolume(w))} kg</span></div>`).join('') +
      `<button class="full" style="margin-top:10px" data-a="w-start" data-go="1">Aloita uusi treeni</button>`;
  } else {
    workoutCard = `<div class="row between"><span class="muted">Ei treeniä vielä</span><button class="primary" data-a="w-start" data-go="1">Aloita treeni</button></div>`;
  }

  return `<h1>Tänään</h1><p class="sub">${esc(fmtDay(day))}</p>
    ${totalsCard(d)}
    <button class="full" style="margin:-4px 0 14px" data-a="food-add" data-meal="${guessMeal()}" data-day="${day}">Lisää ruoka</button>
    <div class="card"><h2>Treeni</h2>${workoutCard}</div>
    <div class="card"><div class="row between"><h2>Lisäravinteet</h2><span class="muted">${cl.takenCount} / ${cl.rows.length}</span></div>
      ${cl.rows.length ? `<div class="list">${cl.rows.map(suppRow).join('')}</div>` : `<span class="muted">Ei lisäravinteita. Lisää ne Lisät-välilehdellä.</span>`}
    </div>`;
}

function nutritionDay(day) {
  return L.nutritionDay({ ...S, day });
}

function viewFood() {
  const day = ui.nutDay;
  const d = nutritionDay(day);
  const isToday = day === today();
  const max = Math.max(d.kcalTarget, ...d.week.map((w) => w.kcal), 1);
  const week = `<div class="card"><h2>Viimeiset 7 päivää</h2><div class="days">${d.week
    .map((w) => `<div class="${w.day === day ? 'today' : ''}"><i style="height:${(w.kcal / max) * 100}%" title="${n0(w.kcal)} kcal"></i><small>${wdShort(w.day)}</small></div>`)
    .join('')}</div></div>`;

  const meals = L.MEALS.map(([key, name]) => {
    const es = d.entries.filter((e) => e.meal === key);
    const kcal = es.reduce((a, e) => a + e.macros.kcal, 0);
    return `<div class="card"><div class="row between"><h2 style="margin:0">${name}${es.length ? ` · ${n0(kcal)} kcal` : ''}</h2>
      <button class="icon" data-a="food-add" data-meal="${key}" data-day="${day}" aria-label="Lisää ruoka: ${name}">+</button></div>
      ${es.length ? `<div class="list">${es.map(entryRow).join('')}</div>` : ''}</div>`;
  }).join('');

  return `<div class="daynav">
      <button class="icon" data-a="nut-day" data-d="-1" aria-label="Edellinen päivä">‹</button>
      <div class="t"><b>${isToday ? 'Tänään' : esc(fmtDay(day))}</b><span class="faint">${isToday ? esc(fmtDay(day)) : ''}</span></div>
      <button class="icon" data-a="nut-day" data-d="1" aria-label="Seuraava päivä" ${isToday ? 'disabled' : ''}>›</button></div>
    ${totalsCard(d)}
    <div class="row" style="margin-bottom:14px"><button class="grow" data-a="targets">Tavoitteet</button></div>
    ${week}${meals}`;
}

function entryRow(e) {
  const amount = e.servings === 1 ? e.servingLabel : `${n2(e.servings)} × ${e.servingLabel}`;
  return `<div><div class="grow"><b>${esc(e.name)}</b><div class="faint">${esc(amount)} · P ${n0(e.macros.protein)} H ${n0(e.macros.carbs)} R ${n0(e.macros.fat)}</div></div>
    <b>${n0(e.macros.kcal)}</b><button class="icon ghost" data-a="meal-del" data-id="${e.id}" aria-label="Poista ${esc(e.name)}">✕</button></div>`;
}

function viewSupps() {
  const cl = L.checklist({ supplements: S.supplements, suppLogs: S.suppLogs, day: today() });
  const groups = L.TIMINGS.map(([key, label]) => {
    const rows = cl.rows.filter((r) => r.supplement.timing === key);
    return rows.length ? `<div class="card"><h2>${label}</h2><div class="list">${rows.map(suppRow).join('')}</div></div>` : '';
  }).join('');
  const low = cl.low.length
    ? `<div class="card" style="border-color:var(--amber)"><b class="warn">Loppumassa</b>${cl.low
        .map((r) => `<div class="muted">${esc(r.supplement.name)}: ${r.supplement.servingsLeft} annosta jäljellä</div>`)
        .join('')}</div>`
    : '';
  return `<h1>Lisäravinteet</h1><p class="sub">${cl.rows.length ? `${cl.takenCount} / ${cl.rows.length} otettu tänään` : 'Lisää ravinteesi, niin voit kuitata ne päivittäin ja seurata purkin riittävyyttä.'}</p>
    ${low}${groups}<button class="full primary" data-a="supp-new">Lisää lisäravinne</button>`;
}

function viewWorkout() {
  const a = active();
  return a ? workoutEditor(a) : workoutHome();
}

function workoutHome() {
  const hist = S.workouts.filter((w) => w.finishedAt).sort((x, y) => y.finishedAt - x.finishedAt).slice(0, 30);
  return `<h1>Treeni</h1><p class="sub">Kirjaa sarjat ja katso edellisen kerran luvut.</p>
    <button class="full primary" style="margin-bottom:14px" data-a="w-start">Aloita tyhjä treeni</button>
    <div class="card"><h2>Historia</h2>${
      hist.length
        ? `<div class="list">${hist
            .map(
              (w) => `<div><div class="grow"><b>${esc(w.name)}</b><div class="faint">${esc(fmtShort(w.day))} · ${esc(w.exercises.map((e) => e.name).join(', '))}</div>
        <div class="faint">${w.exercises.reduce((n, e) => n + e.sets.length, 0)} sarjaa · ${n0(L.workoutVolume(w))} kg</div></div>
        <button data-a="w-copy" data-id="${w.id}">Pohjaksi</button>
        <button class="icon ghost" data-a="w-del" data-id="${w.id}" aria-label="Poista treeni">✕</button></div>`,
            )
            .join('')}</div>`
        : '<span class="muted">Ei vielä treenejä.</span>'
    }</div>`;
}

function workoutEditor(a) {
  const cards = a.exercises
    .map((e, ei) => {
      const last = L.lastPerformance(S.workouts, e.name, a.id);
      const hint = last ? 'Viimeksi: ' + last.map((s) => `${n1(s.weight)}×${s.reps}`).join(', ') : 'Ei aiempaa kirjausta';
      const rows = e.sets
        .map(
          (s, si) => `<div class="n">${si + 1}</div>
        <input inputmode="decimal" data-w="${ei},${si},weight" value="${s.weight || ''}" placeholder="kg" aria-label="Paino, sarja ${si + 1}">
        <input inputmode="numeric" data-w="${ei},${si},reps" value="${s.reps || ''}" placeholder="toisto" aria-label="Toistot, sarja ${si + 1}">
        <button class="check ${s.done ? 'on' : ''}" data-a="set-done" data-e="${ei}" data-s="${si}" aria-label="Sarja ${si + 1} tehty" aria-pressed="${!!s.done}">✓</button>
        <button class="icon ghost" data-a="set-del" data-e="${ei}" data-s="${si}" aria-label="Poista sarja ${si + 1}">✕</button>`,
        )
        .join('');
      return `<div class="card"><div class="row between"><b>${esc(e.name)}</b><button class="icon ghost" data-a="ex-del" data-e="${ei}" aria-label="Poista liike ${esc(e.name)}">✕</button></div>
      <div class="faint">${esc(hint)}</div>
      <div class="sets"><span></span><span class="head">kg</span><span class="head">toistot</span><span></span><span></span>${rows}</div>
      <button class="full" style="margin-top:10px" data-a="set-add" data-e="${ei}">+ Sarja</button></div>`;
    })
    .join('');
  return `<h1>Treeni</h1>
    <label for="wname" style="margin-top:0">Nimi</label><input id="wname" data-w="name" value="${esc(a.name)}">
    <div style="height:14px"></div>${cards}
    <button class="full" data-a="ex-new">+ Lisää liike</button>
    <div class="row" style="margin-top:14px"><button class="danger" data-a="w-discard">Hylkää</button><button class="primary grow" data-a="w-finish">Lopeta treeni</button></div>`;
}

function viewProgress() {
  const ws = [...S.weights].sort((x, y) => x.day.localeCompare(y.day));
  const recent = ws.slice(-30);
  let chart = '';
  if (recent.length >= 2) {
    const kgs = recent.map((w) => w.kg);
    const lo = Math.min(...kgs);
    const hi = Math.max(...kgs);
    const pts = recent.map((w, i) => `${(i / (recent.length - 1)) * 300},${80 - ((w.kg - lo) / (hi - lo || 1)) * 70 + 5}`).join(' ');
    chart = `<svg class="chart" viewBox="0 0 300 90" preserveAspectRatio="none" role="img" aria-label="Painon kehitys"><polyline points="${pts}" fill="none" stroke="var(--accent)" stroke-width="2" vector-effect="non-scaling-stroke"/></svg>`;
  }
  const lastW = ws.at(-1);
  const weeks = L.weeklySummary(S.workouts, today());
  const pbs = L.personalBests(S.workouts);
  return `<h1>Kehitys</h1><p class="sub">Paino, viikot ja ennätykset.</p>
    <div class="card"><h2>Paino</h2>
      <div class="row"><input id="wt" inputmode="decimal" placeholder="${lastW ? n1(lastW.kg) : '75,0'} kg" aria-label="Paino kiloina"><button class="primary" data-a="wt-add">Tallenna</button></div>
      ${chart}${lastW ? `<p class="faint" style="margin:8px 0 0">Viimeisin ${n1(lastW.kg)} kg, ${esc(fmtShort(lastW.day))}</p>` : ''}</div>
    <div class="card"><h2>Viikot</h2><table><tr><th>Viikko alkaen</th><th class="r">Treenit</th><th class="r">Volyymi</th></tr>${weeks
      .map((w) => `<tr><td>${esc(fmtShort(w.start))}</td><td class="r">${w.count}</td><td class="r">${n0(w.volume)} kg</td></tr>`)
      .join('')}</table></div>
    <div class="card"><h2>Ennätykset</h2>${
      pbs.length
        ? `<table><tr><th>Liike</th><th class="r">Paino</th><th class="r">1RM-arvio</th></tr>${pbs
            .map((p) => `<tr><td>${esc(p.name)}</td><td class="r">${n1(p.weight)} kg</td><td class="r">${n0(p.oneRM)} kg</td></tr>`)
            .join('')}</table>`
        : '<span class="muted">Ennätykset ilmestyvät, kun olet kirjannut treenejä.</span>'
    }</div>
    <div class="card"><h2>Tiedot</h2>
      <p class="faint" style="margin-top:0">Tiedot ovat vain tässä selaimessa. Vie varmuuskopio silloin tällöin, ja käytä samaa tiedostoa siirtoon toiselle laitteelle.</p>
      <div class="row"><button class="grow" data-a="export">Vie</button><button class="grow" data-a="import">Tuo</button></div>
      <button class="full" style="margin-top:10px" data-a="persist" ${ui.persisted ? 'disabled' : ''}>${ui.persisted ? 'Pysyvä tallennus päällä' : 'Pyydä pysyvää tallennusta'}</button></div>`;
}

const VIEWS = { today: viewToday, workout: viewWorkout, food: viewFood, supps: viewSupps, progress: viewProgress };

function render() {
  const y = window.scrollY;
  $('#view').innerHTML = VIEWS[ui.tab]();
  $('#tabs').innerHTML = TABS.map(
    ([k, label]) => `<button class="${ui.tab === k ? 'on' : ''}" data-a="tab" data-t="${k}" ${ui.tab === k ? 'aria-current="page"' : ''}>${label}</button>`,
  ).join('');
  window.scrollTo(0, y);
}

// ---------- sheets ----------

function openSheet(s) {
  sheet = { vals: {}, ...s };
  drawSheet();
}
function closeSheet() {
  sheet = null;
  $('#sheet-root').innerHTML = '';
}
function drawSheet() {
  if (!sheet) return;
  const root = $('#sheet-root');
  const keep = $('.sheet', root)?.scrollTop || 0;
  root.innerHTML = `<div class="overlay"><div class="sheet" role="dialog" aria-modal="true" aria-label="${esc(sheet.title)}">
    <div class="row between" style="margin-bottom:12px"><h3>${esc(sheet.title)}</h3><button class="icon ghost" data-a="sheet-close" aria-label="Sulje">✕</button></div>${sheet.render()}</div></div>`;
  const el = $('.sheet', root);
  if (el) el.scrollTop = keep;
}
function syncSheet() {
  if (!sheet) return;
  for (const el of $$('[data-f]', $('#sheet-root'))) sheet.vals[el.dataset.f] = el.type === 'checkbox' ? el.checked : el.value;
}
const val = (k, d = '') => esc(sheet.vals[k] ?? d);

const field = (k, label, unit, d = '') =>
  `<div class="field"><span>${label}</span><div class="row"><input inputmode="decimal" data-f="${k}" value="${val(k, d)}" aria-label="${label}"><span class="faint" style="width:34px">${unit}</span></div></div>`;

// -- food sheet

function foodSheet(meal, day) {
  openSheet({
    title: 'Lisää: ' + mealName(meal).toLowerCase(),
    meal,
    day,
    mode: 'saved',
    servings: 1,
    results: null,
    busy: false,
    err: '',
    render: renderFoodSheet,
  });
}

function renderFoodSheet() {
  const s = sheet;
  const seg = `<div class="seg">${[['saved', 'Tallennetut'], ['search', 'Haku'], ['new', 'Uusi']]
    .map(([k, l]) => `<button class="${s.mode === k ? 'on' : ''}" data-a="fs-mode" data-m="${k}">${l}</button>`)
    .join('')}</div>`;
  const stepper = `<div class="stepper"><span class="muted">Annoksia</span><button class="icon" data-a="fs-serv" data-d="-0.25" aria-label="Vähemmän">−</button><b>${n2(s.servings)}</b><button class="icon" data-a="fs-serv" data-d="0.25" aria-label="Enemmän">+</button></div>`;
  const foodBtn = (f, action, key) =>
    `<button class="food" data-a="${action}" data-${key}>
      <span>${esc(f.name)}<small>${esc(f.servingLabel)} · ${n0(f.kcal)} kcal · P ${n0(f.protein)} H ${n0(f.carbs)} R ${n0(f.fat)}</small></span><span aria-hidden="true">+</span></button>`;

  let body = '';
  if (s.mode === 'saved') {
    const q = (s.vals.sq || '').trim().toLowerCase();
    const list = L.foodLibrary(S.foods, S.meals).filter((f) => !q || f.name.toLowerCase().includes(q));
    body = S.foods.length
      ? `<input data-f="sq" value="${val('sq')}" placeholder="Suodata tallennetuista" aria-label="Suodata" style="margin-bottom:10px">` +
        (list.length ? list.map((f) => foodBtn(f, 'fs-pick', `id="${f.id}"`)).join('') : '<p class="muted">Ei osumia.</p>')
      : '<p class="muted">Ei vielä tallennettuja ruokia. Hae ruoka Haku-välilehdeltä tai lisää oma Uusi-välilehdeltä, niin se löytyy tästä jatkossa.</p>';
  } else if (s.mode === 'search') {
    body = `<div class="row"><input data-f="q" value="${val('q')}" placeholder="Hae ruokaa (Open Food Facts)" aria-label="Hakusana"><button class="primary" data-a="fs-search">Hae</button></div>
      <div class="row" style="margin-top:8px"><input data-f="code" inputmode="numeric" value="${val('code')}" placeholder="Viivakoodi" aria-label="Viivakoodi"><button data-a="fs-barcode">Hae</button></div>
      ${s.busy ? '<p class="muted">Haetaan…</p>' : ''}${s.err ? `<p class="err">${esc(s.err)}</p>` : ''}
      <div style="margin-top:12px">${(s.results || []).map((f, i) => foodBtn(f, 'fs-pickoff', `i="${i}"`)).join('')}</div>`;
  } else {
    body = `<label for="fn">Nimi</label><input id="fn" data-f="name" value="${val('name')}">
      <label for="fl">Annos</label><input id="fl" data-f="label" value="${val('label', '1 annos')}" placeholder="esim. 100 g tai 1 kpl">
      <p class="faint" style="margin:12px 0 0">Arvot yhtä annosta kohti</p>
      ${field('kcal', 'Kalorit', 'kcal')}${field('protein', 'Proteiini', 'g')}${field('carbs', 'Hiilihydraatit', 'g')}${field('fat', 'Rasva', 'g')}
      ${s.err ? `<p class="err">${esc(s.err)}</p>` : ''}<button class="full primary" data-a="fs-new">Tallenna ja kirjaa</button>`;
  }
  return seg + stepper + body;
}

async function addMeal(foodId) {
  const s = sheet;
  const isToday = s.day === today();
  const entry = { id: uid(), day: s.day, meal: s.meal, foodId, servings: s.servings, ts: isToday ? Date.now() : dateOf(s.day).getTime() + 12 * 3600e3 };
  closeSheet();
  await save('meals', entry);
}

// -- targets sheet

function targetsSheet() {
  const t = S.settings;
  openSheet({
    title: 'Tavoitteet',
    wd: [...t.trainingWeekdays],
    vals: { trainingKcal: t.trainingKcal, restKcal: t.restKcal, protein: t.protein, carbs: t.carbs, fat: t.fat },
    render: () => `<p class="faint" style="margin-top:0">Kalorit vaihtelevat päivän mukaan, makrot pysyvät samoina.</p>
      ${field('trainingKcal', 'Treenipäivä', 'kcal')}${field('restKcal', 'Lepopäivä', 'kcal')}
      ${field('protein', 'Proteiini', 'g')}${field('carbs', 'Hiilihydraatit', 'g')}${field('fat', 'Rasva', 'g')}
      <label>Treenipäivät viikossa</label><div class="chips">${WD_LABELS.map((l, i) => `<button class="${sheet.wd.includes(i + 1) ? 'on' : ''}" data-a="wd-toggle" data-d="${i + 1}" aria-pressed="${sheet.wd.includes(i + 1)}">${l}</button>`).join('')}</div>
      <button class="full primary" style="margin-top:18px" data-a="targets-save">Tallenna</button>`,
  });
}

// -- supplement sheet

function suppSheet(id) {
  const ex = id ? S.supplements.find((s) => s.id === id) : null;
  openSheet({
    title: ex ? 'Muokkaa lisäravinnetta' : 'Uusi lisäravinne',
    id: ex?.id || null,
    vals: ex
      ? { name: ex.name, dose: ex.dose, timing: ex.timing, container: ex.containerServings || '', left: ex.servingsLeft || '', kcal: ex.kcal || '', protein: ex.protein || '', carbs: ex.carbs || '', fat: ex.fat || '' }
      : { timing: 'morning' },
    err: '',
    render: () => `<label for="sn">Nimi</label><input id="sn" data-f="name" value="${val('name')}">
      <label for="sd">Annos</label><input id="sd" data-f="dose" value="${val('dose')}" placeholder="esim. 5 g tai 2 kapselia">
      <label for="st">Milloin</label><select id="st" data-f="timing">${L.TIMINGS.map(([k, l]) => `<option value="${k}" ${sheet.vals.timing === k ? 'selected' : ''}>${l}</option>`).join('')}</select>
      <p class="faint" style="margin:14px 0 0">Varasto, jätä 0 jos et seuraa</p>
      ${field('container', 'Annoksia purkissa', 'kpl')}${sheet.id ? field('left', 'Annoksia jäljellä', 'kpl') : ''}
      <p class="faint" style="margin:14px 0 0">Lasketaan päivän ravintoon, annosta kohti</p>
      ${field('kcal', 'Kalorit', 'kcal')}${field('protein', 'Proteiini', 'g')}${field('carbs', 'Hiilihydraatit', 'g')}${field('fat', 'Rasva', 'g')}
      ${sheet.err ? `<p class="err">${esc(sheet.err)}</p>` : ''}
      <button class="full primary" style="margin-top:14px" data-a="supp-save">Tallenna</button>
      ${sheet.id ? '<button class="full danger" style="margin-top:8px" data-a="supp-del">Poista</button>' : ''}`,
  });
}

// -- exercise sheet

function exerciseSheet() {
  const names = [...new Set(S.workouts.flatMap((w) => w.exercises.map((e) => e.name)))].sort((a, b) => a.localeCompare(b, 'fi'));
  openSheet({
    title: 'Lisää liike',
    render: () => `<input data-f="exname" list="exlist" value="${val('exname')}" placeholder="esim. Penkkipunnerrus" aria-label="Liikkeen nimi" autocomplete="off">
      <datalist id="exlist">${names.map((n) => `<option value="${esc(n)}">`).join('')}</datalist>
      <button class="full primary" style="margin-top:12px" data-a="ex-add">Lisää</button>`,
  });
  setTimeout(() => $('[data-f=exname]')?.focus(), 50);
}

// ---------- workout input handling ----------

function applyW(el) {
  const a = active();
  if (!a) return;
  const k = el.dataset.w;
  if (k === 'name') a.name = el.value.trim() || 'Treeni';
  else {
    const [ei, si, f] = k.split(',');
    const set = a.exercises[+ei]?.sets[+si];
    if (set) set[f] = f === 'reps' ? Math.round(num(el.value)) : num(el.value);
  }
}
function flushInputs() {
  const a = active();
  if (!a || !$('#view [data-w]')) return;
  $$('#view [data-w]').forEach(applyW);
  DB.put('workouts', a).catch(() => {});
}

// ---------- actions ----------

const ACTIONS = {
  tab(el) {
    ui.tab = el.dataset.t;
    try { localStorage.setItem('tab', ui.tab); } catch {}
    render();
    window.scrollTo(0, 0);
  },

  // supplements
  async 'supp-toggle'(el) {
    const day = today();
    const s = S.supplements.find((x) => x.id === el.dataset.id);
    if (!s) return;
    const log = S.suppLogs.find((l) => l.supplementId === s.id && l.day === day);
    const taken = !log;
    if (log) await remove('suppLogs', log.id, { redraw: false });
    else await save('suppLogs', { id: uid(), supplementId: s.id, day }, { redraw: false });
    await save('supplements', { ...s, servingsLeft: L.nextStock(s, taken) });
  },
  'supp-new': () => suppSheet(null),
  'supp-edit': (el) => suppSheet(el.dataset.id),
  async 'supp-save'() {
    const v = sheet.vals;
    const name = (v.name || '').trim();
    if (!name) {
      sheet.err = 'Anna nimi';
      return drawSheet();
    }
    const existing = sheet.id ? S.supplements.find((s) => s.id === sheet.id) : null;
    const container = Math.round(num(v.container));
    let left = existing ? Math.round(num(v.left)) : 0;
    if (!existing && container > 0) left = container;
    left = Math.min(left, container);
    const s = {
      id: existing?.id || uid(),
      name,
      dose: (v.dose || '').trim(),
      timing: v.timing || 'morning',
      containerServings: container,
      servingsLeft: left,
      kcal: num(v.kcal),
      protein: num(v.protein),
      carbs: num(v.carbs),
      fat: num(v.fat),
    };
    closeSheet();
    await save('supplements', s);
  },
  async 'supp-del'() {
    if (!confirm('Poistetaanko lisäravinne ja sen kuittaukset?')) return;
    const id = sheet.id;
    closeSheet();
    for (const l of S.suppLogs.filter((x) => x.supplementId === id)) await remove('suppLogs', l.id, { redraw: false });
    await remove('supplements', id);
  },

  // food
  'food-add': (el) => foodSheet(el.dataset.meal, el.dataset.day),
  async 'meal-del'(el) {
    await remove('meals', el.dataset.id);
  },
  'nut-day'(el) {
    const next = L.addDays(ui.nutDay, Number(el.dataset.d));
    if (next > today()) return;
    ui.nutDay = next;
    render();
  },
  'fs-mode'(el) {
    sheet.mode = el.dataset.m;
    sheet.err = '';
    drawSheet();
  },
  'fs-serv'(el) {
    sheet.servings = Math.min(20, Math.max(0.25, sheet.servings + Number(el.dataset.d)));
    drawSheet();
  },
  'fs-pick': (el) => addMeal(el.dataset.id),
  async 'fs-pickoff'(el) {
    const f = sheet.results[Number(el.dataset.i)];
    const same = f.code && S.foods.find((x) => x.code === f.code);
    const id = same ? same.id : uid();
    if (!same) await save('foods', { id, ...f }, { redraw: false });
    await addMeal(id);
  },
  async 'fs-new'() {
    const v = sheet.vals;
    const name = (v.name || '').trim();
    if (!name) {
      sheet.err = 'Anna ruoalle nimi';
      return drawSheet();
    }
    const id = uid();
    await save('foods', { id, name, servingLabel: (v.label || '').trim() || '1 annos', kcal: num(v.kcal), protein: num(v.protein), carbs: num(v.carbs), fat: num(v.fat), source: 'own' }, { redraw: false });
    await addMeal(id);
  },
  async 'fs-search'() {
    syncSheet();
    const me = sheet;
    const q = (me.vals.q || '').trim();
    if (!q) return;
    Object.assign(me, { busy: true, err: '', results: null });
    drawSheet();
    try {
      me.results = await searchFoods(q);
      if (!me.results.length) me.err = 'Ei tuloksia. Kokeile toista hakusanaa.';
    } catch (e) {
      me.err = 'Haku epäonnistui. Tarkista verkkoyhteys. ' + errMsg(e);
    }
    me.busy = false;
    if (sheet === me) drawSheet();
  },
  async 'fs-barcode'() {
    syncSheet();
    const me = sheet;
    Object.assign(me, { busy: true, err: '', results: null });
    drawSheet();
    try {
      me.results = [await lookupBarcode(me.vals.code || '')];
    } catch (e) {
      me.err = errMsg(e);
    }
    me.busy = false;
    if (sheet === me) drawSheet();
  },
  targets: targetsSheet,
  'wd-toggle'(el) {
    const d = Number(el.dataset.d);
    sheet.wd = sheet.wd.includes(d) ? sheet.wd.filter((x) => x !== d) : [...sheet.wd, d].sort();
    drawSheet();
  },
  async 'targets-save'() {
    const v = sheet.vals;
    const t = { ...S.settings, trainingKcal: num(v.trainingKcal), restKcal: num(v.restKcal), protein: num(v.protein), carbs: num(v.carbs), fat: num(v.fat), trainingWeekdays: sheet.wd };
    closeSheet();
    await save('settings', t);
  },

  // workouts
  async 'w-start'(el) {
    if (active()) return;
    const day = today();
    const w = { id: uid(), day, name: 'Treeni', startedAt: Date.now(), finishedAt: null, exercises: [] };
    if (el.dataset.go) ui.tab = 'workout';
    await save('workouts', w);
  },
  async 'w-copy'(el) {
    if (active()) return alert('Lopeta ensin käynnissä oleva treeni.');
    const tpl = S.workouts.find((w) => w.id === el.dataset.id);
    if (tpl) await save('workouts', L.workoutFrom(tpl, uid(), today(), Date.now()));
  },
  async 'w-del'(el) {
    if (confirm('Poistetaanko treeni?')) await remove('workouts', el.dataset.id);
  },
  async 'w-discard'() {
    if (confirm('Hylätäänkö käynnissä oleva treeni?')) await remove('workouts', active().id);
  },
  async 'w-finish'() {
    const a = active();
    const fin = L.finishWorkout(a, Date.now());
    if (fin) return save('workouts', fin);
    if (confirm('Yhtään sarjaa ei ole merkitty tehdyksi. Hylätäänkö treeni?')) await remove('workouts', a.id);
  },
  'ex-new': exerciseSheet,
  async 'ex-add'() {
    syncSheet();
    const name = (sheet.vals.exname || '').trim();
    if (!name) return;
    const a = active();
    const last = L.lastPerformance(S.workouts, name, a.id);
    const first = last?.[0];
    a.exercises.push({ name, sets: [{ weight: first?.weight || 0, reps: first?.reps || 0, done: false }] });
    closeSheet();
    await save('workouts', a);
  },
  async 'ex-del'(el) {
    const a = active();
    a.exercises.splice(Number(el.dataset.e), 1);
    await save('workouts', a);
  },
  async 'set-add'(el) {
    const a = active();
    const e = a.exercises[Number(el.dataset.e)];
    const prev = e.sets.at(-1);
    e.sets.push({ weight: prev?.weight || 0, reps: prev?.reps || 0, done: false });
    await save('workouts', a);
  },
  async 'set-del'(el) {
    const a = active();
    a.exercises[Number(el.dataset.e)].sets.splice(Number(el.dataset.s), 1);
    await save('workouts', a);
  },
  async 'set-done'(el) {
    const a = active();
    const set = a.exercises[Number(el.dataset.e)].sets[Number(el.dataset.s)];
    set.done = !set.done;
    await save('workouts', a);
  },

  // progress and data
  async 'wt-add'() {
    const kg = num($('#wt').value);
    if (!kg) return;
    const day = today();
    await save('weights', { id: 'w-' + day, day, kg });
  },
  async export() {
    const data = await DB.exportAll(STORES);
    const a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob([JSON.stringify(data, null, 1)], { type: 'application/json' }));
    a.download = `treeni-${today()}.json`;
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 5000);
  },
  import: () => $('#import-file').click(),
  async persist() {
    ui.persisted = (await navigator.storage?.persist?.()) || false;
    render();
    if (!ui.persisted) alert('Selain ei myöntänyt pysyvää tallennusta. Vie varmuuskopio säännöllisesti.');
  },

  'sheet-close': closeSheet,
};

// ---------- wiring ----------

document.addEventListener('click', async (e) => {
  if (e.target.classList?.contains('overlay')) return closeSheet();
  const el = e.target.closest('[data-a]');
  if (!el) return;
  syncSheet();
  flushInputs();
  const fn = ACTIONS[el.dataset.a];
  if (!fn) return;
  try {
    await fn(el, e);
  } catch (err) {
    console.error(err);
    alert('Virhe: ' + errMsg(err));
  }
});

document.addEventListener('change', (e) => {
  const el = e.target;
  if (el.dataset.w !== undefined) {
    applyW(el);
    flushInputs();
  } else if (el.dataset.f === 'sq') {
    syncSheet();
    drawSheet();
  }
});

document.addEventListener('keydown', (e) => {
  if (e.key !== 'Enter') return;
  const f = e.target.dataset?.f;
  if (f === 'q') ACTIONS['fs-search']();
  else if (f === 'code') ACTIONS['fs-barcode']();
  else if (f === 'exname') ACTIONS['ex-add']();
});

$('#import-file').addEventListener('change', async (e) => {
  const file = e.target.files[0];
  e.target.value = '';
  if (!file) return;
  try {
    const data = JSON.parse(await file.text());
    if (!confirm('Tuonti korvaa kaikki nykyiset tiedot. Jatketaanko?')) return;
    await DB.importAll(data, STORES);
    await loadAll();
    render();
  } catch (err) {
    alert('Tuonti epäonnistui: ' + errMsg(err));
  }
});

async function init() {
  try {
    ui.tab = localStorage.getItem('tab') || 'today';
    if (!VIEWS[ui.tab]) ui.tab = 'today';
  } catch {}
  try {
    await DB.open(STORES);
    await loadAll();
    ui.persisted = (await navigator.storage?.persisted?.()) || false;
  } catch (e) {
    $('#view').innerHTML = `<h1>Treeni</h1><div class="card"><p class="err">Selaimen tallennus ei ole käytettävissä: ${esc(errMsg(e))}</p><p class="muted">Yksityinen selausikkuna tai estetyt sivustotiedot voivat estää tallennuksen.</p></div>`;
    return;
  }
  render();
  if ('serviceWorker' in navigator && location.protocol !== 'file:') navigator.serviceWorker.register('sw.js').catch(() => {});
}
init();
