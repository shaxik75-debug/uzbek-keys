// Screens and sheets (HTML strings). Events are wired in app.js via data-act / data-form.
import { S } from './state.js';
import { t, monthShort } from './i18n.js';
import { esc, fmtNum, dayKey, timeKey, parseDay, startOfDay, DAY } from './util.js';
import {
  ageInfo, normAgeDays, centiles, assess, isPreterm, gaDays, MAX_NORM_WEEK, TERM_DAYS,
  bmi, healthyWeightRange, pregnancyGainRange,
} from './norms.js';

// ------------------------------------------------------------ icons
const I = {
  baby: '<circle cx="12" cy="8" r="4"/><path d="M5 21c1-4 4-6 7-6s6 2 7 6"/>',
  chart: '<path d="M3 3v18h18"/><path d="M7 15l4-4 3 3 5-6"/>',
  cal: '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>',
  cam: '<path d="M4 8h3l2-3h6l2 3h3v12H4z"/><circle cx="12" cy="14" r="3.5"/>',
  heart: '<path d="M12 20s-7-4.5-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.5-7 10-7 10z"/>',
  moon: '<path d="M20 14A8 8 0 1 1 10 4a6 6 0 0 0 10 10z"/>',
  bottle: '<path d="M9 3h6M10 3v3l-2 3v11a1 1 0 0 0 1 1h6a1 1 0 0 0 1-1V9l-2-3V3"/><path d="M8 13h8"/>',
  scale: '<rect x="3" y="4" width="18" height="16" rx="3"/><path d="M8 10l4 3 4-3"/>',
  pill: '<path d="M10.5 3.5a5 5 0 0 1 7 7l-7 7a5 5 0 0 1-7-7z"/><path d="M7 7l7 7"/>',
  gear: '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z"/>',
  check: '<path d="M5 12l5 5 9-10"/>',
  x: '<path d="M6 6l12 12M18 6L6 18"/>',
  left: '<path d="M15 6l-6 6 6 6"/>',
  right: '<path d="M9 6l6 6-6 6"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  bell: '<path d="M6 8a6 6 0 1 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10 21a2 2 0 0 0 4 0"/>',
  doc: '<path d="M6 3h8l4 4v14H6z"/><path d="M14 3v4h4"/>',
  ruler: '<path d="M12 3v18M7 7h10M7 12h7M7 17h10"/>',
  drop: '<path d="M12 3s6 6.5 6 11a6 6 0 0 1-12 0c0-4.5 6-11 6-11z"/>',
  user: '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="10" r="3"/><path d="M6.5 18.5c1.5-2 3.3-3 5.5-3s4 1 5.5 3"/>',
};
export function icon(name, size = 22, extra = '') {
  return `<svg aria-hidden="true" width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" ${extra}>${I[name] || ''}</svg>`;
}

// ------------------------------------------------------------ data selectors
const D = () => S.store.data;
export function kids() { return [...D().children].sort((a, b) => (a.order ?? 0) - (b.order ?? 0) || (a.created ?? 0) - (b.created ?? 0)); }
export function curChild() {
  const list = kids();
  return list.find((c) => c.id === S.childId) || list[0] || null;
}
function entries(subject, types) {
  const ts = Array.isArray(types) ? types : types ? [types] : null;
  return D().entries.filter((e) => (subject == null || e.subject === subject) && (!ts || ts.includes(e.type)));
}
function inRange(e, a, b) { return e.ts >= a && e.ts < b; }
function dayBounds(offset = 0) {
  const a = startOfDay(Date.now() + offset * DAY);
  return [a, a + DAY];
}
function sleepTotal(subject, a, b) {
  let sum = 0;
  for (const e of entries(subject, 'sleep')) {
    const s = e.ts; const end = e.end || Date.now();
    const x = Math.max(s, a); const y = Math.min(end, b);
    if (y > x) sum += y - x;
  }
  return sum;
}
function ongoingSleep(subject) { return entries(subject, 'sleep').find((e) => !e.end); }
function growthList(childId) { return entries(childId, 'growth').sort((a, b) => a.ts - b.ts); }
function lastValue(childId, field) {
  const g = growthList(childId).filter((e) => e[field] != null);
  return g[g.length - 1] || null;
}
function memberName(uidv) {
  const n = S.store.family?.memberNames?.[uidv];
  return n || '';
}

// ------------------------------------------------------------ formatting
export function fmtTime(ts) { return timeKey(new Date(ts)); }
export function fmtDate(ts, withYear = false) {
  const d = new Date(ts);
  return `${d.getDate()} ${monthShort(d.getMonth())}${withYear ? ' ' + d.getFullYear() : ''}`;
}
export function fmtDur(ms) {
  const m = Math.round(ms / 60000);
  const h = Math.floor(m / 60);
  return h ? `${h} ${t('u.h')} ${String(m % 60).padStart(2, '0')} ${t('u.min')}` : `${m} ${t('u.min')}`;
}
export function fmtWeight(g) {
  if (g == null) return '—';
  if (g >= 10000) return `${fmtNum(g / 1000, 1)} ${t('u.kg')}`;
  return `${fmtNum(Math.round(g / 10) * 10)} ${t('u.g')}`;
}
function fmtMeasure(metric, v) {
  if (v == null) return '—';
  return metric === 'weight' ? fmtWeight(v) : `${fmtNum(v, 1)} ${t('u.cm')}`;
}
export function fmtAge(days) {
  if (days == null) return '';
  if (days < 0) return '';
  if (days < 14) return `${days} ${t('u.d')}`;
  if (days < 61) return `${Math.floor(days / 7)} ${t('u.wk')} ${days % 7 ? (days % 7) + ' ' + t('u.d') : ''}`.trim();
  const months = Math.floor(days / 30.4375);
  const rest = Math.round(days - months * 30.4375);
  if (months < 24) return `${months} ${t('u.mo')}${rest ? ' ' + rest + ' ' + t('u.d') : ''}`;
  const y = Math.floor(months / 12);
  return `${y} ${t('u.y')} ${months % 12} ${t('u.mo')}`;
}
function childAgeLine(c) {
  const a = ageInfo(c);
  let s = fmtAge(a.chrono);
  if (a.preterm) {
    if (a.corrected >= 0) s += ` · ${t('age.corrected')} ${fmtAge(a.corrected) || '0 ' + t('u.d')}`;
    else s += ` · ${t('age.toTerm', { n: Math.ceil(-a.corrected / 7) })}`;
  }
  return s;
}

// ------------------------------------------------------------ small parts
function seg(items, current, act, extra = '', cls = 'seg') {
  return `<div class="${cls}" role="group">${items.map(([v, label]) =>
    `<button type="button" class="${v === current ? 'on' : ''}" data-act="${act}" data-v="${esc(v)}" ${extra}>${label}</button>`).join('')}</div>`;
}
function childPills() {
  const list = kids();
  if (list.length < 2) return '';
  const c = curChild();
  return `<div class="pills" role="group" aria-label="${t('child.choose')}">${list.map((k) =>
    `<button type="button" class="pill ${k.id === c?.id ? 'on' : ''}" data-act="child" data-v="${k.id}">${esc(k.name || t('child.noname'))}</button>`).join('')}</div>`;
}
function header(title, sub = '') {
  return `<header class="top">
    <div><h1>${title}</h1>${sub ? `<div class="sub">${sub}</div>` : ''}</div>
  </header>`;
}
function empty(text) { return `<div class="empty">${text}</div>`; }
function delBtn(col, id, label = '') {
  return `<button class="icon-btn small" data-act="del" data-col="${col}" data-id="${id}" aria-label="${t('common.delete')} ${esc(label)}">${icon('x', 16)}</button>`;
}

