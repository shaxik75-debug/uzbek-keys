// Small helpers: dates, formatting, escaping, images, calendar files.

export const DAY = 86400000;

export function esc(s) {
  return String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

export function pad(n) { return String(n).padStart(2, '0'); }

// Local calendar date as YYYY-MM-DD
export function dayKey(d = new Date()) {
  const x = d instanceof Date ? d : new Date(d);
  return `${x.getFullYear()}-${pad(x.getMonth() + 1)}-${pad(x.getDate())}`;
}

export function timeKey(d = new Date()) {
  const x = d instanceof Date ? d : new Date(d);
  return `${pad(x.getHours())}:${pad(x.getMinutes())}`;
}

// Parse YYYY-MM-DD as local midnight
export function parseDay(s) {
  const [y, m, d] = String(s).split('-').map(Number);
  return new Date(y, (m || 1) - 1, d || 1);
}

export function startOfDay(d = new Date()) {
  const x = new Date(d); x.setHours(0, 0, 0, 0); return x.getTime();
}

export function combine(dateStr, timeStr) {
  const d = parseDay(dateStr);
  const [h, m] = String(timeStr || '00:00').split(':').map(Number);
  d.setHours(h || 0, m || 0, 0, 0);
  return d.getTime();
}

export function daysBetween(a, b) {
  // whole calendar days from a to b (local dates)
  return Math.round((startOfDay(b) - startOfDay(a)) / DAY);
}

export function uid() {
  return Date.now().toString(36) + Math.random().toString(36).slice(2, 10);
}

export function randomCode(len = 8) {
  const abc = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const arr = new Uint32Array(len);
  crypto.getRandomValues(arr);
  return Array.from(arr, (n) => abc[n % abc.length]).join('');
}

export function fmtNum(n, digits = 0) {
  if (n == null || isNaN(n)) return '—';
  const s = Number(n).toFixed(digits);
  const [i, f] = s.split('.');
  const grouped = i.replace(/\B(?=(\d{3})+(?!\d))/g, '\u202f');
  return f ? `${grouped},${f}` : grouped;
}

export function num(v) {
  if (v == null || v === '') return null;
  const n = Number(String(v).replace(',', '.').replace(/\s/g, ''));
  return isFinite(n) ? n : null;
}

// Compress an image File into a JPEG data URL (max side `max` px)
export function compressImage(file, max = 1280, quality = 0.72) {
  return new Promise((resolve, reject) => {
    const url = URL.createObjectURL(file);
    const img = new Image();
    img.onload = () => {
      let { width: w, height: h } = img;
      const k = Math.min(1, max / Math.max(w, h));
      w = Math.round(w * k); h = Math.round(h * k);
      const c = document.createElement('canvas');
      c.width = w; c.height = h;
      c.getContext('2d').drawImage(img, 0, 0, w, h);
      URL.revokeObjectURL(url);
      let q = quality;
      let data = c.toDataURL('image/jpeg', q);
      // keep each photo well under the 1 MB Firestore document limit
      while (data.length > 700000 && q > 0.35) { q -= 0.1; data = c.toDataURL('image/jpeg', q); }
      resolve({ data, w, h });
    };
    img.onerror = () => { URL.revokeObjectURL(url); reject(new Error('image')); };
    img.src = url;
  });
}

export function fileToDataUrl(file) {
  return new Promise((resolve, reject) => {
    const r = new FileReader();
    r.onload = () => resolve(r.result);
    r.onerror = reject;
    r.readAsDataURL(file);
  });
}

// ---- Calendar (.ics) so reminders work through the phone's own calendar ----
function icsDate(ms) {
  const d = new Date(ms);
  return `${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}T${pad(d.getHours())}${pad(d.getMinutes())}00`;
}
function icsText(s) {
  return String(s || '').replace(/\\/g, '\\\\').replace(/;/g, '\\;').replace(/,/g, '\\,').replace(/\n/g, '\\n');
}

export function buildIcs(events) {
  const lines = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Bolajon//RU', 'CALSCALE:GREGORIAN'];
  const stamp = icsDate(Date.now());
  for (const ev of events) {
    lines.push('BEGIN:VEVENT');
    lines.push(`UID:${ev.uid}@bolajon`);
    lines.push(`DTSTAMP:${stamp}`);
    lines.push(`DTSTART:${icsDate(ev.start)}`);
    lines.push(`DTEND:${icsDate(ev.start + (ev.minutes || 15) * 60000)}`);
    lines.push(`SUMMARY:${icsText(ev.title)}`);
    if (ev.note) lines.push(`DESCRIPTION:${icsText(ev.note)}`);
    if (ev.rrule) lines.push(`RRULE:${ev.rrule}`);
    for (const before of ev.alarms || [0]) {
      lines.push('BEGIN:VALARM', 'ACTION:DISPLAY', `DESCRIPTION:${icsText(ev.title)}`,
        `TRIGGER:-PT${before}M`, 'END:VALARM');
    }
    lines.push('END:VEVENT');
  }
  lines.push('END:VCALENDAR');
  return lines.join('\r\n');
}

export function untilRule(endDay) {
  if (!endDay) return 'FREQ=DAILY';
  const d = parseDay(endDay);
  return `FREQ=DAILY;UNTIL=${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}T235900`;
}

// ---- Native bridge (iOS app wraps this web app in WKWebView) ----
const NB = window.webkit?.messageHandlers?.bolajon || null;
export const isNative = !!NB;
let callId = 0;
const pending = {};
window.__bjNative = (id, ok, msg) => { pending[id]?.({ ok, msg }); delete pending[id]; };
export function nativeCall(action, payload = {}) {
  return new Promise((resolve) => {
    const id = ++callId;
    pending[id] = resolve;
    NB.postMessage({ ...payload, id, action });
  });
}
async function toBase64(content, type) {
  const blob = content instanceof Blob ? content : new Blob([content], { type });
  const url = await new Promise((res) => { const r = new FileReader(); r.onload = () => res(r.result); r.readAsDataURL(blob); });
  return String(url).split(',')[1];
}
export async function shareFile(name, content, type) {
  if (!isNative) return downloadFile(name, content, type);
  const base64 = typeof content === 'string' && content.startsWith('data:') ? content.split(',')[1] : await toBase64(content, type);
  return nativeCall('share', { name, mime: type, base64 });
}
export async function previewFile(name, dataUrl, type) {
  if (isNative) return nativeCall('preview', { name, mime: type, base64: dataUrl.split(',')[1] });
  const b = await (await fetch(dataUrl)).blob();
  window.open(URL.createObjectURL(b), '_blank');
  return { ok: true };
}

export function downloadFile(name, content, type) {
  const blob = content instanceof Blob ? content : new Blob([content], { type });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = name;
  document.body.appendChild(a);
  a.click();
  setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 1000);
}
