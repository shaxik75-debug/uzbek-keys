// App entry: rendering, events and actions.
import { S, persistUi } from './state.js';
import { t, setLang, htmlLang } from './i18n.js';
import { createStore } from './store.js';
import {
  tabbar, childView, momView, settingsView,
  authView, onboardingView, sheetHtml, curChild, kids,
} from './views.js';
import {
  num, combine, dayKey, compressImage, fileToDataUrl, buildIcs, untilRule, DAY,
  isNative, nativeCall, shareFile, previewFile,
} from './util.js';

const $ = (s) => document.querySelector(s);
const app = $('#app');
const sheetEl = $('#sheet');

// ------------------------------------------------------------ render
let renderQueued = false;
function render() {
  if (renderQueued) return;
  renderQueued = true;
  requestAnimationFrame(() => { renderQueued = false; doRender(); });
}

function doRender() {
  document.documentElement.lang = htmlLang();
  const st = S.store;
  if (!st || st.status === 'loading') { app.innerHTML = `<div class="loading"><div class="brand">Bolajon</div><div class="spinner" aria-label="${t('common.loading')}"></div></div>`; return; }
  if (st.status === 'signedOut') { app.innerHTML = authView(); return; }
  if (st.status === 'needFamily') { if (!S.ob) S.ob = newDraft(); app.innerHTML = onboardingView(); return; }
  if (!['child', 'mom', 'account'].includes(S.tab)) S.tab = 'child';
  const c = curChild(); if (c) S.childId = c.id;
  const views = { child: childView, mom: momView, account: settingsView };
  const scroll = window.scrollY;
  app.innerHTML = `<main class="screen ${S.tab === 'mom' ? 'mom-tab' : ''}">${(views[S.tab] || childView)()}</main>${tabbar()}`;
  window.scrollTo(0, scroll);
  persistUi();
}

function newDraft() {
  const name = S.store?.user?.name || '';
  return { myName: name, role: 'mom', count: 1, kids: [blankKid('boy'), blankKid('girl'), blankKid('boy')], birthDate: '', gaWeeks: 40, gaDays: 0, delivery: 'natural', complications: false, complNote: '' };
}
function blankKid(sex) { return { name: '', sex, weight: '', length: '', head: '' }; }

// ------------------------------------------------------------ sheet
function openSheet(desc) {
  S.sheet = desc;
  sheetEl.querySelector('.sheet-body').innerHTML = sheetHtml(desc);
  sheetEl.hidden = false;
  document.body.classList.add('noscroll');
  requestAnimationFrame(() => sheetEl.classList.add('open'));
  const first = sheetEl.querySelector('input:not([type=hidden]):not([type=date]):not([type=time]):not([type=radio]):not([type=file]), textarea');
  if (first && !('ontouchstart' in window)) first.focus();
}
function closeSheet() {
  S.sheet = null;
  sheetEl.classList.remove('open');
  document.body.classList.remove('noscroll');
  setTimeout(() => { if (!S.sheet) { sheetEl.hidden = true; sheetEl.querySelector('.sheet-body').innerHTML = ''; } }, 200);
}

function toast(msg) {
  const el = $('#toast');
  el.textContent = msg;
  el.classList.add('show');
  clearTimeout(toast.tm);
  toast.tm = setTimeout(() => el.classList.remove('show'), 2600);
}

async function guard(fn) {
  try { await fn(); } catch (e) { console.error(e); toast(t('err.generic') + (e?.code ? ` (${e.code})` : '')); }
}

// ------------------------------------------------------------ clicks
document.addEventListener('click', (ev) => {
  if (ev.target.closest('[data-close-sheet]')) { closeSheet(); return; }
  const el = ev.target.closest('[data-act]');
  if (!el || el.tagName === 'INPUT') return;
  const act = el.dataset.act; const v = el.dataset.v;
  const handler = ACTIONS[act];
  if (handler) { ev.preventDefault(); guard(() => handler(el, v)); }
});