// ------------------------------------------------------------ tab bar
export function tabbar() {
  const tabs = [['child', 'baby', t('tab.child')], ['mom', 'heart', t('tab.mom')], ['account', 'user', t('tab.account')]];
  return `<nav class="tabbar" aria-label="${t('tab.nav')}">${tabs.map(([id, ic, label]) =>
    `<button class="${S.tab === id ? 'on' : ''} ${id === 'mom' ? 'mom' : ''}" data-act="tab" data-v="${id}" ${S.tab === id ? 'aria-current="page"' : ''}>${icon(ic, 22)}<span>${label}</span></button>`).join('')}</nav>`;
}

// ------------------------------------------------------------ CHILD (wrapper with sub-tabs)
export function childView() {
  const c = curChild();
  if (!c) return header(t('tab.child')) + empty(t('child.none'));
  const subs = { today: homeView, growth: growthView, care: careView, photos: photosView };
  const sub = subs[S.childSub] ? S.childSub : 'today';
  return header(esc(c.name || t('child.noname')), esc(childAgeLine(c))) + childPills() +
    seg([['today', t('day.today')], ['growth', t('tab.growth')], ['care', t('tab.care')], ['photos', t('tab.photos')]], sub, 'childsub', '', 'subtabs') +
    subs[sub]();
}

// ------------------------------------------------------------ HOME
export function homeView() {
  const c = curChild();
  if (!c) return header(t('tab.baby')) + empty(t('child.none'));
  const [a, b] = dayBounds(S.homeDay);
  const isToday = S.homeDay === 0;
  const dayEntries = entries(c.id).filter((e) => inRange(e, a, b));
  const feeds = dayEntries.filter((e) => e.type === 'feed');
  const breast = feeds.filter((e) => e.kind === 'breast');
  const expressed = feeds.filter((e) => e.kind === 'expressed').reduce((s, e) => s + (e.ml || 0), 0);
  const formula = feeds.filter((e) => e.kind === 'formula').reduce((s, e) => s + (e.ml || 0), 0);
  const sleepMs = sleepTotal(c.id, a, Math.min(b, Date.now()));
  const sleeps = entries(c.id, 'sleep').filter((e) => e.ts < b && (e.end || Date.now()) > a).length;
  const lw = lastValue(c.id, 'weight');
  const ongoing = ongoingSleep(c.id);
  const ai = ageInfo(c);

  let html = '';
  if (ongoing) {
    html += `<div class="banner sleep">${icon('moon', 22)}<div><b>${t('sleep.now', { time: fmtTime(ongoing.ts) })}</b><div class="muted">${fmtDur(Date.now() - ongoing.ts)}</div></div>
      <button class="btn small" data-act="wake" data-id="${ongoing.id}">${t('sleep.wake')}</button></div>`;
  }
  html += `<div class="quick">
    <button data-act="sheet" data-v="sleep">${icon('moon')}<span>${t('q.sleep')}</span></button>
    <button data-act="sheet" data-v="feed">${icon('bottle')}<span>${t('q.feed')}</span></button>
    <button data-act="sheet" data-v="growth">${icon('scale')}<span>${t('q.measure')}</span></button>
    <button data-act="photo-pick">${icon('cam')}<span>${t('q.photo')}</span></button>
  </div>`;
  html += `<div class="daynav">
    <button class="icon-btn" data-act="day" data-v="-1" aria-label="${t('day.prev')}">${icon('left', 20)}</button>
    <b>${isToday ? t('day.today') : S.homeDay === -1 ? t('day.yesterday') : fmtDate(a)}</b>
    <button class="icon-btn" data-act="day" data-v="1" ${isToday ? 'disabled' : ''} aria-label="${t('day.next')}">${icon('right', 20)}</button>
  </div>`;
  html += `<section class="grid2">
    <div class="stat"><div class="lbl">${t('stat.sleep')}</div><div class="val">${fmtDur(sleepMs)}</div><div class="hint">${t('stat.sleepCount', { n: sleeps })}</div></div>
    <div class="stat"><div class="lbl">${t('stat.weight')}</div><div class="val">${lw ? fmtWeight(lw.weight) : '—'}</div><div class="hint">${lw ? fmtDate(lw.ts) : t('stat.noMeasure')}</div></div>
    <div class="stat"><div class="lbl">${t('feed.breastMilk')}</div><div class="val">${fmtNum(expressed)} ${t('u.ml')}</div><div class="hint">${t('stat.breastCount', { n: breast.length })}</div></div>
    <div class="stat"><div class="lbl">${t('feed.formula')}</div><div class="val">${fmtNum(formula)} ${t('u.ml')}</div><div class="hint">${t('stat.feedCount', { n: feeds.filter((e) => e.kind === 'formula').length })}</div></div>
  </section>`;
  if (isToday) html += upcomingCard(c.id);

  const list = dayEntries.filter((e) => e.type !== 'dose').sort((x, y) => y.ts - x.ts);
  const doses = dayEntries.filter((e) => e.type === 'dose');
  html += `<section class="card"><h2>${t('home.timeline')}</h2>${list.length || doses.length ? [...list, ...doses].sort((x, y) => y.ts - x.ts).map(timelineRow).join('') : empty(t('home.nothing'))}</section>`;
  if (ai.preterm) html += `<p class="note">${t('home.pretermNote', { w: Math.floor(gaDays(c) / 7) })}</p>`;
  return html;
}

function timelineRow(e) {
  let what = '';
  if (e.type === 'sleep') what = e.end ? `${t('tl.sleep')} · ${fmtDur(e.end - e.ts)} (${fmtTime(e.ts)}–${fmtTime(e.end)})` : `${t('tl.sleeping')}`;
  else if (e.type === 'feed') {
    if (e.kind === 'breast') what = `${t('feed.breast')}${e.minutes ? ' · ' + e.minutes + ' ' + t('u.min') : ''}${e.side ? ' · ' + t('feed.side.' + e.side) : ''}`;
    else what = `${e.kind === 'formula' ? t('feed.formula') : t('feed.breastMilk')} · ${fmtNum(e.ml)} ${t('u.ml')}`;
  } else if (e.type === 'growth') {
    what = [e.weight != null && fmtWeight(e.weight), e.length != null && `${t('m.length')} ${fmtNum(e.length, 1)} ${t('u.cm')}`, e.head != null && `${t('m.headShort')} ${fmtNum(e.head, 1)} ${t('u.cm')}`].filter(Boolean).join(' · ');
  } else if (e.type === 'dose') {
    const med = D().meds.find((m) => m.id === e.medId);
    what = `${esc(med?.name || t('med.deleted'))} · ${t('med.given')}`;
  } else if (e.type === 'pump') what = `${t('mom.pumped')} · ${fmtNum(e.ml)} ${t('u.ml')}`;
  else if (e.type === 'mweight') what = `${t('mom.weight')} · ${fmtNum(e.kg, 1)} ${t('u.kg')}`;
  const by = memberName(e.by);
  const note = e.note ? `<div class="muted">${esc(e.note)}</div>` : '';
  return `<div class="row"><div class="time">${fmtTime(e.ts)}</div><div class="grow">${what}${by && S.store.mode === 'cloud' ? ` <span class="muted">· ${esc(by)}</span>` : ''}${note}</div>${delBtn('entries', e.id)}</div>`;
}

