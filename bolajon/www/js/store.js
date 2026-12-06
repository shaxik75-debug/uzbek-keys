// Data layer. Two backends with the same interface:
//  - cloud: Firebase Auth (email + password) + Cloud Firestore, shared by the family
//  - local: IndexedDB on this phone only (used when firebase-config.js is empty)
import { uid, randomCode, DAY } from './util.js';

const COLLECTIONS = ['children', 'entries', 'meds', 'photos'];
const RECENT_DAYS = 60;                  // daily records loaded for the last N days
const LONG_TYPES = ['growth', 'visit', 'lab', 'mweight']; // always loaded in full
const SDK = 'https://www.gstatic.com/firebasejs/13.2.0';

function emptyData() { return { children: [], entries: [], meds: [], photos: [] }; }

class BaseStore {
  constructor(onChange) {
    this.onChange = onChange;
    this.status = 'loading';   // loading | signedOut | needFamily | ready
    this.user = null;
    this.family = null;
    this.familyId = null;
    this.data = emptyData();
  }
  emit() { this.onChange?.(); }
}

// ------------------------------------------------------------------ local
const IDB_NAME = 'bolajon';
function idb() {
  return new Promise((resolve, reject) => {
    const r = indexedDB.open(IDB_NAME, 1);
    r.onupgradeneeded = () => r.result.createObjectStore('kv');
    r.onsuccess = () => resolve(r.result);
    r.onerror = () => reject(r.error);
  });
}
async function idbGet(key) {
  const db = await idb();
  return new Promise((resolve, reject) => {
    const q = db.transaction('kv').objectStore('kv').get(key);
    q.onsuccess = () => resolve(q.result);
    q.onerror = () => reject(q.error);
  });
}
async function idbSet(key, value) {
  const db = await idb();
  return new Promise((resolve, reject) => {
    const tx = db.transaction('kv', 'readwrite');
    tx.objectStore('kv').put(value, key);
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
  });
}

class LocalStore extends BaseStore {
  constructor(onChange) { super(onChange); this.mode = 'local'; }
  async init() {
    const saved = await idbGet('state');
    this.user = { uid: 'local', name: '', email: '' };
    if (saved?.family) {
      this.family = saved.family;
      this.familyId = 'local';
      this.data = { ...emptyData(), ...saved.data };
      this.status = 'ready';
    } else {
      this.status = 'needFamily';
    }
    this.emit();
  }
  async save() { await idbSet('state', { family: this.family, data: this.data }); }
  async createFamily(family, userName) {
    this.user.name = userName || '';
    this.family = { ...family, members: ['local'], memberNames: { local: userName || '' }, inviteCode: null, createdAt: Date.now() };
    this.familyId = 'local';
    this.status = 'ready';
    await this.save();
    this.emit();
  }
  async joinFamily() { throw new Error('local-mode'); }
  async updateFamily(patch) {
    this.family = { ...this.family, ...patch };
    await this.save(); this.emit();
  }
  async add(col, obj) {
    const id = uid();
    this.data[col].push({ ...obj, id, by: this.user.uid, created: Date.now() });
    await this.save(); this.emit();
    return id;
  }
  async update(col, id, patch) {
    this.data[col] = this.data[col].map((x) => (x.id === id ? { ...x, ...patch } : x));
    await this.save(); this.emit();
  }
  async remove(col, id) {
    this.data[col] = this.data[col].filter((x) => x.id !== id);
    await this.save(); this.emit();
  }
  async exportAll() { return { family: this.family, ...this.data }; }
  async importAll(dump) {
    this.family = dump.family;
    this.familyId = 'local';
    for (const c of COLLECTIONS) this.data[c] = dump[c] || [];
    this.status = 'ready';
    await this.save(); this.emit();
  }
  async resetLocal() {
    this.family = null; this.familyId = null; this.data = emptyData();
    this.status = 'needFamily';
    await this.save(); this.emit();
  }
}

// ------------------------------------------------------------------ cloud
class CloudStore extends BaseStore {
  constructor(onChange, config) { super(onChange); this.mode = 'cloud'; this.config = config; this.unsubs = []; }

  async init() {
    const [{ initializeApp }, A, F] = await Promise.all([
      import(`${SDK}/firebase-app.js`),
      import(`${SDK}/firebase-auth.js`),
      import(`${SDK}/firebase-firestore.js`),
    ]);
    this.A = A; this.F = F;
    const app = initializeApp(this.config);
    this.auth = A.getAuth(app);
    try {
      this.db = F.initializeFirestore(app, { localCache: F.persistentLocalCache({ tabManager: F.persistentMultipleTabManager() }) });
    } catch (e) {
      this.db = F.getFirestore(app);
    }
    A.onAuthStateChanged(this.auth, (u) => this.handleAuth(u));
  }

  async handleAuth(u) {
    this.stopListening();
    this.data = emptyData();
    this.family = null; this.familyId = null;
    if (!u) { this.user = null; this.status = 'signedOut'; this.emit(); return; }
    this.user = { uid: u.uid, name: u.displayName || '', email: u.email || '' };
    this.status = 'loading'; this.emit();
    const { doc, getDoc } = this.F;
    try {
      const snap = await getDoc(doc(this.db, 'users', u.uid));
      const fid = snap.exists() ? snap.data().familyId : null;
      if (fid) this.listen(fid);
      else { this.status = 'needFamily'; this.emit(); }
    } catch (e) {
      console.error(e);
      this.status = 'needFamily'; this.emit();
    }
  }

