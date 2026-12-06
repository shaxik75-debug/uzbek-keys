// Growth norms (WHO Child Growth Standards) and age calculations.
import { WHO_LMS } from './norms-data.js';
import { parseDay, daysBetween } from './util.js';

export const TERM_DAYS = 280;       // 40 weeks
export const PRETERM_LIMIT = 37 * 7; // born before 37 weeks = preterm
export const MAX_NORM_WEEK = 104;

// z-scores for the centiles we draw
export const Z = { p3: -1.8808, p15: -1.0364, p50: 0, p85: 1.0364, p97: 1.8808 };

export function gaDays(child) {
  const w = Number(child?.gaWeeks) || 40;
  const d = Number(child?.gaDays) || 0;
  return w * 7 + d;
}

export function isPreterm(child) { return gaDays(child) < PRETERM_LIMIT; }

// Age info on a given date (ms or Date)
export function ageInfo(child, when = Date.now()) {
  const chrono = daysBetween(parseDay(child.birthDate), when);
  const preterm = isPreterm(child);
  const corrected = preterm ? chrono - (TERM_DAYS - gaDays(child)) : chrono;
  const pma = gaDays(child) + chrono; // postmenstrual age, days
  return { chrono, corrected, preterm, pma };
}

// age in days that should be used for the norms
export function normAgeDays(child, when, useCorrected = true) {
  const a = ageInfo(child, when);
  return a.preterm && useCorrected ? a.corrected : a.chrono;
}

export function lmsAt(measure, sex, ageDays) {
  const table = WHO_LMS[measure]?.[sex === 'girl' ? 'girl' : 'boy'];
  if (!table || ageDays < 0) return null;
  const w = ageDays / 7;
  if (w > MAX_NORM_WEEK) return null;
  const i = Math.floor(w);
  const f = w - i;
  const a = table[i];
  const b = table[Math.min(i + 1, table.length - 1)];
  return [a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f];
}

export function valueAtZ(lms, z) {
  const [L, M, S] = lms;
  if (Math.abs(L) < 1e-6) return M * Math.exp(S * z);
  return M * Math.pow(1 + L * S * z, 1 / L);
}

export function zScore(lms, x) {
  const [L, M, S] = lms;
  if (Math.abs(L) < 1e-6) return Math.log(x / M) / S;
  return (Math.pow(x / M, L) - 1) / (L * S);
}

// standard normal CDF (Abramowitz-Stegun 26.2.17)
export function normCdf(z) {
  const t = 1 / (1 + 0.2316419 * Math.abs(z));
  const d = 0.3989423 * Math.exp(-z * z / 2);
  const p = d * t * (0.3193815 + t * (-0.3565638 + t * (1.781478 + t * (-1.821256 + t * 1.330274))));
  return z > 0 ? 1 - p : p;
}

// unit conversion: weight stored in grams, norms in kg
export function toNormUnits(measure, value) { return measure === 'weight' ? value / 1000 : value; }
export function fromNormUnits(measure, value) { return measure === 'weight' ? value * 1000 : value; }

export function centiles(measure, sex, ageDays) {
  const lms = lmsAt(measure, sex, ageDays);
  if (!lms) return null;
  const out = {};
  for (const [k, z] of Object.entries(Z)) out[k] = fromNormUnits(measure, valueAtZ(lms, z));
  return out;
}

// assessment of one measurement
export function assess(measure, sex, ageDays, value) {
  const lms = lmsAt(measure, sex, ageDays);
  if (!lms || value == null) return null;
  const z = zScore(lms, toNormUnits(measure, value));
  const pct = normCdf(z) * 100;
  let status = 'normal';
  if (z < Z.p3) status = 'low';
  else if (z > Z.p97) status = 'high';
  return { z, pct, status };
}

// ---- Mother ----
export function bmi(kg, cm) {
  if (!kg || !cm) return null;
  const m = cm / 100;
  return kg / (m * m);
}

// WHO adult BMI 18.5-24.9 => weight range for this height
export function healthyWeightRange(cm) {
  if (!cm) return null;
  const m2 = (cm / 100) ** 2;
  return [18.5 * m2, 24.9 * m2];
}

// IOM 2009 total gestational weight gain (kg) by pre-pregnancy BMI, term pregnancy
export function pregnancyGainRange(bmiBefore, babies = 1) {
  if (bmiBefore == null) return null;
  const cat = bmiBefore < 18.5 ? 'under' : bmiBefore < 25 ? 'normal' : bmiBefore < 30 ? 'over' : 'obese';
  const single = { under: [12.5, 18], normal: [11.5, 16], over: [7, 11.5], obese: [5, 9] };
  const twins = { under: null, normal: [17, 25], over: [14, 23], obese: [11, 19] };
  if (babies === 1) return { cat, range: single[cat] };
  if (babies === 2) return { cat, range: twins[cat] };
  return { cat, range: null };
}