function dosesFor(subject, day = dayKey()) {
  const out = [];
  for (const m of D().meds.filter((x) => x.subject === subject && x.active !== false)) {
    if (m.start && m.start > day) continue;
    if (m.end && m.end < day) continue;
    for (const time of m.times || []) {
      const given = D().entries.find((e) => e.type === 'dose' && e.medId === m.id && e.day === day && e.time === time);
      out.push({ med: m, time, given });
    }
  }
  return out.sort((a, b) => a.time.localeCompare(b.time));
}
function upcomingVisits(subject) {
  const now = startOfDay();
  return entries(subject, 'visit').filter((e) => e.ts >= now).sort((a, b) => a.ts - b.ts);
}
function upcomingCard(subject) {
  const doses = dosesFor(subject).filter((d) => !d.given);
  const visit = upcomingVisits(subject)[0];
  if (!doses.length && !visit) return '';
  const nowT = timeKey();
  return `<section class="card"><h2>${t('home.next')}</h2>
    ${doses.slice(0, 3).map((d) => doseRow(d, nowT)).join('')}
    ${visit ? `<div class="row">${icon('cal', 20, 'class="ic blue"')}<div class="grow"><b>${esc(visit.doctor)}</b><div class="muted">${fmtDate(visit.ts)}, ${fmtTime(visit.ts)}${visit.note ? ' · ' + esc(visit.note) : ''}</div></div></div>` : ''}
  </section>`;
}
function doseRow(d, nowT = timeKey()) {
  const late = !d.given && d.time < nowT;
  return `<div class="row ${late ? 'late' : ''}"><div class="time">${d.time}</div>
    <div class="grow"><b>${esc(d.med.name)}</b><div class="muted">${esc(d.med.dose || '')}${late ? ' · ' + t('med.late') : ''}</div></div>
    ${d.given ? `<button class="done" data-act="undose" data-id="${d.given.id}">${icon('check', 18)} ${t('med.given')}</button>`
    : `<button class="btn small outline" data-act="dose" data-med="${d.med.id}" data-time="${d.time}">${t('med.give')}</button>`}
  </div>`;
}

// ------------------------------------------------------------ GROWTH
export function growthView() {
  const c = curChild();
  if (!c) return header(t('tab.growth')) + empty(t('child.none'));
  const metric = S.growthMetric;
  const sex = c.sex === 'girl' ? 'girl' : 'boy';
  const preterm = isPreterm(c);
  const useCorr = preterm && S.useCorrected;
  const ageNow = normAgeDays(c, Date.now(), useCorr);
  const pts = growthList(c.id).filter((e) => e[metric] != null).map((e) => ({ e, age: normAgeDays(c, e.ts, useCorr), v: e[metric] }));
  const last = pts[pts.length - 1];

  let html = '';
  html += seg([['weight', t('m.weight')], ['length', t('m.length')], ['head', t('m.head')]], metric, 'metric');

  if (preterm) {
    html += `<section class="card row-card"><div class="grow"><b>${t('growth.corrected')}</b><div class="muted">${t('growth.correctedHint', { w: Math.floor(gaDays(c) / 7) })}</div></div>
      <button role="switch" aria-checked="${S.useCorrected}" class="switch ${S.useCorrected ? 'on' : ''}" data-act="corr" aria-label="${t('growth.corrected')}"><span></span></button></section>`;
  }

  // current status
  if (last) {
    const a = assess(metric, sex, last.age, last.v);
    const st = a ? `<span class="chip ${a.status}">${t('status.' + a.status)}</span>` : '';
    html += `<section class="card"><div class="row-top"><div><div class="lbl">${t('growth.last')} · ${fmtDate(last.e.ts)}</div><div class="big">${fmtMeasure(metric, last.v)}</div></div>${st}</div>
      ${a ? `<div class="muted">${t('growth.pct', { p: Math.max(1, Math.min(99, Math.round(a.pct))) })}</div>` : last.age < 0 ? `<div class="muted">${t('growth.beforeTerm')}</div>` : ''}
      ${a && a.status !== 'normal' ? `<div class="warn">${t('growth.talkDoctor')}</div>` : ''}</section>`;
  }

  if (ageNow < 0) {
    html += `<section class="card info"><b>${t('growth.preTermTitle')}</b><p>${t('growth.preTermText', { n: Math.ceil(-ageNow / 7) })}</p></section>`;
  } else if (ageNow / 7 > MAX_NORM_WEEK) {
    html += `<section class="card info">${t('growth.over2y')}</section>`;
  } else {
    html += `<section class="card">${chartSvg(metric, sex, pts, ageNow)}
      <div class="legend"><span><i class="sw band"></i>${t('growth.band')}</span><span><i class="sw mid"></i>${t('growth.median')}</span><span><i class="sw dot"></i>${esc(c.name || t('child.noname'))}</span></div>
      <div class="muted small">${useCorr ? t('growth.axisCorr') : t('growth.axis')}</div></section>`;
    const w = Math.floor(ageNow / 7);
    const ce = centiles(metric, sex, w * 7);
    if (ce) {
      html += `<section class="card"><h2>${t('growth.thisWeek', { w })}</h2>
        <div class="range"><div><div class="lbl">${t('growth.min')}</div><b>${fmtMeasure(metric, ce.p3)}</b></div><div><div class="lbl">${t('growth.median')}</div><b>${fmtMeasure(metric, ce.p50)}</b></div><div><div class="lbl">${t('growth.max')}</div><b>${fmtMeasure(metric, ce.p97)}</b></div></div></section>`;
    }
    html += normsTable(metric, sex, w);
  }

  html += `<section class="card"><div class="row-top"><h2>${t('growth.measurements')}</h2><button class="btn small" data-act="sheet" data-v="growth">${icon('plus', 16)} ${t('common.add')}</button></div>
    ${pts.length ? [...pts].reverse().map(({ e, age, v }) => {
      const a = assess(metric, sex, age, v);
      return `<div class="row"><div class="grow"><b>${fmtMeasure(metric, v)}</b><div class="muted">${fmtDate(e.ts, true)} · ${age >= 0 ? (useCorr ? t('age.correctedShort') + ' ' : '') + (fmtAge(age) || '0 ' + t('u.d')) : t('growth.beforeTermShort')}</div></div>
        ${a ? `<span class="chip ${a.status}">${Math.max(1, Math.min(99, Math.round(a.pct)))}%</span>` : ''}${delBtn('entries', e.id)}</div>`;
    }).join('') : empty(t('growth.noData'))}</section>`;
  html += `<p class="note">${t('growth.disclaimer')}</p>`;
  return html;
}

function normsTable(metric, sex, wNow) {
  const from = S.allWeeks ? 0 : Math.max(0, wNow - 2);
  const to = S.allWeeks ? MAX_NORM_WEEK : Math.min(MAX_NORM_WEEK, wNow + 8);
  let rows = '';
  for (let w = from; w <= to; w++) {
    const ce = centiles(metric, sex, w * 7);
    rows += `<tr class="${w === wNow ? 'now' : ''}"><td>${w}</td><td>${fmtMeasure(metric, ce.p3)}</td><td>${fmtMeasure(metric, ce.p50)}</td><td>${fmtMeasure(metric, ce.p97)}</td></tr>`;
  }
  return `<section class="card"><h2>${t('growth.byWeek')}</h2>
    <div class="tablewrap"><table><thead><tr><th>${t('growth.week')}</th><th>${t('growth.min')}</th><th>${t('growth.median')}</th><th>${t('growth.max')}</th></tr></thead><tbody>${rows}</tbody></table></div>
    <button class="link" data-act="allweeks">${S.allWeeks ? t('growth.lessWeeks') : t('growth.allWeeks')}</button>
    <div class="muted small">${t('growth.tableHint')}</div></section>`;
}