const ACTIONS = {
  tab(el, v) { S.tab = v; S.homeDay = 0; closeSheet(); render(); window.scrollTo(0, 0); },
  childsub(el, v) { S.childSub = v; S.homeDay = 0; render(); window.scrollTo(0, 0); },
  momsub(el, v) { S.momSub = v; render(); window.scrollTo(0, 0); },
  child(el, v) { S.childId = v; render(); },
  day(el, v) { S.homeDay = Math.min(0, S.homeDay + Number(v)); render(); },
  metric(el, v) { S.growthMetric = v; render(); },
  corr() { S.useCorrected = !S.useCorrected; render(); },
  allweeks() { S.allWeeks = !S.allWeeks; render(); },
  pastvisits() { S.showPastVisits = !S.showPastVisits; render(); },
  lang(el, v) { S.lang = v; setLang(v); persistUi(); render(); if (S.sheet) openSheet(S.sheet); },
  authmode() { S.authMode = S.authMode === 'signin' ? 'signup' : 'signin'; render(); },
  async reset() {
    const email = $('input[name=email]')?.value?.trim();
    if (!email) { showErr('auth-err', t('auth.enterEmail')); return; }
    await S.store.resetPassword(email);
    toast(t('auth.resetSent'));
  },
  obmode(el, v) { S.obMode = v; render(); },
  obset(el, v) {
    const k = el.dataset.k;
    if (k === 'count') S.ob.count = Number(v);
    else if (k === 'complications') S.ob.complications = v === 'yes';
    else setPath(S.ob, k, v);
    render();
  },
  obweek(el, v) { S.ob.gaWeeks = Math.max(22, Math.min(42, Number(S.ob.gaWeeks) + Number(v))); render(); },
  sheet(el, v) {
    openSheet({ type: v, id: el.dataset.id, subject: el.dataset.subject || curChild()?.id, kind: el.dataset.kind });
  },
  async 'sleep-start'(el) {
    const subject = el.dataset.subject;
    if (S.store.data.entries.find((e) => e.type === 'sleep' && e.subject === subject && !e.end)) { closeSheet(); return; }
    await S.store.add('entries', { type: 'sleep', subject, ts: Date.now(), end: null });
    closeSheet(); toast(t('sleep.started'));
  },
  async wake(el) { await S.store.update('entries', el.dataset.id, { end: Date.now() }); toast(t('sleep.saved')); },
  async dose(el) {
    const med = S.store.data.meds.find((m) => m.id === el.dataset.med);
    await S.store.add('entries', { type: 'dose', subject: med.subject, medId: med.id, day: dayKey(), time: el.dataset.time, ts: Date.now() });
  },
  async undose(el) { if (confirm(t('med.undoConfirm'))) await S.store.remove('entries', el.dataset.id); },
  async del(el) {
    if (!confirm(t('common.deleteConfirm'))) return;
    const col = el.dataset.col; const id = el.dataset.id;
    await S.store.remove(col, id);
    if (col === 'entries') { // attachments of a lab
      for (const p of S.store.data.photos.filter((x) => x.labId === id)) await S.store.remove('photos', p.id);
    }
    if (col === 'meds') {
      for (const d of S.store.data.entries.filter((x) => x.type === 'dose' && x.medId === id && x.day === dayKey())) await S.store.remove('entries', d.id);
    }
    if (el.dataset.close) closeSheet();
  },
  async 'del-child'(el) {
    if (!confirm(t('child.deleteConfirm'))) return;
    const id = el.dataset.id; const d = S.store.data;
    for (const e of d.entries.filter((x) => x.subject === id)) await S.store.remove('entries', e.id);
    for (const p of d.photos.filter((x) => x.subject === id)) await S.store.remove('photos', p.id);
    for (const m of d.meds.filter((x) => x.subject === id)) await S.store.remove('meds', m.id);
    await S.store.remove('children', id);
    S.childId = null; closeSheet();
  },
  'photo-pick'() { $('#photo-input').click(); },
  'ics-med'(el) { return medToCalendar(S.store.data.meds.find((m) => m.id === el.dataset.id)); },
  'ics-visit'(el) { return visitToCalendar(S.store.data.entries.find((e) => e.id === el.dataset.id)); },
  'open-file'(el) {
    const f = S.store.data.photos.find((p) => p.id === el.dataset.id);
    if (!f) return;
    return previewFile(f.name || 'file', f.data, f.mime || 'image/jpeg');
  },
  async 'share-code'() {
    const code = S.store.family?.inviteCode;
    const text = t('settings.shareText', { code, url: location.origin + location.pathname });
    if (navigator.share) { try { await navigator.share({ text }); } catch (e) { /* cancelled */ } }
    else { await navigator.clipboard?.writeText(text); toast(t('settings.copied')); }
  },
  async 'new-code'() { if (confirm(t('settings.newCodeConfirm'))) { await S.store.newInviteCode(); toast(t('settings.codeUpdated')); } },
  async export() {
    const dump = await S.store.exportAll();
    await shareFile(`bolajon-${dayKey()}.json`, JSON.stringify(dump), 'application/json');
  },
  async signout() { if (confirm(t('settings.signoutConfirm'))) { await S.store.signOut(); S.ob = null; } },
};

