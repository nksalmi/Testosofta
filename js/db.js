// Tiny IndexedDB wrapper. One object store per collection, every record has an `id`.

const NAME = 'treeni';
let db;

export function open(stores) {
  return new Promise((resolve, reject) => {
    const r = indexedDB.open(NAME, 1);
    r.onupgradeneeded = () => {
      for (const s of stores) {
        if (!r.result.objectStoreNames.contains(s)) r.result.createObjectStore(s, { keyPath: 'id' });
      }
    };
    r.onsuccess = () => {
      db = r.result;
      resolve();
    };
    r.onerror = () => reject(r.error);
  });
}

const done = (tx) =>
  new Promise((resolve, reject) => {
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
    tx.onabort = () => reject(tx.error);
  });

const result = (req) =>
  new Promise((resolve, reject) => {
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });

export const all = (store) => result(db.transaction(store).objectStore(store).getAll());

export function put(store, obj) {
  const tx = db.transaction(store, 'readwrite');
  tx.objectStore(store).put(obj);
  return done(tx);
}

export function del(store, id) {
  const tx = db.transaction(store, 'readwrite');
  tx.objectStore(store).delete(id);
  return done(tx);
}

export async function exportAll(stores) {
  const out = { app: 'treeni', version: 1, exportedAt: new Date().toISOString() };
  for (const s of stores) out[s] = await all(s);
  return out;
}

export async function importAll(data, stores) {
  if (!data || data.app !== 'treeni') throw new Error('Tiedosto ei ole Treeni-varmuuskopio');
  const tx = db.transaction(stores, 'readwrite');
  for (const s of stores) {
    const os = tx.objectStore(s);
    os.clear();
    for (const row of data[s] || []) os.put(row);
  }
  return done(tx);
}