function chartSvg(metric, sex, pts, ageNow) {
  const W = 340, H = 220, L = 44, R = 10, T = 10, B = 26;
  const valid = pts.filter((p) => p.age >= 0 && p.age / 7 <= MAX_NORM_WEEK);
  const maxAgeW = Math.max(ageNow / 7, ...valid.map((p) => p.age / 7), 0);
  const xmax = Math.min(MAX_NORM_WEEK, Math.max(13, Math.ceil(maxAgeW + 4)));
  const xmin = Math.max(0, Math.min(...valid.map((p) => p.age / 7), Math.floor(ageNow / 7)) - 2);
  const step = (xmax - xmin) > 52 ? 2 : (xmax - xmin) > 26 ? 1 : 0.5;
  const band = [];
  for (let w = xmin; w <= xmax + 1e-9; w += step) band.push({ w, c: centiles(metric, sex, w * 7) });
  let ymin = Math.min(...band.map((b) => b.c.p3), ...valid.map((p) => p.v));
  let ymax = Math.max(...band.map((b) => b.c.p97), ...valid.map((p) => p.v));
  const pad = (ymax - ymin) * 0.06; ymin -= pad; ymax += pad;
  const X = (w) => L + (w - xmin) / (xmax - xmin) * (W - L - R);
  const Y = (v) => T + (1 - (v - ymin) / (ymax - ymin)) * (H - T - B);
  const path = (k) => band.map((b, i) => `${i ? 'L' : 'M'}${X(b.w).toFixed(1)} ${Y(b.c[k]).toFixed(1)}`).join(' ');
  const area = (lo, hi) => `${path(hi)} ${[...band].reverse().map((b) => `L${X(b.w).toFixed(1)} ${Y(b.c[lo]).toFixed(1)}`).join(' ')} Z`;
  // ticks
  const xt = niceTicks(xmin, xmax, 6, true);
  const yt = niceTicks(ymin, ymax, 5);
  const ylab = (v) => metric === 'weight' ? fmtNum(v / 1000, Number.isInteger(v / 1000) ? 0 : 1) : fmtNum(v, Number.isInteger(v) ? 0 : 1);
  const pl = valid.map((p, i) => `${i ? 'L' : 'M'}${X(p.age / 7).toFixed(1)} ${Y(p.v).toFixed(1)}`).join(' ');
  const desc = t('growth.chartDesc');
  return `<svg class="chart" viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(desc)}">
    ${yt.map((v) => `<line x1="${L}" x2="${W - R}" y1="${Y(v).toFixed(1)}" y2="${Y(v).toFixed(1)}" class="gl"/><text x="${L - 6}" y="${(Y(v) + 4).toFixed(1)}" text-anchor="end" class="tk">${ylab(v)}</text>`).join('')}
    ${xt.map((w) => `<text x="${X(w).toFixed(1)}" y="${H - 8}" text-anchor="middle" class="tk">${w}</text>`).join('')}
    <path d="${area('p3', 'p97')}" class="b1"/><path d="${area('p15', 'p85')}" class="b2"/>
    <path d="${path('p50')}" class="mid"/>
    <line x1="${X(ageNow / 7).toFixed(1)}" x2="${X(ageNow / 7).toFixed(1)}" y1="${T}" y2="${H - B}" class="nowl"/>
    ${pl ? `<path d="${pl}" class="pl"/>` : ''}
    ${valid.map((p) => `<circle cx="${X(p.age / 7).toFixed(1)}" cy="${Y(p.v).toFixed(1)}" r="4" class="pt"/>`).join('')}
    <text x="${L}" y="${T + 2}" class="unit">${metric === 'weight' ? t('u.kg') : t('u.cm')}</text>
  </svg>`;
}
function niceTicks(a, b, n, integer = false) {
  const span = b - a; if (span <= 0) return [a];
  const raw = span / n; const mag = Math.pow(10, Math.floor(Math.log10(raw)));
  let st = (integer ? [1, 2, 5, 10] : [1, 2, 2.5, 5, 10]).map((k) => k * mag).find((s) => span / s <= n) || 10 * mag;
  if (integer) st = Math.max(1, Math.round(st));
  const out = []; for (let v = Math.ceil(a / st) * st; v <= b + 1e-9; v += st) out.push(+v.toFixed(6));
  return out;
}

// ------------------------------------------------------------ CARE (meds, visits, labs) — reused for mom
export function careSections(subject) {
  const nowT = timeKey();
  const doses = dosesFor(subject);
  const meds = D().meds.filter((m) => m.subject === subject).sort((a, b) => (a.name || '').localeCompare(b.name || ''));
  const visitsUp = upcomingVisits(subject);
  const visitsPast = entries(subject, 'visit').filter((e) => e.ts < startOfDay()).sort((a, b) => b.ts - a.ts);
  const labs = entries(subject, 'lab').sort((a, b) => b.ts - a.ts);
  const isMom = subject === 'mom';
  let html = `<section class="card"><div class="row-top"><h2>${isMom ? t('mom.vitaminsToday') : t('med.today')}</h2><button class="btn small soft" data-act="sheet" data-v="med" data-subject="${subject}">${icon('plus', 16)} ${t('common.add')}</button></div>
    ${doses.length ? doses.map((d) => doseRow(d, nowT)).join('') : empty(t('med.noneToday'))}</section>`;
  if (meds.length) {
    html += `<section class="card"><h2>${t('med.list')}</h2>${meds.map((m) => `<div class="row"><div class="grow"><b>${esc(m.name)}</b>
      <div class="muted">${esc(m.dose || '')}${m.dose ? ' · ' : ''}${(m.times || []).join(', ')}${m.end ? ' · ' + t('med.until', { d: fmtDate(parseDay(m.end)) }) : ''}</div></div>
      <button class="icon-btn small" data-act="ics-med" data-id="${m.id}" aria-label="${t('ics.add')}">${icon('bell', 18)}</button>
      <button class="icon-btn small" data-act="sheet" data-v="med" data-id="${m.id}" data-subject="${subject}" aria-label="${t('common.edit')}">${icon('doc', 18)}</button>
      ${delBtn('meds', m.id, m.name)}</div>`).join('')}</section>`;
  }
  html += `<section class="card"><div class="row-top"><h2>${t('visit.title')}</h2><button class="btn small soft" data-act="sheet" data-v="visit" data-subject="${subject}">${icon('plus', 16)} ${t('common.add')}</button></div>
    ${visitsUp.length ? visitsUp.map(visitRow).join('') : empty(t('visit.none'))}
    ${visitsPast.length ? `<button class="link" data-act="pastvisits">${S.showPastVisits ? t('visit.hidePast') : t('visit.showPast', { n: visitsPast.length })}</button>${S.showPastVisits ? visitsPast.map(visitRow).join('') : ''}` : ''}
  </section>`;
  html += `<section class="card"><div class="row-top"><h2>${t('lab.title')}</h2><button class="btn small soft" data-act="sheet" data-v="lab" data-subject="${subject}">${icon('plus', 16)} ${t('common.add')}</button></div>
    ${labs.length ? labs.map((l) => {
      const files = D().photos.filter((p) => p.labId === l.id);
      return `<button class="row rowbtn" data-act="sheet" data-v="labview" data-id="${l.id}"><div class="grow"><b>${esc(l.title)}</b><div class="muted">${fmtDate(l.ts, true)}${l.note ? ' · ' + esc(l.note.slice(0, 60)) : ''}</div></div>${files.length ? `<span class="chip">${files.length} ${t('lab.files')}</span>` : ''}</button>`;
    }).join('') : empty(t('lab.none'))}
    <div class="muted small">${t('lab.hint')}</div></section>`;
  return html;
}
function visitRow(v) {
  const d = new Date(v.ts);
  return `<div class="row"><div class="date-box"><b>${d.getDate()}</b><span>${monthShort(d.getMonth())}</span></div>
    <div class="grow"><b>${esc(v.doctor)} · ${fmtTime(v.ts)}</b><div class="muted">${esc(v.note || '')}</div></div>
    <button class="icon-btn small" data-act="ics-visit" data-id="${v.id}" aria-label="${t('ics.add')}">${icon('bell', 18)}</button>
    ${delBtn('entries', v.id, v.doctor)}</div>`;
}