function setPath(obj, path, value) {
  const parts = path.split('.');
  let o = obj;
  for (let i = 0; i < parts.length - 1; i++) o = o[parts[i]];
  o[parts[parts.length - 1]] = value;
}
function showErr(id, msg) { const e = document.getElementById(id); if (e) e.textContent = msg; else toast(msg); }

// ------------------------------------------------------------ inputs / files
document.addEventListener('input', (ev) => {
  const el = ev.target;
  if (el.dataset.ob && S.ob) setPath(S.ob, el.dataset.ob, el.value);
  if (el.name === 'myName' && S.ob) S.ob.myName = el.value;
});
document.addEventListener('change', (ev) => {
  const el = ev.target;
  if (el.dataset.ob && S.ob) { setPath(S.ob, el.dataset.ob, el.value); if (el.tagName === 'SELECT') render(); }
  if (el.id === 'photo-input') guard(() => addDiaryPhotos(el));
  if (el.dataset.act === 'import') guard(() => importBackup(el));
  if (el.dataset.act === 'lab-add-files') guard(async () => { await addLabFiles(el.files, el.dataset.id, el.dataset.subject); openSheet(S.sheet); });
});

async function addDiaryPhotos(input) {
  const c = curChild();
  if (!c || !input.files.length) return;
  toast(t('photo.saving'));
  for (const f of input.files) {
    const img = await compressImage(f);
    const ts = f.lastModified && f.lastModified < Date.now() ? f.lastModified : Date.now();
    await S.store.add('photos', { kind: 'diary', subject: c.id, ts, data: img.data, w: img.w, h: img.h });
  }
  input.value = '';
  toast(t('photo.saved'));
}

async function addLabFiles(files, labId, subject) {
  for (const f of files || []) {
    if (f.type === 'application/pdf') {
      if (f.size > 700 * 1024) { toast(t('lab.pdfTooBig')); continue; }
      await S.store.add('photos', { kind: 'lab', labId, subject, ts: Date.now(), data: await fileToDataUrl(f), mime: 'application/pdf', name: f.name });
    } else {
      const img = await compressImage(f, 1600, 0.75);
      await S.store.add('photos', { kind: 'lab', labId, subject, ts: Date.now(), data: img.data, mime: 'image/jpeg', name: f.name });
    }
  }
}

async function importBackup(input) {
  const f = input.files[0]; if (!f) return;
  const dump = JSON.parse(await f.text());
  if (!dump.family || !dump.children) throw new Error('bad backup');
  if (!confirm(t('settings.importConfirm'))) return;
  await S.store.importAll(dump);
  toast(t('settings.imported'));
}

// ------------------------------------------------------------ calendar
async function addToCalendar(fileName, events) {
  if (isNative) {
    const r = await nativeCall('addEvents', { events });
    toast(r.ok ? t('ics.added') : t('ics.denied'));
    return;
  }
  const ics = events.map((e, i) => ({ uid: `${e.uid || fileName}-${i}`, start: e.start, minutes: e.minutes, title: e.title, note: e.note,
    rrule: e.repeatDaily ? untilRule(e.untilDay) : null, alarms: e.alarms }));
  await shareFile(`${slug(fileName)}.ics`, buildIcs(ics), 'text/calendar');
}
function medToCalendar(m) {
  if (!m) return;
  const who = m.subject === 'mom' ? t('mom.title') : (kids().find((k) => k.id === m.subject)?.name || '');
  const events = (m.times || []).map((time) => ({
    uid: m.id, start: combine(m.start || dayKey(), time), minutes: 10, repeatDaily: true,
    untilDay: m.end || null, until: m.end ? combine(m.end, '23:59') : null,
    title: `${m.name}${m.dose ? ' · ' + m.dose : ''} — ${who}`, note: 'Bolajon', alarms: [0],
  }));
  return addToCalendar(m.name, events);
}
function visitToCalendar(v) {
  if (!v) return;
  const who = v.subject === 'mom' ? t('mom.title') : (kids().find((k) => k.id === v.subject)?.name || '');
  return addToCalendar(v.doctor, [{ uid: v.id, start: v.ts, minutes: 60, repeatDaily: false, title: `${v.doctor} — ${who}`, note: v.note || '', alarms: [1440, 120] }]);
}
function slug(s) { return String(s || 'bolajon').replace(/[^\p{L}\p{N}]+/gu, '-').slice(0, 40) || 'bolajon'; }

