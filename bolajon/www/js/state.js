// Shared UI state
export const S = {
  store: null,
  tab: localStorage.getItem('bj-tab') || 'child',
  childSub: 'today',     // today | growth | care | photos
  momSub: 'today',       // today | weight | health
  childId: localStorage.getItem('bj-child') || null,
  lang: localStorage.getItem('bj-lang') || 'ru',
  homeDay: 0,            // 0 = today, -1 = yesterday ...
  growthMetric: 'weight',
  useCorrected: true,
  allWeeks: false,
  authMode: 'signin',    // signin | signup
  ob: null,              // onboarding draft
  obMode: 'create',      // create | join
  sheet: null,           // current sheet descriptor
  showPastVisits: false,
};

export function persistUi() {
  localStorage.setItem('bj-tab', S.tab);
  if (S.childId) localStorage.setItem('bj-child', S.childId);
  localStorage.setItem('bj-lang', S.lang);
}