export function careView() {
  const c = curChild();
  if (!c) return header(t('tab.care')) + empty(t('child.none'));
  return careSections(c.id) +
    `<p class="note">${icon('bell', 16)} ${S.store.mode === 'cloud' ? t('care.remindCloud') : t('care.remindLocal')}</p>`;
}

// ------------------------------------------------------------ PHOTOS
export function photosView() {
  const c = curChild();
  if (!c) return header(t('tab.photos')) + empty(t('child.none'));
  const ph = D().photos.filter((p) => p.kind === 'diary' && p.subject === c.id).sort((a, b) => a.ts - b.ts);
  let html = '';
  html += `<button class="btn wide" data-act="photo-pick">${icon('plus', 18)} ${t('photo.add')}</button>`;
  if (ph.length >= 2) {
    const f = ph[0], l = ph[ph.length - 1];
    html += `<section class="card"><h2>${t('photo.compare')}</h2><div class="cmp">
      ${[f, l].map((p) => `<button class="ph" data-act="sheet" data-v="photoview" data-id="${p.id}"><img src="${p.data}" alt="${t('photo.alt', { d: fmtDate(p.ts) })}"><span>${photoCaption(c, p)}</span></button>`).join('')}
    </div></section>`;
  }
  html += ph.length ? `<div class="pgrid">${[...ph].reverse().map((p) => `<button class="ph" data-act="sheet" data-v="photoview" data-id="${p.id}"><img loading="lazy" src="${p.data}" alt="${t('photo.alt', { d: fmtDate(p.ts) })}"><span>${photoCaption(c, p, true)}</span></button>`).join('')}</div>`
    : empty(t('photo.none'));
  return html;
}
export function photoCaption(c, p, short = false) {
  const a = ageInfo(c, p.ts);
  const w = growthList(c.id).filter((e) => e.weight != null && e.ts <= p.ts + DAY).pop();
  const age = a.chrono < 7 ? t('photo.day', { n: a.chrono + 1 }) : t('photo.week', { n: Math.floor(a.chrono / 7) });
  return short ? age : `${age}${w ? ' · ' + fmtWeight(w.weight) : ''}`;
}

// ------------------------------------------------------------ MOM
export function momView() {
  const f = S.store.family || {};
  const mom = f.mom || {};
  const [a, b] = dayBounds(0);
  const sleepMs = sleepTotal('mom', a, Math.min(b, Date.now()));
  const ongoing = ongoingSleep('mom');
  const pumped = entries('mom', 'pump').filter((e) => inRange(e, a, b)).reduce((s, e) => s + (e.ml || 0), 0);
  const breastfeeds = D().entries.filter((e) => e.type === 'feed' && e.kind === 'breast' && inRange(e, a, b)).length;
  const weights = entries('mom', 'mweight').sort((x, y) => x.ts - y.ts);
  const now = weights[weights.length - 1];
  const babies = Math.max(1, kids().length);

  const sub = ['today', 'weight', 'health'].includes(S.momSub) ? S.momSub : 'today';
  let html = `<div class="mom-scope">` + header(t('mom.title'), t('mom.sub')) +
    seg([['today', t('day.today')], ['weight', t('mom.tabWeight')], ['health', t('mom.tabHealth')]], sub, 'momsub', '', 'subtabs');
  if (sub === 'health') return html + careSections('mom') + '</div>';
  if (sub === 'today') {
  if (ongoing) {
    html += `<div class="banner sleep">${icon('moon', 22)}<div><b>${t('sleep.momNow', { time: fmtTime(ongoing.ts) })}</b><div class="muted">${fmtDur(Date.now() - ongoing.ts)}</div></div>
      <button class="btn small" data-act="wake" data-id="${ongoing.id}">${t('sleep.momWake')}</button></div>`;
  }
  html += `<div class="quick mom">
    <button data-act="sheet" data-v="sleep" data-subject="mom">${icon('moon')}<span>${t('q.sleep')}</span></button>
    <button data-act="sheet" data-v="pump">${icon('drop')}<span>${t('q.milk')}</span></button>
    <button data-act="sheet" data-v="med" data-subject="mom" data-kind="vitamin">${icon('pill')}<span>${t('q.vitamin')}</span></button>
    <button data-act="sheet" data-v="mweight">${icon('scale')}<span>${t('q.weight')}</span></button>
  </div>`;
  html += `<section class="grid2">
    <div class="stat"><div class="lbl">${t('mom.sleep')}</div><div class="val">${fmtDur(sleepMs)}</div><div class="hint">${t('day.today')}</div></div>
    <div class="stat"><div class="lbl">${t('mom.milk')}</div><div class="val">${fmtNum(pumped)} ${t('u.ml')}</div><div class="hint">${t('mom.milkHint', { n: breastfeeds })}</div></div>
  </section>`;
  const doses = dosesFor('mom');
  html += `<section class="card"><h2>${t('mom.vitaminsToday')}</h2>${doses.length ? doses.map((d) => doseRow(d)).join('') : empty(t('med.noneToday'))}</section>`;
  const recent = D().entries.filter((e) => e.subject === 'mom' && ['sleep', 'pump', 'mweight'].includes(e.type) && e.ts >= a - 2 * DAY).sort((x, y) => y.ts - x.ts).slice(0, 12);
  html += `<section class="card"><h2>${t('mom.recent')}</h2>${recent.length ? recent.map(timelineRow).join('') : empty(t('home.nothing'))}</section>`;
  return html + '</div>';
  }

  // weight block
  const h = mom.height; const before = mom.weightBefore; const beforeBirth = mom.weightBeforeBirth;
  const range = healthyWeightRange(h);
  const bmiBefore = bmi(before, h);
  const gain = pregnancyGainRange(bmiBefore, babies);
  const cur = now?.kg;
  html += `<section class="card"><div class="row-top"><h2>${t('mom.weightTitle')}</h2><button class="btn small soft" data-act="sheet" data-v="momprofile">${t('common.edit')}</button></div>
    <div class="grid2 inner">
      <div class="mini"><div class="lbl">${t('mom.height')}</div><b>${h ? fmtNum(h) + ' ' + t('u.cm') : '—'}</b></div>
      <div class="mini"><div class="lbl">${t('mom.before')}</div><b>${before ? fmtNum(before, 1) + ' ' + t('u.kg') : '—'}</b></div>
      <div class="mini"><div class="lbl">${t('mom.beforeBirth')}</div><b>${beforeBirth ? fmtNum(beforeBirth, 1) + ' ' + t('u.kg') : '—'}</b></div>
      <div class="mini accent"><div class="lbl">${t('mom.now')}</div><b>${cur ? fmtNum(cur, 1) + ' ' + t('u.kg') : '—'}</b></div>
    </div>`;
  if (range) html += `<p class="small">${t('mom.healthy', { a: fmtNum(range[0], 1), b: fmtNum(range[1], 1) })}${cur ? ' ' + t('mom.bmiNow', { v: fmtNum(bmi(cur, h), 1) }) : ''}</p>`;
  if (gain && before && beforeBirth) {
    const g = beforeBirth - before;
    html += `<p class="small">${t('mom.gained', { v: fmtNum(g, 1) })} ${gain.range ? t('mom.gainRange', { a: fmtNum(gain.range[0], 1), b: fmtNum(gain.range[1], 1) }) : t('mom.gainNoRange')}</p>`;
  }
  if (cur && beforeBirth) html += `<p class="small">${t('mom.afterBirth', { v: fmtNum(beforeBirth - cur, 1) })}${before ? ' ' + t('mom.toBefore', { v: fmtNum(cur - before, 1) }) : ''}</p>`;
  if (!h || !before) html += `<p class="muted small">${t('mom.fillProfile')}</p>`;
  html += `<p class="muted small">${t('mom.weightNote')}</p></section>`;
  html += `<button class="btn wide" data-act="sheet" data-v="mweight">${icon('plus', 18)} ${t('mom.weightAdd')}</button>`;
  const wl = [...weights].reverse().slice(0, 20);
  html += `<section class="card"><h2>${t('mom.weightHistory')}</h2>${wl.length ? wl.map((e) => `<div class="row"><div class="grow"><b>${fmtNum(e.kg, 1)} ${t('u.kg')}</b><div class="muted">${fmtDate(e.ts, true)}</div></div>${delBtn('entries', e.id)}</div>`).join('') : empty(t('home.nothing'))}</section>`;
  return html + '</div>';
}