// ------------------------------------------------------------ forms
document.addEventListener('submit', (ev) => {
  const form = ev.target.closest('form[data-form]');
  if (!form) return;
  ev.preventDefault();
  const fd = Object.fromEntries(new FormData(form).entries());
  const handler = FORMS[form.dataset.form];
  if (!handler) return;
  const btn = form.querySelector('button[type=submit]');
  if (btn) btn.disabled = true;
  guard(async () => { await handler(fd, form); }).finally(() => { if (btn) btn.disabled = false; });
});

const FORMS = {
  async auth(fd) {
    try {
      if (S.authMode === 'signup') await S.store.signUp(fd.email.trim(), fd.password, fd.name.trim());
      else await S.store.signIn(fd.email.trim(), fd.password);
    } catch (e) { showErr('auth-err', authError(e)); }
  },
  async join(fd) {
    try { await S.store.joinFamily(fd.code, fd.name.trim()); }
    catch (e) { showErr('ob-err', e.message === 'bad-code' ? t('ob.badCode') : t('err.generic') + (e.code ? ` (${e.code})` : '')); }
  },
  async onboard() {
    const o = S.ob;
    if (!o.birthDate) { showErr('ob-err', t('ob.needDate')); return; }
    const roleName = { mom: t('role.mom'), dad: t('role.dad'), other: '' }[o.role];
    const myName = (o.myName || '').trim();
    await S.store.createFamily({ mom: {}, babies: o.count, myRole: o.role }, myName ? `${myName}${roleName ? ' (' + roleName + ')' : ''}` : roleName);
    await waitReady();
    for (let i = 0; i < o.count; i++) {
      const k = o.kids[i];
      const id = await S.store.add('children', {
        name: k.name.trim() || (o.count > 1 ? `${t('ob.baby')} ${i + 1}` : t('ob.baby')), sex: k.sex, birthDate: o.birthDate,
        gaWeeks: Number(o.gaWeeks), gaDays: Number(o.gaDays) || 0, delivery: o.delivery,
        complications: !!o.complications, complNote: o.complications ? o.complNote : '', order: i,
      });
      const w = num(k.weight), l = num(k.length), h = num(k.head);
      if (w || l || h) await S.store.add('entries', { type: 'growth', subject: id, ts: combine(o.birthDate, '12:00'), weight: w, length: l, head: h, atBirth: true });
      if (i === 0) S.childId = id;
    }
    S.ob = null; S.tab = 'child'; S.childSub = 'today'; render();
  },
  async sleep(fd, form) {
    const subject = form.dataset.subject;
    let a = combine(fd.date, fd.from); let b = combine(fd.date, fd.to);
    if (b <= a) a -= DAY; // started the evening before
    await S.store.add('entries', { type: 'sleep', subject, ts: a, end: b });
    closeSheet(); toast(t('sleep.saved'));
  },
  async feed(fd) {
    const c = curChild();
    const ml = num(fd.ml); const minutes = num(fd.minutes);
    if (fd.kind !== 'breast' && !ml) { toast(t('feed.needMl')); return; }
    await S.store.add('entries', { type: 'feed', subject: c.id, kind: fd.kind, ml, minutes, ts: combine(fd.date, fd.time), note: fd.note || '' });
    closeSheet(); toast(t('common.saved'));
  },
  async growth(fd) {
    const c = curChild();
    const weight = num(fd.weight), length = num(fd.length), head = num(fd.head);
    if (!weight && !length && !head) { toast(t('growth.needValue')); return; }
    if (weight && (weight < 300 || weight > 30000)) { toast(t('growth.weightGrams')); return; }
    await S.store.add('entries', { type: 'growth', subject: c.id, ts: combine(fd.date, '12:00'), weight, length, head });
    closeSheet(); toast(t('common.saved'));
  },
  async pump(fd) {
    await S.store.add('entries', { type: 'pump', subject: 'mom', ml: num(fd.ml), ts: combine(fd.date, fd.time) });
    closeSheet(); toast(t('common.saved'));
  },
  async mweight(fd) {
    await S.store.add('entries', { type: 'mweight', subject: 'mom', kg: num(fd.kg), ts: combine(fd.date, '08:00') });
    closeSheet(); toast(t('common.saved'));
  },
  async momprofile(fd) {
    await S.store.updateFamily({ mom: { height: num(fd.height), weightBefore: num(fd.weightBefore), weightBeforeBirth: num(fd.weightBeforeBirth) } });
    closeSheet(); toast(t('common.saved'));
  },
  async med(fd, form) {
    const times = [fd.t0, fd.t1, fd.t2, fd.t3].filter(Boolean).sort();
    if (!times.length) { toast(t('med.needTime')); return; }
    const rec = { subject: form.dataset.subject, name: fd.name.trim(), dose: fd.dose.trim(), times, start: fd.start || dayKey(), end: fd.end || null, active: true };
    let id = form.dataset.id;
    if (id) await S.store.update('meds', id, rec); else id = await S.store.add('meds', rec);
    closeSheet(); toast(t('common.saved'));
    if (fd.ics) await medToCalendar({ ...rec, id });
  },
  async visit(fd, form) {
    const rec = { type: 'visit', subject: form.dataset.subject, doctor: fd.doctor.trim(), note: fd.note || '', ts: combine(fd.date, fd.time) };
    const id = await S.store.add('entries', rec);
    closeSheet(); toast(t('common.saved'));
    if (fd.ics) await visitToCalendar({ ...rec, id });
  },
  async lab(fd, form) {
    const subject = form.dataset.subject;
    const id = await S.store.add('entries', { type: 'lab', subject, title: fd.title.trim(), note: fd.note || '', ts: combine(fd.date, '12:00') });
    const files = form.querySelector('input[type=file]')?.files;
    if (files?.length) { toast(t('photo.saving')); await addLabFiles(files, id, subject); }
    closeSheet(); toast(t('common.saved'));
  },
  async child(fd, form) {
    const rec = { name: fd.name.trim(), sex: fd.sex, birthDate: fd.birthDate, gaWeeks: Number(fd.gaWeeks) || 40, gaDays: Number(fd.gaDays) || 0, delivery: fd.delivery, complNote: fd.complNote || '', complications: !!(fd.complNote || '').trim() };
    if (rec.gaWeeks < 22 || rec.gaWeeks > 42) { toast(t('child.gaRange')); return; }
    if (form.dataset.id) await S.store.update('children', form.dataset.id, rec);
    else { rec.order = kids().length; S.childId = await S.store.add('children', rec); }
    closeSheet(); toast(t('common.saved'));
  },
};

function waitReady() {
  return new Promise((resolve) => {
    const check = () => (S.store.status === 'ready' ? resolve() : setTimeout(check, 100));
    check();
  });
}

function authError(e) {
  const code = e?.code || '';
  if (code.includes('invalid-credential') || code.includes('wrong-password') || code.includes('user-not-found')) return t('auth.errCreds');
  if (code.includes('email-already-in-use')) return t('auth.errExists');
  if (code.includes('weak-password')) return t('auth.errWeak');
  if (code.includes('invalid-email')) return t('auth.errEmail');
  if (code.includes('network')) return t('auth.errNetwork');
  return t('err.generic') + (code ? ` (${code})` : '');
}

// keep "sleeping for X" and late doses fresh
setInterval(() => { if (S.store?.status === 'ready' && !S.sheet && ['child', 'mom'].includes(S.tab)) render(); }, 60000);

// ------------------------------------------------------------ start
setLang(S.lang);
render();
createStore(render).then((st) => { S.store = st; render(); });

if ('serviceWorker' in navigator && location.protocol !== 'file:') {
  navigator.serviceWorker.register('./sw.js').catch(() => {});
}
window.__bj = { S, render };