  listen(fid) {
    const { doc, collection, onSnapshot, query, where } = this.F;
    this.familyId = fid;
    const fref = doc(this.db, 'families', fid);
    this.unsubs.push(onSnapshot(fref, (s) => {
      this.family = s.exists() ? s.data() : null;
      this.status = this.family ? 'ready' : 'needFamily';
      this.emit();
    }, (e) => { console.error(e); this.status = 'needFamily'; this.emit(); }));

    const merge = (col, key) => (snap) => {
      this.parts = this.parts || {};
      this.parts[key] = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      const byId = new Map();
      for (const k of Object.keys(this.parts)) {
        if (!k.startsWith(col + ':')) continue;
        for (const x of this.parts[k]) byId.set(x.id, x);
      }
      this.data[col] = [...byId.values()];
      this.emit();
    };
    const base = (col) => collection(this.db, 'families', fid, col);
    for (const col of ['children', 'meds', 'photos']) {
      this.unsubs.push(onSnapshot(base(col), merge(col, col + ':all'), console.error));
    }
    const since = Date.now() - RECENT_DAYS * DAY;
    this.unsubs.push(onSnapshot(query(base('entries'), where('ts', '>=', since)), merge('entries', 'entries:recent'), console.error));
    this.unsubs.push(onSnapshot(query(base('entries'), where('type', 'in', LONG_TYPES)), merge('entries', 'entries:long'), console.error));
  }

  stopListening() { this.unsubs.forEach((u) => u()); this.unsubs = []; this.parts = {}; }

  // auth
  async signUp(email, password, name) {
    const cred = await this.A.createUserWithEmailAndPassword(this.auth, email, password);
    if (name) await this.A.updateProfile(cred.user, { displayName: name });
    this.user = { ...this.user, name };
  }
  signIn(email, password) { return this.A.signInWithEmailAndPassword(this.auth, email, password); }
  resetPassword(email) { return this.A.sendPasswordResetEmail(this.auth, email); }
  signOut() { return this.A.signOut(this.auth); }

  // family
  async createFamily(family, userName) {
    const { doc, collection, setDoc } = this.F;
    const fref = doc(collection(this.db, 'families'));
    const inviteCode = randomCode(8);
    const me = this.user.uid;
    await setDoc(fref, { ...family, members: [me], memberNames: { [me]: userName || this.user.name || '' }, inviteCode, createdAt: Date.now() });
    await setDoc(doc(this.db, 'invites', inviteCode), { familyId: fref.id });
    await setDoc(doc(this.db, 'users', me), { familyId: fref.id, name: userName || '' });
    this.listen(fref.id);
  }

  async joinFamily(code, userName) {
    const { doc, getDoc, updateDoc, setDoc, arrayUnion } = this.F;
    code = String(code || '').trim().toUpperCase();
    const inv = await getDoc(doc(this.db, 'invites', code));
    if (!inv.exists()) throw new Error('bad-code');
    const fid = inv.data().familyId;
    const me = this.user.uid;
    await updateDoc(doc(this.db, 'families', fid), {
      members: arrayUnion(me), joinCode: code, [`memberNames.${me}`]: userName || this.user.name || '',
    });
    await setDoc(doc(this.db, 'users', me), { familyId: fid, name: userName || '' });
    this.listen(fid);
  }

  async newInviteCode() {
    const { doc, setDoc, deleteDoc, updateDoc } = this.F;
    const old = this.family?.inviteCode;
    const code = randomCode(8);
    await setDoc(doc(this.db, 'invites', code), { familyId: this.familyId });
    await updateDoc(doc(this.db, 'families', this.familyId), { inviteCode: code });
    if (old) await deleteDoc(doc(this.db, 'invites', old)).catch(() => {});
  }

  updateFamily(patch) {
    const { doc, updateDoc } = this.F;
    return updateDoc(doc(this.db, 'families', this.familyId), patch);
  }

  // records
  async add(col, obj) {
    const { collection, addDoc } = this.F;
    const ref = await addDoc(collection(this.db, 'families', this.familyId, col), clean({ ...obj, by: this.user.uid, created: Date.now() }));
    return ref.id;
  }
  update(col, id, patch) {
    const { doc, updateDoc } = this.F;
    return updateDoc(doc(this.db, 'families', this.familyId, col, id), clean(patch));
  }
  remove(col, id) {
    const { doc, deleteDoc } = this.F;
    return deleteDoc(doc(this.db, 'families', this.familyId, col, id));
  }
  async exportAll() {
    const { collection, getDocs } = this.F;
    const out = { family: this.family };
    for (const col of COLLECTIONS) {
      const s = await getDocs(collection(this.db, 'families', this.familyId, col));
      out[col] = s.docs.map((d) => ({ id: d.id, ...d.data() }));
    }
    return out;
  }
}

// Firestore rejects `undefined` values
function clean(o) {
  const out = {};
  for (const [k, v] of Object.entries(o)) if (v !== undefined) out[k] = v;
  return out;
}

export async function createStore(onChange) {
  const cfg = window.BOLAJON_FIREBASE;
  const hasCloud = cfg && cfg.apiKey && cfg.projectId;
  const store = hasCloud ? new CloudStore(onChange, cfg) : new LocalStore(onChange);
  try {
    await store.init();
  } catch (e) {
    console.error('cloud init failed, falling back to local', e);
    const local = new LocalStore(onChange);
    local.cloudError = true;
    await local.init();
    return local;
  }
  return store;
}