// ------------------------------------------------------------ SETTINGS
export function settingsView() {
  const st = S.store; const f = st.family || {};
  let html = header(t('tab.account'), st.mode === 'cloud' ? esc(st.user?.email || '') : '');
  if (st.mode === 'local') {
    html += `<section class="card info"><b>${t('local.title')}</b><p>${st.cloudError ? t('local.cloudError') : t('local.text')}</p></section>`;
  } else {
    const members = (f.members || []).map((u) => `<div class="row"><div class="avatar">${esc((f.memberNames?.[u] || '?').slice(0, 1).toUpperCase())}</div><div class="grow"><b>${esc(f.memberNames?.[u] || t('settings.member'))}</b>${u === st.user.uid ? `<div class="muted">${t('settings.you')} · ${esc(st.user.email)}</div>` : ''}</div></div>`).join('');
    html += `<section class="card"><h2>${t('settings.family')}</h2>${members}
      <div class="invite"><div class="lbl">${t('settings.code')}</div><div class="code">${esc(f.inviteCode || '—')}</div>
      <div class="btns"><button class="btn small" data-act="share-code">${t('settings.share')}</button><button class="btn small outline" data-act="new-code">${t('settings.newCode')}</button></div>
      <p class="muted small">${t('settings.codeHint')}</p></div></section>`;
  }
  html += `<section class="card"><div class="row-top"><h2>${t('settings.children')}</h2><button class="btn small soft" data-act="sheet" data-v="child">${icon('plus', 16)} ${t('common.add')}</button></div>
    ${kids().map((c) => `<button class="row rowbtn" data-act="sheet" data-v="child" data-id="${c.id}"><div class="grow"><b>${esc(c.name || t('child.noname'))}</b><div class="muted">${t('sex.' + (c.sex || 'boy'))} · ${fmtDate(parseDay(c.birthDate), true)} · ${t('child.gaShort', { w: c.gaWeeks, d: c.gaDays || 0 })} · ${t('delivery.' + (c.delivery || 'natural'))}</div></div>${icon('right', 18)}</button>`).join('')}
  </section>`;
  html += `<section class="card"><h2>${t('settings.lang')}</h2>${langList()}</section>`;
  html += `<section class="card"><h2>${t('settings.data')}</h2>
    <button class="btn wide outline" data-act="export">${t('settings.export')}</button>
    ${st.mode === 'local' ? `<label class="btn wide outline filebtn">${t('settings.import')}<input type="file" accept="application/json" data-act="import" hidden></label>` : ''}
    <p class="muted small">${t('settings.exportHint')}</p></section>`;
  html += `<section class="card"><h2>${t('settings.about')}</h2><p class="small">${t('settings.aboutText')}</p></section>`;
  if (st.mode === 'cloud') html += `<button class="btn wide danger" data-act="signout">${t('settings.signout')}</button>`;
  return html;
}
export function langList() {
  const langs = [['ru', 'Русский'], ['uz', 'O‘zbekcha (lotin)'], ['uzn', 'Özbekça (yangi alifbo)'], ['en', 'English']];
  return `<div class="langs">${langs.map(([id, label]) => `<button class="lang ${S.lang === id ? 'on' : ''}" data-act="lang" data-v="${id}">${label}${S.lang === id ? icon('check', 18) : ''}</button>`).join('')}</div>`;
}

// ------------------------------------------------------------ AUTH + ONBOARDING
export function authView() {
  const up = S.authMode === 'signup';
  return `<div class="onb">
    <div class="brand">Bolajon</div>
    <div class="langs row4">${[['ru', 'RU'], ['uz', 'O‘z'], ['uzn', 'Öz'], ['en', 'EN']].map(([id, l]) => `<button class="pill ${S.lang === id ? 'on' : ''}" data-act="lang" data-v="${id}">${l}</button>`).join('')}</div>
    <h1>${up ? t('auth.signupTitle') : t('auth.signinTitle')}</h1>
    <p class="muted">${t('auth.why')}</p>
    <form data-form="auth" class="card form">
      ${up ? `<label>${t('auth.name')}<input name="name" autocomplete="name" required></label>` : ''}
      <label>${t('auth.email')}<input name="email" type="email" autocomplete="email" required></label>
      <label>${t('auth.password')}<input name="password" type="password" minlength="6" autocomplete="${up ? 'new-password' : 'current-password'}" required></label>
      <div class="err" id="auth-err" role="alert"></div>
      <button class="btn wide" type="submit">${up ? t('auth.signup') : t('auth.signin')}</button>
    </form>
    <button class="link" data-act="authmode">${up ? t('auth.haveAccount') : t('auth.noAccount')}</button>
    ${up ? '' : `<button class="link" data-act="reset">${t('auth.forgot')}</button>`}
  </div>`;
}

export function onboardingView() {
  const o = S.ob;
  const cloud = S.store.mode === 'cloud';
  let html = `<div class="onb">
    <div class="brand">Bolajon</div>
    <div class="langs row4">${[['ru', 'RU'], ['uz', 'O‘z'], ['uzn', 'Öz'], ['en', 'EN']].map(([id, l]) => `<button class="pill ${S.lang === id ? 'on' : ''}" data-act="lang" data-v="${id}">${l}</button>`).join('')}</div>`;
  if (cloud) html += seg([['create', t('ob.create')], ['join', t('ob.join')]], S.obMode, 'obmode');
  if (cloud && S.obMode === 'join') {
    return html + `<h1>${t('ob.joinTitle')}</h1><p class="muted">${t('ob.joinText')}</p>
      <form data-form="join" class="card form">
        <label>${t('ob.yourName')}<input name="name" required value="${esc(S.store.user?.name || '')}"></label>
        <label>${t('ob.code')}<input name="code" required autocapitalize="characters" autocomplete="off" style="text-transform:uppercase;letter-spacing:2px"></label>
        <div class="err" id="ob-err" role="alert"></div>
        <button class="btn wide" type="submit">${t('ob.joinBtn')}</button></form></div>`;
  }
  const n = o.count;
  html += `<h1>${t('ob.title')}</h1><p class="muted">${t('ob.text')}</p>
  <form data-form="onboard" id="ob-form" class="form">
    <section class="card">
      <label>${t('ob.yourName')}<input name="myName" value="${esc(o.myName)}" placeholder="${t('ob.namePh')}"></label>
      <div class="lbl">${t('ob.role')}</div>
      ${seg([['mom', t('role.mom')], ['dad', t('role.dad')], ['other', t('role.other')]], o.role, 'obset', 'data-k="role"')}
    </section>
    <section class="card"><h2>${t('ob.count')}</h2>${seg([['1', t('ob.one')], ['2', t('ob.twins')], ['3', t('ob.triplets')]], String(n), 'obset', 'data-k="count"')}</section>`;
  for (let i = 0; i < n; i++) {
    const k = o.kids[i];
    html += `<section class="card"><h2>${n === 1 ? t('ob.baby') : t('ob.babyN', { n: i + 1 })}</h2>
      <label>${t('ob.babyName')}<input name="name_${i}" value="${esc(k.name)}" data-ob="kids.${i}.name"></label>
      <div class="lbl">${t('ob.sex')}</div>
      ${seg([['boy', t('sex.boy')], ['girl', t('sex.girl')]], k.sex, 'obset', `data-k="kids.${i}.sex"`)}
      <div class="lbl">${t('ob.birthMeasures')}</div>
      <div class="grid3">
        <label>${t('m.weight')}, ${t('u.g')}<input name="w_${i}" inputmode="numeric" value="${esc(k.weight)}" data-ob="kids.${i}.weight"></label>
        <label>${t('m.length')}, ${t('u.cm')}<input name="l_${i}" inputmode="decimal" value="${esc(k.length)}" data-ob="kids.${i}.length"></label>
        <label>${t('m.headShort')}, ${t('u.cm')}<input name="h_${i}" inputmode="decimal" value="${esc(k.head)}" data-ob="kids.${i}.head"></label>
      </div></section>`;
  }
  const preterm = Number(o.gaWeeks) < 37;
  html += `<section class="card"><h2>${t('ob.birth')}</h2>
      <label>${t('ob.birthDate')}<input type="date" name="birthDate" value="${esc(o.birthDate)}" max="${dayKey()}" data-ob="birthDate" required></label>
      <div class="lbl">${t('ob.ga')}</div>
      <div class="stepper"><button type="button" class="icon-btn" data-act="obweek" data-v="-1" aria-label="−">−</button><b>${o.gaWeeks} ${t('u.wk')}</b><button type="button" class="icon-btn" data-act="obweek" data-v="1" aria-label="+">+</button>
        <label class="inline">${t('ob.plusDays')}<select data-ob="gaDays">${[0, 1, 2, 3, 4, 5, 6].map((d) => `<option ${Number(o.gaDays) === d ? 'selected' : ''}>${d}</option>`).join('')}</select></label></div>
      ${preterm ? `<div class="info-inline">${t('ob.pretermInfo')}</div>` : ''}
      <div class="lbl">${t('ob.delivery')}</div>
      ${seg([['natural', t('delivery.natural')], ['cs', t('delivery.cs')]], o.delivery, 'obset', 'data-k="delivery"')}
      <div class="lbl">${t('ob.complications')}</div>
      ${seg([['no', t('common.no')], ['yes', t('common.yes')]], o.complications ? 'yes' : 'no', 'obset', 'data-k="complications"')}
      ${o.complications ? `<label>${t('ob.complNote')}<textarea rows="3" data-ob="complNote" placeholder="${t('ob.complPh')}">${esc(o.complNote)}</textarea></label>` : ''}
    </section>
    <div class="err" id="ob-err" role="alert"></div>
    <button class="btn wide" type="submit">${t('ob.start')}</button>
  </form></div>`;
  return html;
}

// ------------------------------------------------------------ SHEETS
function field(label, inner) { return `<label>${label}${inner}</label>`; }
function nowDate() { return dayKey(); }
function nowTime() { return timeKey(); }

export function sheetHtml(sh) {
  const subject = sh.subject;
  const c = curChild();
  switch (sh.type) {
    case 'sleep': {
      const who = subject === 'mom' ? t('mom.title') : esc(c?.name || '');
      return `<h2>${t('sleep.title')} · ${who}</h2>
        <button class="btn wide" data-act="sleep-start" data-subject="${subject}">${icon('moon', 18)} ${t('sleep.startNow')}</button>
        <div class="or">${t('sleep.orManual')}</div>
        <form data-form="sleep" data-subject="${subject}" class="form">
          ${field(t('common.date'), `<input type="date" name="date" value="${nowDate()}" max="${nowDate()}" required>`)}
          <div class="grid2">${field(t('sleep.from'), `<input type="time" name="from" required>`)}${field(t('sleep.to'), `<input type="time" name="to" required>`)}</div>
          <p class="muted small">${t('sleep.overnight')}</p>
          <button class="btn wide" type="submit">${t('common.save')}</button></form>`;
    }
    case 'feed': return `<h2>${t('feed.title')} · ${esc(c?.name || '')}</h2>
      <form data-form="feed" class="form">
        <div class="seg" role="radiogroup">${[['breast', t('feed.breast')], ['expressed', t('feed.breastMilk')], ['formula', t('feed.formula')]].map(([v, l], i) =>
          `<label class="segr"><input type="radio" name="kind" value="${v}" ${i === 1 ? 'checked' : ''}><span>${l}</span></label>`).join('')}</div>
        <div class="grid2">${field(t('feed.ml'), `<input name="ml" inputmode="numeric" placeholder="60">`)}${field(t('feed.minutes'), `<input name="minutes" inputmode="numeric" placeholder="15">`)}</div>
        <p class="muted small">${t('feed.hint')}</p>
        <div class="grid2">${field(t('common.date'), `<input type="date" name="date" value="${nowDate()}" max="${nowDate()}">`)}${field(t('common.time'), `<input type="time" name="time" value="${nowTime()}">`)}</div>
        ${field(t('common.note'), `<input name="note">`)}
        <button class="btn wide" type="submit">${t('common.save')}</button></form>`;
    case 'growth': return `<h2>${t('growth.add')} · ${esc(c?.name || '')}</h2>
      <form data-form="growth" class="form">
        ${field(t('common.date'), `<input type="date" name="date" value="${nowDate()}" max="${nowDate()}" required>`)}
        <div class="grid3">${field(`${t('m.weight')}, ${t('u.g')}`, `<input name="weight" inputmode="numeric" placeholder="3240">`)}${field(`${t('m.length')}, ${t('u.cm')}`, `<input name="length" inputmode="decimal" placeholder="50,5">`)}${field(`${t('m.headShort')}, ${t('u.cm')}`, `<input name="head" inputmode="decimal" placeholder="35">`)}</div>
        <p class="muted small">${t('growth.addHint')}</p>
        <button class="btn wide" type="submit">${t('common.save')}</button></form>`;
    case 'pump': return `<h2>${t('mom.pumpTitle')}</h2>
      <form data-form="pump" class="form">
        ${field(t('feed.ml'), `<input name="ml" inputmode="numeric" required placeholder="80">`)}
        <div class="grid2">${field(t('common.date'), `<input type="date" name="date" value="${nowDate()}" max="${nowDate()}">`)}${field(t('common.time'), `<input type="time" name="time" value="${nowTime()}">`)}</div>
        <button class="btn wide mom" type="submit">${t('common.save')}</button></form>`;
    case 'mweight': return `<h2>${t('mom.weightAdd')}</h2>
      <form data-form="mweight" class="form">
        ${field(`${t('mom.weight')}, ${t('u.kg')}`, `<input name="kg" inputmode="decimal" required placeholder="63,5">`)}
        ${field(t('common.date'), `<input type="date" name="date" value="${nowDate()}" max="${nowDate()}">`)}
        <button class="btn wide mom" type="submit">${t('common.save')}</button></form>`;
    case 'momprofile': {
      const m = S.store.family?.mom || {};
      return `<h2>${t('mom.profile')}</h2>
      <form data-form="momprofile" class="form">
        ${field(`${t('mom.height')}, ${t('u.cm')}`, `<input name="height" inputmode="numeric" value="${esc(m.height ?? '')}">`)}
        ${field(`${t('mom.before')}, ${t('u.kg')}`, `<input name="weightBefore" inputmode="decimal" value="${esc(m.weightBefore ?? '')}">`)}
        ${field(`${t('mom.beforeBirth')}, ${t('u.kg')}`, `<input name="weightBeforeBirth" inputmode="decimal" value="${esc(m.weightBeforeBirth ?? '')}">`)}
        <button class="btn wide mom" type="submit">${t('common.save')}</button></form>`;
    }
    case 'med': {
      const m = sh.id ? D().meds.find((x) => x.id === sh.id) : null;
      const times = m?.times?.length ? m.times : ['09:00'];
      const isMom = subject === 'mom';
      return `<h2>${m ? t('med.edit') : isMom ? t('med.addMom') : t('med.add')}</h2>
      <form data-form="med" data-subject="${subject}" ${m ? `data-id="${m.id}"` : ''} class="form">
        ${field(t('med.name'), `<input name="name" required value="${esc(m?.name || '')}" placeholder="${isMom ? t('med.namePhMom') : t('med.namePh')}">`)}
        ${field(t('med.dose'), `<input name="dose" value="${esc(m?.dose || '')}" placeholder="${t('med.dosePh')}">`)}
        <div class="lbl">${t('med.times')}</div>
        <div class="times">${[0, 1, 2, 3].map((i) => `<input type="time" name="t${i}" value="${times[i] || ''}" aria-label="${t('med.timeN', { n: i + 1 })}">`).join('')}</div>
        <div class="grid2">${field(t('med.start'), `<input type="date" name="start" value="${esc(m?.start || nowDate())}">`)}${field(t('med.end'), `<input type="date" name="end" value="${esc(m?.end || '')}">`)}</div>
        <label class="check"><input type="checkbox" name="ics" ${m ? '' : 'checked'}> ${t('med.toCalendar')}</label>
        <button class="btn wide" type="submit">${t('common.save')}</button></form>`;
    }
    case 'visit': return `<h2>${t('visit.add')}</h2>
      <form data-form="visit" data-subject="${subject}" class="form">
        ${field(t('visit.doctor'), `<input name="doctor" required placeholder="${subject === 'mom' ? t('visit.doctorPhMom') : t('visit.doctorPh')}">`)}
        <div class="grid2">${field(t('common.date'), `<input type="date" name="date" required value="${nowDate()}">`)}${field(t('common.time'), `<input type="time" name="time" required value="10:00">`)}</div>
        ${field(t('common.note'), `<input name="note" placeholder="${t('visit.notePh')}">`)}
        <label class="check"><input type="checkbox" name="ics" checked> ${t('visit.toCalendar')}</label>
        <button class="btn wide" type="submit">${t('common.save')}</button></form>`;
    case 'lab': return `<h2>${t('lab.add')}</h2>
      <form data-form="lab" data-subject="${subject}" class="form">
        ${field(t('lab.name'), `<input name="title" required placeholder="${t('lab.namePh')}">`)}
        ${field(t('common.date'), `<input type="date" name="date" required value="${nowDate()}" max="${nowDate()}">`)}
        ${field(t('lab.results'), `<textarea name="note" rows="4" placeholder="${t('lab.resultsPh')}"></textarea>`)}
        ${field(t('lab.attach'), `<input type="file" name="files" accept="image/*,application/pdf" multiple>`)}
        <p class="muted small">${t('lab.attachHint')}</p>
        <button class="btn wide" type="submit">${t('common.save')}</button></form>`;
    case 'labview': {
      const l = D().entries.find((e) => e.id === sh.id);
      if (!l) return empty(t('common.notFound'));
      const files = D().photos.filter((p) => p.labId === l.id);
      return `<h2>${esc(l.title)}</h2><p class="muted">${fmtDate(l.ts, true)}</p>
        ${l.note ? `<p class="pre">${esc(l.note)}</p>` : ''}
        <div class="files">${files.map((f) => f.mime === 'application/pdf'
          ? `<button class="btn outline" data-act="open-file" data-id="${f.id}">${icon('doc', 18)} ${esc(f.name || 'PDF')}</button>`
          : `<button class="ph" data-act="open-file" data-id="${f.id}"><img src="${f.data}" alt="${esc(l.title)}"></button>`).join('')}</div>
        <label class="btn outline wide filebtn">${icon('plus', 16)} ${t('lab.addFile')}<input type="file" accept="image/*,application/pdf" multiple data-act="lab-add-files" data-id="${l.id}" data-subject="${l.subject}" hidden></label>
        <button class="btn wide danger" data-act="del" data-col="entries" data-id="${l.id}" data-close="1">${t('lab.delete')}</button>`;
    }
    case 'photoview': {
      const p = D().photos.find((x) => x.id === sh.id);
      if (!p) return empty(t('common.notFound'));
      const ch = kids().find((k) => k.id === p.subject);
      return `<img class="full" src="${p.data}" alt="${t('photo.alt', { d: fmtDate(p.ts) })}">
        <p><b>${ch ? photoCaption(ch, p) : ''}</b><br><span class="muted">${fmtDate(p.ts, true)}</span></p>
        <button class="btn wide danger" data-act="del" data-col="photos" data-id="${p.id}" data-close="1">${t('photo.delete')}</button>`;
    }
    case 'child': {
      const k = sh.id ? kids().find((x) => x.id === sh.id) : null;
      const ref = k || kids()[0] || {};
      return `<h2>${k ? t('child.edit') : t('child.add')}</h2>
      <form data-form="child" ${k ? `data-id="${k.id}"` : ''} class="form">
        ${field(t('ob.babyName'), `<input name="name" value="${esc(k?.name || '')}" required>`)}
        <div class="seg" role="radiogroup">${[['boy', t('sex.boy')], ['girl', t('sex.girl')]].map(([v, l]) => `<label class="segr"><input type="radio" name="sex" value="${v}" ${(k?.sex || 'boy') === v ? 'checked' : ''}><span>${l}</span></label>`).join('')}</div>
        ${field(t('ob.birthDate'), `<input type="date" name="birthDate" required value="${esc(k?.birthDate || ref.birthDate || '')}" max="${nowDate()}">`)}
        <div class="grid2">${field(t('ob.gaWeeks'), `<input name="gaWeeks" inputmode="numeric" required value="${esc(k?.gaWeeks ?? ref.gaWeeks ?? 40)}">`)}${field(t('ob.plusDays'), `<input name="gaDays" inputmode="numeric" value="${esc(k?.gaDays ?? ref.gaDays ?? 0)}">`)}</div>
        <div class="seg" role="radiogroup">${[['natural', t('delivery.natural')], ['cs', t('delivery.cs')]].map(([v, l]) => `<label class="segr"><input type="radio" name="delivery" value="${v}" ${(k?.delivery || ref.delivery || 'natural') === v ? 'checked' : ''}><span>${l}</span></label>`).join('')}</div>
        ${field(t('ob.complNote'), `<textarea name="complNote" rows="3">${esc(k?.complNote || '')}</textarea>`)}
        <button class="btn wide" type="submit">${t('common.save')}</button>
        ${k ? `<button type="button" class="btn wide danger" data-act="del-child" data-id="${k.id}">${t('child.delete')}</button>` : ''}
      </form>`;
    }
    default: return '';
  }
}
export { TERM_DAYS };
