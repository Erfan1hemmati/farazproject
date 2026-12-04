'use strict';

const API = '/api/v1';
const LS_KEY = 'faraz_municipal_token';

const state = {
  token: localStorage.getItem(LS_KEY),
  user: null,
  page: 'dashboard',
  charts: {},
  map: null,
  markers: [],
  reports: [],
  selectedReport: null,
  fleetTab: 'routes',
  routeEditorMap: null,
  fleetLiveMap: null,
  fleetLiveMarkers: [],
  fleetLivePolylines: [],
  fleetLiveTimer: null,
  fleetLiveData: null,
  poll: null,
};

const $ = (sel, root = document) => root.querySelector(sel);
const $$ = (sel, root = document) => Array.from(root.querySelectorAll(sel));

const PAGE_META = {
  dashboard: ['داشبورد شهرداری', 'نمای کلی گزارش‌ها و ایده‌های شهری'],
  reports: ['گزارش‌های شهری', 'نقشه، پیگیری و تغییر وضعیت گزارش‌ها'],
  ideas: ['ایده‌ها', 'بررسی ایده‌های شهری شهروندان'],
  fleet: ['ناوگان و رانندگان', 'مدیریت خطوط، اتوبوس‌ها و رانندگان'],
};

const STATUS_LABELS = {
  submitted: 'ثبت‌شده',
  under_review: 'در حال بررسی',
  referred: 'ارجاع‌شده',
  in_progress: 'در حال پیگیری',
  resolved: 'حل‌شده',
};
const STATUS_CLASS = { submitted: 'blue', under_review: 'amber', referred: 'violet', in_progress: 'teal', resolved: 'green' };
const STATUS_COLOR = { submitted: '#2f7bff', under_review: '#f5a623', referred: '#7c3aed', in_progress: '#0891b2', resolved: '#16a97a' };

function esc(value) {
  return String(value ?? '').replace(/[&<>"']/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[ch]));
}
function num(value) { return Number(value || 0).toLocaleString('fa-IR'); }
function fmtDate(value) {
  if (!value) return '—';
  try { return new Date(value).toLocaleDateString('fa-IR', { year: 'numeric', month: 'short', day: 'numeric' }); } catch { return '—'; }
}
function shortDate(value) {
  try { return new Date(value).toLocaleDateString('fa-IR', { month: 'short', day: 'numeric' }); } catch { return value; }
}
function daysSince(value) {
  if (!value) return 0;
  const diff = Date.now() - new Date(value).getTime();
  return Number.isFinite(diff) ? Math.max(0, Math.floor(diff / 86400000)) : 0;
}
function isOverdueReport(report) {
  return report && report.status !== 'resolved' && daysSince(report.created_at) >= 7;
}
function csvCell(value) {
  const text = String(value ?? '').replace(/\r?\n/g, ' ');
  return `"${text.replace(/"/g, '""')}"`;
}
function downloadCsv(filename, rows) {
  const content = '\uFEFF' + rows.map((row) => row.map(csvCell).join(',')).join('\n');
  const blob = new Blob([content], { type: 'text/csv;charset=utf-8;' });
  const link = document.createElement('a');
  link.href = URL.createObjectURL(blob);
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(link.href), 1000);
}
function statusBadge(status) {
  return `<span class="badge ${STATUS_CLASS[status] || 'gray'}">${esc(STATUS_LABELS[status] || status)}</span>`;
}
function activeBadge(active) {
  return active ? '<span class="badge green">فعال</span>' : '<span class="badge gray">غیرفعال</span>';
}
function toast(message, type = 'success') {
  const el = document.createElement('div');
  el.className = `toast ${type}`;
  el.textContent = message;
  $('#toast-root').appendChild(el);
  setTimeout(() => el.remove(), 3600);
}

async function api(path, options = {}) {
  const headers = { 'Content-Type': 'application/json', ...(options.headers || {}) };
  if (state.token) headers.Authorization = `Bearer ${state.token}`;
  const res = await fetch(`${API}${path}`, { ...options, headers });
  if (res.status === 401) {
    logout(false);
    throw new Error('نشست شما منقضی شده است.');
  }
  if (!res.ok) {
    let detail = 'خطا در برقراری ارتباط با سرور';
    try { const body = await res.json(); detail = body.detail || detail; } catch { /* ignore */ }
    throw new Error(detail);
  }
  if (res.status === 204) return null;
  return res.json();
}

/* ---------------------------------------------------------------- auth */
function showLogin() {
  $('#login-screen').classList.remove('hidden');
  $('#app').classList.add('hidden');
  $('#login-password').focus();
}
function showApp() {
  $('#login-screen').classList.add('hidden');
  $('#app').classList.remove('hidden');
  const name = state.user?.full_name || 'اپراتور';
  $('#operator-name').textContent = name;
  $('.admin-avatar').textContent = 'ش';
}
function logout(showMessage = true) {
  state.token = null;
  state.user = null;
  localStorage.removeItem(LS_KEY);
  destroyCharts();
  destroyMap();
  stopFleetLive();
  if (state.poll) clearInterval(state.poll);
  showLogin();
  if (showMessage) toast('از پنل خارج شدید.');
}

async function boot() {
  $('#login-form').addEventListener('submit', async (event) => {
    event.preventDefault();
    const button = event.target.querySelector('button[type=submit]');
    const password = $('#login-password').value.trim();
    $('#login-error').textContent = '';
    button.disabled = true;
    button.textContent = 'در حال ورود...';
    try {
      const data = await api('/municipal/login', { method: 'POST', body: JSON.stringify({ password }) });
      state.token = data.access_token;
      state.user = data.user;
      localStorage.setItem(LS_KEY, state.token);
      showApp();
      if (!location.hash) location.hash = '#/dashboard';
      await route();
    } catch (error) {
      $('#login-error').textContent = error.message;
    } finally {
      button.disabled = false;
      button.textContent = 'ورود به پنل';
    }
  });
  $('#logout-btn').addEventListener('click', () => logout());
  $('#menu-toggle').addEventListener('click', () => $('.sidebar').classList.toggle('open'));
  $('#refresh-btn').addEventListener('click', () => route(true));
  $('#modal-close').addEventListener('click', closeModal);
  $('#modal-cancel').addEventListener('click', closeModal);
  $('.modal-backdrop').addEventListener('click', closeModal);
  window.addEventListener('hashchange', () => route());

  if (!state.token) return showLogin();
  try {
    state.user = await api('/municipal/me');
    showApp();
    if (!location.hash) location.hash = '#/dashboard';
    await route();
  } catch { showLogin(); }
  state.poll = setInterval(refreshOpen, 25000);
}

async function refreshOpen() {
  if (!state.token) return;
  try {
    const stats = await api('/municipal/stats');
    applyOpen(stats.totals?.open_reports || 0);
  } catch { /* silent */ }
}
function applyOpen(count) {
  const text = `گزارش‌های باز: ${num(count)}`;
  $('#top-open').textContent = text;
  $('#sidebar-open').textContent = text;
}

/* -------------------------------------------------------------- routing */
async function route(force = false) {
  if (!state.token) return;
  const hash = (location.hash || '#/dashboard').replace(/^#\//, '');
  const page = PAGE_META[hash] ? hash : 'dashboard';
  if (!force && state.page === page && $('#page').dataset.ready === '1') {
    $('.sidebar').classList.remove('open');
    return;
  }
  state.page = page;
  destroyCharts();
  destroyMap();
  stopFleetLive();
  const [title, subtitle] = PAGE_META[page];
  $('#page-title').textContent = title;
  $('#page-subtitle').textContent = subtitle;
  $$('.nav-item').forEach((el) => el.classList.toggle('active', el.dataset.page === page));
  $('.sidebar').classList.remove('open');
  $('#page').dataset.ready = '0';
  try {
    if (page === 'dashboard') await renderDashboard();
    if (page === 'reports') await renderReports();
    if (page === 'ideas') await renderIdeas();
    if (page === 'fleet') await renderFleet();
    $('#page').dataset.ready = '1';
  } catch (error) {
    $('#page').innerHTML = `<div class="panel"><div class="empty">${esc(error.message)}</div></div>`;
  }
}

function loadingPage() {
  $('#page').innerHTML = `<div class="grid stats-grid">${Array.from({ length: 4 }).map(() => '<div class="panel loading-card skeleton"></div>').join('')}</div><div class="panel loading-card skeleton"></div>`;
}
function destroyCharts() {
  Object.values(state.charts).forEach((chart) => { try { chart.destroy(); } catch { /* ignore */ } });
  state.charts = {};
}
function destroyMap() {
  state.markers = [];
  state.reports = [];
  state.selectedReport = null;
  if (state.map) { try { state.map.remove(); } catch { /* ignore */ } state.map = null; }
}
function stopFleetLive() {
  if (state.fleetLiveTimer) { clearInterval(state.fleetLiveTimer); state.fleetLiveTimer = null; }
  state.fleetLiveMarkers.forEach((marker) => { try { marker.remove(); } catch { /* ignore */ } });
  state.fleetLivePolylines.forEach((line) => { try { line.remove(); } catch { /* ignore */ } });
  state.fleetLiveMarkers = [];
  state.fleetLivePolylines = [];
  if (state.fleetLiveMap) { try { state.fleetLiveMap.remove(); } catch { /* ignore */ } state.fleetLiveMap = null; }
  state.fleetLiveData = null;
}

/* ----------------------------------------------------------- dashboard */
function svgIcon(name) {
  const icons = {
    reports: '<path d="M21 10c0 7-9 13-9 13S3 17 3 10a9 9 0 1 1 18 0Z"/><circle cx="12" cy="10" r="3"/>',
    open: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    resolved: '<path d="M20 6 9 17l-5-5"/>',
    today: '<rect x="3" y="4" width="18" height="18" rx="2"/><path d="M16 2v4M8 2v4M3 10h18"/>',
    ideas: '<path d="M9 18h6"/><path d="M10 22h4"/><path d="M12 2a7 7 0 0 0-4 12.7c.6.5 1 1.3 1 2.3h6c0-1 .4-1.8 1-2.3A7 7 0 0 0 12 2Z"/>',
    rate: '<path d="M3 3v18h18"/><path d="m7 14 4-4 3 3 5-6"/>',
    bus: '<rect x="3" y="4" width="18" height="13" rx="2"/><path d="M3 10h18"/><path d="M7 17v3M17 17v3"/><circle cx="7" cy="14" r="1"/><circle cx="17" cy="14" r="1"/>',
    route: '<circle cx="6" cy="19" r="3"/><circle cx="18" cy="5" r="3"/><path d="M9 19h4a4 4 0 0 0 4-4V8"/>',
    tracking: '<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3"/>',
    overdue: '<path d="M12 9v4"/><path d="M12 17h.01"/><path d="M10.3 3.6 2.6 17a2 2 0 0 0 1.7 3h15.4a2 2 0 0 0 1.7-3L13.7 3.6a2 2 0 0 0-3.4 0Z"/>',
    signal: '<path d="M2 20h.01"/><path d="M7 20v-4"/><path d="M12 20v-8"/><path d="M17 20V8"/><path d="M22 4v16"/>',
  };
  return `<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${icons[name] || ''}</svg>`;
}

async function renderDashboard() {
  destroyCharts();
  loadingPage();
  const stats = await api('/municipal/stats');
  const totals = stats.totals || {};
  applyOpen(totals.open_reports || 0);
  const cards = [
    ['reports', 'کل گزارش‌ها', totals.reports, 'reports'],
    ['open', 'گزارش‌های باز', totals.open_reports, 'open'],
    ['resolved', 'گزارش‌های حل‌شده', totals.resolved_reports, 'resolved'],
    ['today', 'ثبت‌شده امروز', totals.reports_today, 'today'],
    ['ideas', 'ایده‌های شهری', totals.ideas, 'ideas'],
    ['rate', 'نرخ حل گزارش‌ها', `${num(stats.resolved_rate || 0)}٪`, 'rate'],
    ['buses', 'اتوبوس‌های فعال', totals.active_buses, 'bus'],
    ['tracking', 'در حال ردیابی', totals.tracking_now, 'tracking'],
    ['overdue', 'گزارش‌های معوق', totals.overdue_reports, 'overdue'],
    ['signal', 'ردیابی قطع/قدیمی', totals.stale_tracking, 'signal'],
  ];
  $('#page').innerHTML = `
    <div class="grid stats-grid">
      ${cards.map(([key, label, value, icon]) => `<div class="stat-card" data-key="${key}"><div class="stat-icon">${svgIcon(icon)}</div><div class="stat-body"><b>${typeof value === 'string' ? value : num(value)}</b><span>${label}</span></div></div>`).join('')}
    </div>
    <div class="grid chart-grid">
      <div class="panel"><div class="panel-head"><div><h3>گزارش‌های هفته</h3><p>۷ روز اخیر</p></div></div><div class="panel-body"><div class="chart-box"><canvas id="reports-chart"></canvas></div></div></div>
      <div class="panel"><div class="panel-head"><div><h3>وضعیت گزارش‌ها</h3><p>نسبت وضعیت‌ها</p></div></div><div class="panel-body"><div class="chart-box"><canvas id="status-chart"></canvas></div></div></div>
    </div>
    <div class="panel">
      <div class="panel-head"><div><h3>گزارش‌ها بر اساس دسته</h3><p>دسته‌هایی که بیشترین گزارش را دارند</p></div><a href="#/reports" class="btn btn-ghost btn-sm">تحلیل گزارش‌ها</a></div>
      <div class="panel-body"><div class="chart-box chart-box-sm"><canvas id="category-chart"></canvas></div></div>
    </div>
    <div class="split-2">
      <div class="panel"><div class="panel-head"><div><h3>گزارش‌های تازه</h3><p>آخرین گزارش‌های شهری</p></div><a href="#/reports" class="btn btn-ghost btn-sm">نقشه گزارش‌ها</a></div><div class="panel-body"><div class="mini-list" id="recent-reports"></div></div></div>
      <div class="panel"><div class="panel-head"><div><h3>ایده‌های تازه</h3><p>آخرین ایده‌های شهروندان</p></div><a href="#/ideas" class="btn btn-ghost btn-sm">همه ایده‌ها</a></div><div class="panel-body"><div class="mini-list" id="recent-ideas"></div></div></div>
    </div>`;

  $('#recent-reports').innerHTML = (stats.recent_reports || []).map((report) => `
    <div class="mini-row"><div><div class="cell-title">${esc(report.title)}</div><div class="cell-sub">${esc(report.category)} · ${esc(report.address || 'بدون آدرس')}</div></div>${statusBadge(report.status)}</div>`).join('') || '<div class="empty">گزارشی یافت نشد.</div>';

  $('#recent-ideas').innerHTML = (stats.recent_ideas || []).map((idea) => `
    <div class="mini-row"><div><div class="cell-title">${esc(idea.title)}</div><div class="cell-sub">${esc(idea.category)} · ${esc(idea.city || 'بدون شهر')}</div></div><span class="badge gray">${num(idea.like_count)} پسند</span></div>`).join('') || '<div class="empty">ایده‌ای یافت نشد.</div>';

  drawReportsChart(stats.reports_series || []);
  drawStatusChart(stats.report_status || {});
  drawCategoryChart(stats.report_categories || {});
}

function drawReportsChart(rows) {
  const ctx = $('#reports-chart');
  if (!ctx || !window.Chart) return;
  state.charts.reports = new Chart(ctx, {
    type: 'line',
    data: {
      labels: rows.map((r) => shortDate(r.date)),
      datasets: [{ label: 'گزارش', data: rows.map((r) => r.count), borderColor: '#246bfe', backgroundColor: 'rgba(36,107,254,.12)', fill: true, tension: 0.42, borderWidth: 2.5, pointRadius: 3, pointBackgroundColor: '#fff', pointBorderColor: '#246bfe', pointBorderWidth: 2 }],
    },
    options: { responsive: true, maintainAspectRatio: false, plugins: { legend: { display: false } }, scales: { x: { grid: { display: false }, ticks: { color: '#7d89a6', font: { family: 'Yekan', size: 10 } } }, y: { beginAtZero: true, grid: { color: '#eef2fa' }, ticks: { color: '#7d89a6', font: { family: 'Yekan', size: 10 }, precision: 0 } } } },
  });
}

function drawCategoryChart(map) {
  const ctx = $('#category-chart');
  if (!ctx || !window.Chart) return;
  const entries = Object.entries(map).sort((a, b) => Number(b[1]) - Number(a[1])).slice(0, 8);
  state.charts.category = new Chart(ctx, {
    type: 'bar',
    data: {
      labels: entries.map(([key]) => key || 'نامشخص'),
      datasets: [{ label: 'تعداد گزارش', data: entries.map(([, value]) => value), backgroundColor: 'rgba(36,107,254,.72)', borderRadius: 8, maxBarThickness: 28 }],
    },
    options: {
      indexAxis: 'y',
      responsive: true,
      maintainAspectRatio: false,
      plugins: { legend: { display: false } },
      scales: {
        x: { beginAtZero: true, grid: { color: '#eef2fa' }, ticks: { color: '#7d89a6', font: { family: 'Yekan', size: 10 }, precision: 0 } },
        y: { grid: { display: false }, ticks: { color: '#46536f', font: { family: 'Yekan', size: 10 } } },
      },
    },
  });
}

function drawStatusChart(map) {
  const ctx = $('#status-chart');
  if (!ctx || !window.Chart) return;
  const entries = Object.entries(map);
  state.charts.status = new Chart(ctx, {
    type: 'doughnut',
    data: { labels: entries.map(([key]) => STATUS_LABELS[key] || key), datasets: [{ data: entries.map(([, value]) => value), backgroundColor: entries.map(([key]) => STATUS_COLOR[key] || '#94a3b8'), borderWidth: 0, hoverOffset: 6 }] },
    options: { responsive: true, maintainAspectRatio: false, cutout: '66%', plugins: { legend: { position: 'bottom', labels: { color: '#7d89a6', font: { family: 'Yekan', size: 10 }, boxWidth: 9, boxHeight: 9, usePointStyle: true, pointStyle: 'circle', padding: 12 } } } },
  });
}

/* -------------------------------------------------------------- reports */
async function renderReports() {
  destroyMap();
  loadingPage();
  const result = await api('/municipal/reports?page_size=300');
  state.reports = result.items || [];
  $('#page').innerHTML = `
    <div class="panel">
      <div class="toolbar">
        <div class="search"><input id="report-search" placeholder="جستجو در عنوان، کد پیگیری یا آدرس..." /></div>
        <select id="report-status"><option value="all">همه وضعیت‌ها</option>${Object.entries(STATUS_LABELS).map(([key, label]) => `<option value="${key}">${label}</option>`).join('')}</select>
        <select id="report-category"><option value="all">همه دسته‌ها</option>${[...new Set(state.reports.map((report) => report.category).filter(Boolean))].sort().map((category) => `<option value="${esc(category)}">${esc(category)}</option>`).join('')}</select>
        <span class="badge gray" id="report-count"></span>
        <button class="btn btn-ghost" id="report-export">خروجی CSV</button>
      </div>
      <div class="panel-body">
        <div class="reports-grid"><div id="report-map"></div><div><div class="report-list" id="report-list"></div></div></div>
      </div>
    </div>
    <div class="panel" id="report-detail-panel" style="display:none"></div>`;
  initMap();
  let visibleReports = [];
  const draw = () => {
    const search = $('#report-search').value.trim().toLowerCase();
    const status = $('#report-status').value;
    const category = $('#report-category').value;
    const filtered = state.reports.filter((report) => {
      const matchSearch = !search || `${report.title} ${report.tracking_code} ${report.address} ${report.description}`.toLowerCase().includes(search);
      const matchStatus = status === 'all' || report.status === status;
      const matchCategory = category === 'all' || report.category === category;
      return matchSearch && matchStatus && matchCategory;
    });
    visibleReports = filtered;
    $('#report-count').textContent = `${num(filtered.length)} گزارش`;
    $('#report-list').innerHTML = filtered.map((report) => {
      const overdue = isOverdueReport(report);
      return `
      <div class="report-item ${state.selectedReport?.id === report.id ? 'active' : ''}" data-report="${report.id}">
        <h4>${esc(report.title)} ${overdue ? `<span class="badge red">${num(daysSince(report.created_at))} روز معوق</span>` : ''}</h4><p>${esc(report.category)} · ${esc(report.address || 'بدون آدرس')}</p>
        <div style="margin-top:5px;display:flex;justify-content:space-between;align-items:center"><span class="cell-sub" dir="ltr">${esc(report.tracking_code)}</span>${statusBadge(report.status)}</div>
      </div>`;
    }).join('') || '<div class="empty">گزارشی پیدا نشد.</div>';
    $$('[data-report]', $('#report-list')).forEach((el) => el.addEventListener('click', () => selectReport(el.dataset.report)));
    drawMarkers(filtered);
  };
  draw();
  $('#report-search').addEventListener('input', draw);
  $('#report-status').addEventListener('change', draw);
  $('#report-category').addEventListener('change', draw);
  $('#report-export').addEventListener('click', () => {
    const rows = [['کد پیگیری', 'عنوان', 'دسته', 'آدرس', 'وضعیت', 'تاریخ ثبت', 'روز باز']];
    visibleReports.forEach((report) => rows.push([
      report.tracking_code, report.title, report.category, report.address || '',
      STATUS_LABELS[report.status] || report.status, fmtDate(report.created_at),
      report.status === 'resolved' ? 0 : daysSince(report.created_at),
    ]));
    downloadCsv(`municipal-reports-${new Date().toISOString().slice(0, 10)}.csv`, rows);
    toast('خروجی گزارش‌ها آماده شد.');
  });
}

function initMap() {
  if (!window.L) return;
  state.map = L.map('report-map').setView([35.84, 50.99], 10);
  L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', { maxZoom: 18, attribution: '© OpenStreetMap' }).addTo(state.map);
}
function drawMarkers(reports) {
  if (!state.map) return;
  state.markers.forEach((marker) => marker.remove());
  state.markers = [];
  reports.forEach((report) => {
    const marker = L.marker([report.latitude, report.longitude], {
      icon: L.divIcon({ className: '', html: `<div class="map-dot" style="background:${STATUS_COLOR[report.status] || '#2f7bff'}"></div>`, iconSize: [16, 16], iconAnchor: [8, 8] }),
    }).addTo(state.map);
    marker.bindPopup(`<b>${esc(report.title)}</b>${esc(STATUS_LABELS[report.status] || report.status)} · ${esc(report.category)}`);
    marker.on('click', () => selectReport(report.id));
    state.markers.push(marker);
  });
}

async function selectReport(id) {
  let report = state.reports.find((item) => item.id === id);
  if (!report) return;
  try { report = await api(`/municipal/reports/${id}`); } catch { /* keep list data */ }
  state.selectedReport = report;
  const panel = $('#report-detail-panel');
  panel.style.display = 'block';
  panel.innerHTML = `<div class="panel-body" style="display:grid;grid-template-columns:1.3fr .9fr;gap:18px">
    <div class="report-detail">
      <div style="display:flex;justify-content:space-between;gap:10px;align-items:start"><div><h3 style="margin:0 0 4px">${esc(report.title)}</h3><div class="muted">${esc(report.category)} · <span dir="ltr">${esc(report.tracking_code)}</span></div></div>${statusBadge(report.status)}</div>
      <div class="detail-row"><span>آدرس</span><span>${esc(report.address || '—')}</span></div>
      <div class="detail-row"><span>مختصات</span><span dir="ltr">${report.latitude.toFixed(5)}, ${report.longitude.toFixed(5)}</span></div>
      <div class="detail-row"><span>تاریخ ثبت</span><span>${fmtDate(report.created_at)}</span></div>
      <p style="margin:0;font-size:12px;line-height:1.9;color:#46536f">${esc(report.description || 'بدون توضیحات')}</p>
      ${(report.image_urls || []).length ? `<div style="display:flex;gap:8px;flex-wrap:wrap">${report.image_urls.map((url) => `<img src="${esc(url)}" alt="" style="width:84px;height:64px;border-radius:10px;object-fit:cover;border:1px solid var(--border)" />`).join('')}</div>` : ''}
      <div><h4 style="margin:6px 0 4px">تاریخچه وضعیت</h4><div class="mini-list">${(report.timeline || []).map((item) => `<div class="mini-row"><span>${esc(STATUS_LABELS[item.status] || item.status)}</span><span class="cell-sub">${fmtDate(item.created_at)} · ${esc(item.note || '')}</span></div>`).join('') || '<div class="muted">تاریخچه‌ای ثبت نشده.</div>'}</div></div>
    </div>
    <div>
      <h4 style="margin:0 0 8px">تغییر وضعیت</h4>
      <div class="form-field"><label>وضعیت جدید</label><select id="detail-status">${Object.entries(STATUS_LABELS).map(([key, label]) => `<option value="${key}" ${key === report.status ? 'selected' : ''}>${label}</option>`).join('')}</select></div>
      <div class="form-field" style="margin-top:8px"><label>یادداشت</label><textarea id="detail-note" placeholder="توضیح برای شهروند..."></textarea></div>
      <button class="btn btn-primary btn-block" id="detail-save" style="margin-top:10px">ثبت تغییر وضعیت</button>
    </div>
  </div>`;
  $('#detail-save').addEventListener('click', async () => {
    const button = $('#detail-save');
    button.disabled = true;
    button.textContent = 'در حال ذخیره...';
    try {
      await api(`/municipal/reports/${report.id}`, { method: 'PATCH', body: JSON.stringify({ status: $('#detail-status').value, note: $('#detail-note').value.trim() }) });
      toast('وضعیت گزارش به‌روزرسانی شد.');
      await renderReports();
    } catch (error) {
      toast(error.message, 'error');
    } finally {
      button.disabled = false;
      button.textContent = 'ثبت تغییر وضعیت';
    }
  });
}

/* ---------------------------------------------------------------- ideas */
async function renderIdeas() {
  loadingPage();
  const result = await api('/municipal/ideas?page_size=100');
  const ideas = result.items || [];
  $('#page').innerHTML = `
    <div class="panel">
      <div class="toolbar"><div class="search"><input id="idea-search" placeholder="جستجو در عنوان، دسته یا شهر..." /></div><select id="idea-visibility"><option value="all">همه</option><option value="visible">منتشرشده</option><option value="hidden">پنهان‌شده</option></select></div>
      <div class="table-wrap"><table><thead><tr><th>ایده</th><th>دسته</th><th>شهر</th><th>تعامل</th><th>همکاری</th><th>وضعیت</th><th>تاریخ</th><th>عملیات</th></tr></thead><tbody id="ideas-body"></tbody></table></div>
      <div class="pager"><span>${num(result.total)} ایده</span></div>
    </div>`;
  const draw = () => {
    const search = $('#idea-search').value.trim().toLowerCase();
    const visibility = $('#idea-visibility').value;
    const filtered = ideas.filter((idea) => {
      const matchSearch = !search || `${idea.title} ${idea.category} ${idea.city}`.toLowerCase().includes(search);
      const matchVisibility = visibility === 'all' || (visibility === 'hidden' ? idea.hidden : !idea.hidden);
      return matchSearch && matchVisibility;
    });
    $('#ideas-body').innerHTML = filtered.map((idea) => `
      <tr>
        <td><div class="cell-title">${esc(idea.title)}</div><div class="cell-sub">${esc(idea.summary || '')}</div></td>
        <td>${esc(idea.category || '—')}</td>
        <td>${esc(idea.city || '—')}</td>
        <td>${num(idea.like_count)} پسند · ${num(idea.comment_count)} نظر</td>
        <td>${idea.collaboration_open ? '<span class="badge green">باز</span>' : '<span class="badge gray">بسته</span>'}</td>
        <td>${idea.hidden ? '<span class="badge gray">پنهان</span>' : '<span class="badge green">منتشرشده</span>'}</td>
        <td class="nowrap">${fmtDate(idea.created_at)}</td>
        <td><div class="cell-actions"><button class="btn ${idea.hidden ? 'btn-success' : 'btn-danger'} btn-sm" data-toggle="${idea.id}">${idea.hidden ? 'انتشار' : 'پنهان'}</button></div></td>
      </tr>`).join('') || '<tr><td colspan="8"><div class="empty">ایده‌ای پیدا نشد.</div></td></tr>';
    $$('[data-toggle]', $('#ideas-body')).forEach((button) => button.addEventListener('click', async () => {
      const idea = ideas.find((item) => item.id === button.dataset.toggle);
      try {
        await api(`/municipal/ideas/${idea.id}`, { method: 'PATCH', body: JSON.stringify({ hidden: !idea.hidden }) });
        toast(idea.hidden ? 'ایده منتشر شد.' : 'ایده پنهان شد.');
        await renderIdeas();
      } catch (error) { toast(error.message, 'error'); }
    }));
  };
  draw();
  $('#idea-search').addEventListener('input', draw);
  $('#idea-visibility').addEventListener('change', draw);
}


/* ----------------------------------------------------------------- fleet */
async function renderFleet() {
  const tab = new URLSearchParams(location.search).get('tab');
  if (tab && ['routes', 'buses', 'drivers', 'live'].includes(tab)) state.fleetTab = tab;
  stopFleetLive();
  $('#page').innerHTML = `
    <div class="panel">
      <div class="tabs">
        <button class="tab ${state.fleetTab === 'live' ? 'active' : ''}" data-fleet="live">ناوگان زنده</button>
        <button class="tab ${state.fleetTab === 'routes' ? 'active' : ''}" data-fleet="routes">خطوط اتوبوس</button>
        <button class="tab ${state.fleetTab === 'buses' ? 'active' : ''}" data-fleet="buses">اتوبوس‌ها</button>
        <button class="tab ${state.fleetTab === 'drivers' ? 'active' : ''}" data-fleet="drivers">رانندگان</button>
      </div>
      <div id="fleet-content"></div>
    </div>`;
  $$('.tab[data-fleet]', $('#page')).forEach((tab) => tab.addEventListener('click', () => {
    state.fleetTab = tab.dataset.fleet;
    renderFleet();
  }));
  if (state.fleetTab === 'live') await renderFleetLiveTab();
  else if (state.fleetTab === 'routes') await renderRoutesTab();
  else if (state.fleetTab === 'buses') await renderBusesTab();
  else await renderDriversTab();
}

const LIVE_LABELS = { live: 'لحظه‌ای', delayed: 'با تأخیر', stale: 'قدیمی' };
const LIVE_CLASS = { live: 'green', delayed: 'amber', stale: 'red' };
function liveBadge(status) {
  return `<span class="badge ${LIVE_CLASS[status] || 'gray'}">${LIVE_LABELS[status] || esc(status || 'نامشخص')}</span>`;
}
function fmtAge(seconds) {
  const value = Number(seconds || 0);
  if (value < 60) return `${num(value)} ثانیه پیش`;
  if (value < 3600) return `${num(Math.floor(value / 60))} دقیقه پیش`;
  return `${num(Math.floor(value / 3600))} ساعت پیش`;
}
function routeColor(route) {
  return route && /^#[0-9a-f]{6}$/i.test(route.color || '') ? route.color : '#246bfe';
}
async function renderFleetLiveTab() {
  stopFleetLive();
  $('#fleet-content').innerHTML = `
    <div class="fleet-live-head">
      <div><h3>وضعیت زنده ناوگان</h3><p class="muted">موقعیت اتوبوس‌هایی که در ۱۵ دقیقه اخیر موقعیت فرستاده‌اند. هر ۸ ثانیه به‌روزرسانی می‌شود.</p></div>
      <span class="badge green" id="fleet-live-updated">در حال دریافت...</span>
    </div>
    <div class="grid stats-grid fleet-live-stats">
      <div class="stat-card"><div class="stat-icon">${svgIcon('bus')}</div><div class="stat-body"><b id="live-bus-count">—</b><span>اتوبوس در حال ارسال</span></div></div>
      <div class="stat-card"><div class="stat-icon">${svgIcon('tracking')}</div><div class="stat-body"><b id="live-driver-count">—</b><span>راننده فعال</span></div></div>
      <div class="stat-card"><div class="stat-icon">${svgIcon('signal')}</div><div class="stat-body"><b id="live-tracking-count">—</b><span>ردیابی روشن</span></div></div>
      <div class="stat-card"><div class="stat-icon">${svgIcon('route')}</div><div class="stat-body"><b id="live-route-count">—</b><span>خط دارای اتوبوس</span></div></div>
    </div>
    <div class="fleet-live-grid">
      <div class="panel"><div id="fleet-live-map"></div><div class="fleet-live-legend"><span><i class="legend-dot live"></i>لحظه‌ای</span><span><i class="legend-dot delayed"></i>با تأخیر</span><span><i class="legend-dot stale"></i>قدیمی</span></div></div>
      <div class="panel"><div class="panel-head"><div><h3>اتوبوس‌های در مسیر</h3><p>آخرین موقعیت ثبت‌شده</p></div></div><div class="panel-body fleet-live-list" id="fleet-live-list"></div></div>
    </div>`;
  if (!window.L) {
    $('#fleet-live-map').innerHTML = '<div class="empty">کتابخانه نقشه بارگذاری نشد.</div>';
    await loadFleetLive(false);
    return;
  }
  state.fleetLiveMap = L.map('fleet-live-map', { zoomControl: true }).setView([35.84, 50.99], 11);
  L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', { maxZoom: 18, attribution: '© OpenStreetMap' }).addTo(state.fleetLiveMap);
  await loadFleetLive(true);
  state.fleetLiveTimer = setInterval(() => loadFleetLive(false), 8000);
}

async function loadFleetLive(fitBounds = false) {
  try {
    const data = await api('/municipal/fleet/live');
    if (!state.fleetLiveMap || !document.getElementById('fleet-live-map')) return;
    state.fleetLiveData = data;
    const buses = data.buses || [];
    const routes = data.routes || [];
    const counts = data.counts || {};
    if ($('#live-bus-count')) $('#live-bus-count').textContent = num(counts.tracking_buses ?? buses.length);
    if ($('#live-driver-count')) $('#live-driver-count').textContent = num(counts.active_drivers || 0);
    if ($('#live-tracking-count')) $('#live-tracking-count').textContent = num(counts.tracking_drivers || 0);
    if ($('#live-route-count')) $('#live-route-count').textContent = num(routes.length);

    state.fleetLivePolylines.forEach((line) => { try { line.remove(); } catch { /* ignore */ } });
    state.fleetLivePolylines = routes
      .filter((route) => (route.geometry || []).length >= 2)
      .map((route) => L.polyline((route.geometry || []).map((point) => [Number(point[0]), Number(point[1])]), { color: routeColor(route), weight: 4, opacity: 0.55 }).addTo(state.fleetLiveMap));

    state.fleetLiveMarkers.forEach((marker) => { try { marker.remove(); } catch { /* ignore */ } });
    state.fleetLiveMarkers = buses.map((bus) => {
      const color = routeColor(bus.route);
      const marker = L.marker([bus.latitude, bus.longitude], {
        icon: L.divIcon({
          className: '',
          html: `<div class="fleet-bus-marker" style="--route-color:${esc(color)}"><span>${esc(bus.route?.number || '🚌')}</span></div>`,
          iconSize: [34, 34],
          iconAnchor: [17, 17],
        }),
      }).addTo(state.fleetLiveMap);
      marker.bindPopup(`<b>${esc(bus.license_plate)} · خط ${esc(bus.route?.number || '')}</b><span>${esc(bus.driver?.full_name || 'بدون راننده')}</span><br><span>سرعت: ${bus.speed == null ? '—' : `${num(Math.round(Number(bus.speed) * 3.6))} km/h`}</span><br><span>آخرین موقعیت: ${fmtAge(bus.age_seconds)}</span>`);
      return marker;
    });

    $('#fleet-live-list').innerHTML = buses.length ? buses.map((bus) => `
      <div class="fleet-live-item">
        <div class="fleet-live-main">
          <span class="route-color-dot" style="background:${esc(routeColor(bus.route))}"></span>
          <div><div class="cell-title">${esc(bus.license_plate)} · خط ${esc(bus.route?.number || '—')}</div><div class="cell-sub">${esc(bus.driver?.full_name || 'بدون راننده')} · ${esc(bus.route?.name || '')}</div></div>
        </div>
        <div class="fleet-live-meta"><span>${bus.speed == null ? '—' : `${num(Math.round(Number(bus.speed) * 3.6))} km/h`}</span><span>${fmtAge(bus.age_seconds)}</span>${liveBadge(bus.status)}</div>
        <div class="fleet-live-actions"><button class="btn btn-ghost btn-sm" data-focus-live="${bus.bus_id}">نمایش روی نقشه</button><button class="btn btn-danger btn-sm" data-stop-live="${bus.driver?.id || ''}">توقف ردیابی</button></div>
      </div>`).join('') : '<div class="empty">اتوبوسی در حال ارسال موقعیت نیست. راننده باید ردیابی را در اپ روشن کند.</div>';

    $$('[data-focus-live]').forEach((button) => button.addEventListener('click', () => {
      const bus = (state.fleetLiveData?.buses || []).find((item) => item.bus_id === button.dataset.focusLive);
      if (bus) state.fleetLiveMap.setView([bus.latitude, bus.longitude], 15, { animate: true });
    }));
    $$('[data-stop-live]').forEach((button) => button.addEventListener('click', async () => {
      const driverId = button.dataset.stopLive;
      if (!driverId) return;
      if (!confirm('ردیابی این راننده متوقف شود؟')) return;
      try {
        await api(`/municipal/drivers/${driverId}/stop-tracking`, { method: 'POST', body: '{}' });
        toast('ردیابی راننده متوقف شد.');
        await loadFleetLive(false);
      } catch (error) { toast(error.message, 'error'); }
    }));

    if ($('#fleet-live-updated')) {
      $('#fleet-live-updated').textContent = `آخرین به‌روزرسانی: ${new Date().toLocaleTimeString('fa-IR')}`;
    }
    if (fitBounds && buses.length) {
      try {
        const points = buses.map((bus) => [bus.latitude, bus.longitude]);
        state.fleetLiveMap.fitBounds(L.latLngBounds(points), { padding: [42, 42], maxZoom: 14 });
      } catch { /* ignore */ }
    }
  } catch (error) {
    if ($('#fleet-live-updated')) $('#fleet-live-updated').textContent = 'خطا در دریافت وضعیت';
    toast(error.message, 'error');
  }
}

async function renderRoutesTab() {
  $('#fleet-content').innerHTML = '<div class="loading-card skeleton"></div>';
  const result = await api('/municipal/routes');
  const routes = result.items || [];
  $('#fleet-content').innerHTML = `
    <div class="toolbar"><div class="search"><input id="route-search" placeholder="جستجوی نام یا شماره خط..." /></div><button class="btn btn-primary" id="route-new">+ خط جدید</button></div>
    <div class="table-wrap"><table><thead><tr><th>خط</th><th>شماره</th><th>نقاط مسیر</th><th>ایستگاه‌ها</th><th>وضعیت</th><th>تاریخ</th><th>عملیات</th></tr></thead><tbody id="routes-body"></tbody></table></div>
    <div class="pager"><span>${num(routes.length)} خط</span></div>`;
  const draw = () => {
    const search = $('#route-search').value.trim().toLowerCase();
    const filtered = routes.filter((route) => !search || `${route.name} ${route.number}`.toLowerCase().includes(search));
    $('#routes-body').innerHTML = filtered.map((route) => `
      <tr>
        <td><div class="cell-title"><span style="display:inline-block;width:10px;height:10px;border-radius:50%;background:${esc(route.color || '#2563EB')};margin-left:6px"></span>${esc(route.name)}</div></td>
        <td dir="ltr">${esc(route.number)}</td>
        <td>${num((route.geometry || []).length)}</td>
        <td>${num((route.stops || []).length)}</td>
        <td>${activeBadge(route.is_active)}</td>
        <td class="nowrap">${fmtDate(route.created_at)}</td>
        <td><div class="cell-actions"><button class="btn btn-ghost btn-sm" data-edit="${route.id}">ویرایش</button><button class="btn btn-danger btn-sm" data-delete="${route.id}">غیرفعال</button></div></td>
      </tr>`).join('') || '<tr><td colspan="7"><div class="empty">خطی ثبت نشده. اولین خط را بساز.</div></td></tr>';
    $$('[data-edit]', $('#routes-body')).forEach((button) => button.addEventListener('click', () => openRouteModal(routes.find((route) => route.id === button.dataset.edit))));
    $$('[data-delete]', $('#routes-body')).forEach((button) => button.addEventListener('click', async () => {
      if (!confirm('این خط غیرفعال شود؟')) return;
      try { await api(`/municipal/routes/${button.dataset.delete}`, { method: 'DELETE' }); toast('خط غیرفعال شد.'); await renderRoutesTab(); }
      catch (error) { toast(error.message, 'error'); }
    }));
  };
  draw();
  $('#route-search').addEventListener('input', draw);
  $('#route-new').addEventListener('click', () => openRouteModal(null));
}

function openRouteModal(route) {
  const points = (route?.geometry || []).map((p) => [Number(p[0]), Number(p[1])]).filter((p) => Number.isFinite(p[0]) && Number.isFinite(p[1]));
  const stopsText = (route?.stops || []).map((s) => `${s.name}|${s.lat}|${s.lng}`).join('\n');
  $('#modal-title').textContent = route ? 'ویرایش خط اتوبوس' : 'خط اتوبوس جدید';
  $('#modal-submit').textContent = 'ذخیره خط';
  $('#modal-body').innerHTML = `
    <div class="form-grid">
      <div class="form-field"><label>نام خط</label><input id="route-name" value="${esc(route?.name || '')}" placeholder="مثلاً خط میدان کرج - طالقانی" required /></div>
      <div class="form-field"><label>شماره خط</label><input id="route-number" value="${esc(route?.number || '')}" placeholder="مثلاً ۱۰۱" dir="ltr" required /></div>
      <div class="form-field"><label>رنگ خط</label><input type="color" id="route-color" value="${esc(route?.color || '#2563EB')}" style="height:42px;padding:4px" /></div>
      <div class="form-field full"><label>نقاط مسیر روی نقشه</label><div class="cell-sub" style="font-size:10.5px;color:var(--muted)">روی نقشه کلیک کن تا نقطه مسیر اضافه شود (حداقل ۲ نقطه).</div><div id="route-editor-map" style="height:320px;border-radius:14px;overflow:hidden;border:1px solid var(--border);margin-top:6px"></div><div style="display:flex;justify-content:space-between;align-items:center;margin-top:6px"><span id="route-points-count" class="cell-sub">${points.length} نقطه</span><button type="button" id="route-clear" class="btn btn-ghost btn-sm">پاک کردن نقاط</button></div></div>
      <div class="form-field full"><label>ایستگاه‌ها (اختیاری، هر خط: نام|عرض|طول)</label><textarea id="route-stops" placeholder="میدان کرج|35.8400|50.9800">${esc(stopsText)}</textarea></div>
      <div class="form-field check full"><input type="checkbox" id="route-active" ${route?.is_active !== false ? 'checked' : ''} /><label for="route-active">خط فعال باشد</label></div>
    </div>`;
  $('#modal-root').classList.remove('hidden');
  let map = null;
  let polyline = null;
  let markers = [];
  const draw = () => {
    if (polyline) { try { polyline.remove(); } catch { /* ignore */ } polyline = null; }
    markers.forEach((m) => { try { m.remove(); } catch { /* ignore */ } });
    markers = [];
    if (map && points.length) {
      polyline = L.polyline(points, { color: '#246bfe', weight: 4, opacity: 0.9 }).addTo(map);
      markers = points.map((p) => L.circleMarker(p, { radius: 5, color: '#fff', weight: 2, fillColor: '#246bfe', fillOpacity: 1 }).addTo(map));
    }
    $('#route-points-count').textContent = `${points.length} نقطه`;
  };
  setTimeout(() => {
    if (!document.getElementById('route-editor-map')) return;
    map = L.map('route-editor-map').setView(points.length ? points[points.length - 1] : [35.84, 50.99], 11);
    L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', { maxZoom: 18, attribution: '© OpenStreetMap' }).addTo(map);
    draw();
    map.on('click', (event) => { points.push([event.latlng.lat, event.latlng.lng]); draw(); });
    if (points.length) { try { map.fitBounds(L.latLngBounds(points), { padding: [24, 24] }); } catch { /* ignore */ } }
    state.routeEditorMap = map;
  }, 80);
  $('#route-clear').addEventListener('click', () => { points.length = 0; draw(); });
  $('#modal-form').onsubmit = async (event) => {
    event.preventDefault();
    if (points.length < 2) { toast('حداقل دو نقطه برای مسیر انتخاب کن.', 'error'); return; }
    const stops = $('#route-stops').value.split('\n').map((line) => line.trim()).filter(Boolean).map((line) => {
      const [name, lat, lng] = line.split('|').map((part) => part.trim());
      return { name: name || 'ایستگاه', lat: Number(lat), lng: Number(lng) };
    }).filter((stop) => Number.isFinite(stop.lat) && Number.isFinite(stop.lng));
    const payload = {
      name: $('#route-name').value.trim(),
      number: $('#route-number').value.trim(),
      color: $('#route-color').value,
      geometry: points,
      stops,
      is_active: $('#route-active').checked,
    };
    if (!payload.name || !payload.number) { toast('نام و شماره خط الزامی است.', 'error'); return; }
    const button = $('#modal-submit');
    button.disabled = true; button.textContent = 'در حال ذخیره...';
    try {
      if (route) await api(`/municipal/routes/${route.id}`, { method: 'PATCH', body: JSON.stringify(payload) });
      else await api('/municipal/routes', { method: 'POST', body: JSON.stringify(payload) });
      closeModal();
      toast(route ? 'خط ویرایش شد.' : 'خط اضافه شد.');
      await renderRoutesTab();
    } catch (error) {
      toast(error.message, 'error');
    } finally {
      button.disabled = false; button.textContent = 'ذخیره خط';
    }
  };
}

async function renderBusesTab() {
  $('#fleet-content').innerHTML = '<div class="loading-card skeleton"></div>';
  const [routesResult, busesResult] = await Promise.all([api('/municipal/routes'), api('/municipal/buses')]);
  const routes = routesResult.items || [];
  const buses = busesResult.items || [];
  $('#fleet-content').innerHTML = `
    <div class="toolbar"><div class="search"><input id="bus-search" placeholder="جستجوی پلاک، مدل یا شناسه خودرو..." /></div><button class="btn btn-primary" id="bus-new">+ اتوبوس جدید</button></div>
    <div class="table-wrap"><table><thead><tr><th>اتوبوس</th><th>شناسه خودرو</th><th>خط</th><th>راننده</th><th>وضعیت</th><th>تاریخ</th><th>عملیات</th></tr></thead><tbody id="buses-body"></tbody></table></div>
    <div class="pager"><span>${num(buses.length)} اتوبوس</span></div>`;
  const draw = () => {
    const search = $('#bus-search').value.trim().toLowerCase();
    const filtered = buses.filter((bus) => !search || `${bus.license_plate} ${bus.model} ${bus.vehicle_identifier} ${bus.route?.name || ''}`.toLowerCase().includes(search));
    $('#buses-body').innerHTML = filtered.map((bus) => `
      <tr>
        <td><div class="cell-title" dir="ltr">${esc(bus.license_plate)}</div><div class="cell-sub">${esc(bus.color || '')} ${esc(bus.model || '')}</div></td>
        <td dir="ltr">${esc(bus.vehicle_identifier)}</td>
        <td>${bus.route ? `${esc(bus.route.number)} · ${esc(bus.route.name)}` : '—'}</td>
        <td>${bus.driver ? `${esc(bus.driver.full_name)} <span class="cell-sub">(${esc(bus.driver.driver_code)})</span>` : '<span class="badge gray">بدون راننده</span>'}</td>
        <td>${activeBadge(bus.is_active)}</td>
        <td class="nowrap">${fmtDate(bus.created_at)}</td>
        <td><div class="cell-actions"><button class="btn btn-ghost btn-sm" data-edit="${bus.id}">ویرایش</button><button class="btn btn-danger btn-sm" data-delete="${bus.id}">غیرفعال</button></div></td>
      </tr>`).join('') || '<tr><td colspan="7"><div class="empty">اتوبوسی ثبت نشده است.</div></td></tr>';
    $$('[data-edit]', $('#buses-body')).forEach((button) => button.addEventListener('click', () => openBusModal(buses.find((bus) => bus.id === button.dataset.edit), routes)));
    $$('[data-delete]', $('#buses-body')).forEach((button) => button.addEventListener('click', async () => {
      if (!confirm('این اتوبوس غیرفعال شود؟')) return;
      try { await api(`/municipal/buses/${button.dataset.delete}`, { method: 'DELETE' }); toast('اتوبوس غیرفعال شد.'); await renderBusesTab(); }
      catch (error) { toast(error.message, 'error'); }
    }));
  };
  draw();
  $('#bus-search').addEventListener('input', draw);
  $('#bus-new').addEventListener('click', () => openBusModal(null, routes));
}

function openBusModal(bus, routes) {
  const activeRoutes = routes.filter((route) => route.is_active || route.id === bus?.route_id);
  if (!activeRoutes.length) { toast('ابتدا یک خط اتوبوس بساز.', 'error'); return; }
  openFormModal({
    title: bus ? 'ویرایش اتوبوس' : 'اتوبوس جدید',
    fields: [
      { name: 'license_plate', label: 'پلاک اتوبوس', required: true, dir: 'ltr' },
      { name: 'color', label: 'رنگ اتوبوس' },
      { name: 'model', label: 'مدل / نوع اتوبوس' },
      { name: 'vehicle_identifier', label: 'شناسه خودرو', required: true, dir: 'ltr' },
      { name: 'route_id', label: 'خط تخصیصی', type: 'select', options: activeRoutes.map((route) => [route.id, `${route.number} - ${route.name}`]) },
      { name: 'is_active', label: 'فعال باشد', type: 'checkbox', default: true },
    ],
    values: bus || {},
    onSubmit: async (data) => {
      if (bus) await api(`/municipal/buses/${bus.id}`, { method: 'PATCH', body: JSON.stringify(data) });
      else await api('/municipal/buses', { method: 'POST', body: JSON.stringify(data) });
      toast(bus ? 'اتوبوس ویرایش شد.' : 'اتوبوس اضافه شد.');
      await renderBusesTab();
    },
  });
}

async function renderDriversTab() {
  $('#fleet-content').innerHTML = '<div class="loading-card skeleton"></div>';
  const [busesResult, driversResult] = await Promise.all([api('/municipal/buses'), api('/municipal/drivers')]);
  const buses = busesResult.items || [];
  const drivers = driversResult.items || [];
  $('#fleet-content').innerHTML = `
    <div class="toolbar"><div class="search"><input id="driver-search" placeholder="جستجوی نام، کد راننده یا پلاک..." /></div><button class="btn btn-primary" id="driver-new">+ راننده جدید</button></div>
    <div class="table-wrap"><table><thead><tr><th>راننده</th><th>کد راننده</th><th>موبایل</th><th>اتوبوس</th><th>خط</th><th>وضعیت</th><th>ردیابی</th><th>عملیات</th></tr></thead><tbody id="drivers-body"></tbody></table></div>
    <div class="pager"><span>${num(drivers.length)} راننده</span></div>`;
  const draw = () => {
    const search = $('#driver-search').value.trim().toLowerCase();
    const filtered = drivers.filter((driver) => !search || `${driver.full_name} ${driver.driver_code} ${driver.phone} ${driver.bus?.license_plate || ''}`.toLowerCase().includes(search));
    $('#drivers-body').innerHTML = filtered.map((driver) => `
      <tr>
        <td><div class="cell-title">${esc(driver.full_name)} ${driver.is_simulated ? '<span class="badge violet">تستی/خودکار</span>' : ''}</div></td>
        <td dir="ltr">${esc(driver.driver_code)}</td>
        <td dir="ltr">${esc(driver.phone || '—')}</td>
        <td><span dir="ltr">${esc(driver.bus?.license_plate || '—')}</span><div class="cell-sub">${esc(driver.bus?.color || '')}</div></td>
        <td>${driver.route ? `${esc(driver.route.number)} · ${esc(driver.route.name)}` : '—'}</td>
        <td>${activeBadge(driver.is_active)}</td>
        <td>${driver.tracking_active ? '<span class="badge green">در حال ارسال</span>' : '<span class="badge gray">غیرفعال</span>'}<div class="cell-sub">${driver.last_location_at ? fmtDate(driver.last_location_at) : '—'}</div></td>
        <td><div class="cell-actions"><button class="btn btn-ghost btn-sm" data-edit="${driver.id}">ویرایش</button><button class="btn btn-ghost btn-sm" data-reset="${driver.id}">رمز جدید</button>${driver.tracking_active ? `<button class="btn btn-danger btn-sm" data-stop="${driver.id}">توقف ردیابی</button>` : ''}<button class="btn btn-danger btn-sm" data-delete="${driver.id}">غیرفعال</button></div></td>
      </tr>`).join('') || '<tr><td colspan="8"><div class="empty">راننده‌ای ثبت نشده است.</div></td></tr>';
    $$('[data-edit]', $('#drivers-body')).forEach((button) => button.addEventListener('click', () => openDriverModal(drivers.find((driver) => driver.id === button.dataset.edit), buses)));
    $$('[data-reset]', $('#drivers-body')).forEach((button) => button.addEventListener('click', () => resetDriverPassword(drivers.find((driver) => driver.id === button.dataset.reset))));
    $$('[data-stop]', $('#drivers-body')).forEach((button) => button.addEventListener('click', async () => {
      if (!confirm('ردیابی این راننده متوقف شود؟')) return;
      try { await api(`/municipal/drivers/${button.dataset.stop}/stop-tracking`, { method: 'POST', body: '{}' }); toast('ردیابی راننده متوقف شد.'); await renderDriversTab(); }
      catch (error) { toast(error.message, 'error'); }
    }));
    $$('[data-delete]', $('#drivers-body')).forEach((button) => button.addEventListener('click', async () => {
      if (!confirm('این راننده غیرفعال شود؟ نشست فعال او هم باطل می‌شود.')) return;
      try { await api(`/municipal/drivers/${button.dataset.delete}`, { method: 'DELETE' }); toast('راننده غیرفعال شد.'); await renderDriversTab(); }
      catch (error) { toast(error.message, 'error'); }
    }));
  };
  draw();
  $('#driver-search').addEventListener('input', draw);
  $('#driver-new').addEventListener('click', () => openDriverModal(null, buses));
}

function openDriverModal(driver, buses) {
  const available = buses.filter((bus) => bus.is_active && (!bus.driver || (driver && bus.id === driver.bus_id)));
  if (!available.length) { toast('اتوبوس آزادی برای تخصیص وجود ندارد. ابتدا اتوبوس بساز.', 'error'); return; }
  openFormModal({
    title: driver ? 'ویرایش راننده' : 'راننده جدید',
    fields: [
      { name: 'full_name', label: 'نام و نام خانوادگی', required: true },
      { name: 'phone', label: 'شماره موبایل', dir: 'ltr' },
      { name: 'bus_id', label: 'اتوبوس تخصیصی (راننده مختص خط همین اتوبوس است)', type: 'select', options: available.map((bus) => [bus.id, `${bus.license_plate} · خط ${bus.route?.number || ''} - ${bus.route?.name || ''}`]) },
      { name: 'is_simulated', label: 'راننده تستی (حرکت خودکار روی مسیر)', type: 'checkbox' },
      { name: 'password', label: 'رمز عبور جدید (اختیاری)', type: 'password', full: true },
      { name: 'is_active', label: 'حساب فعال باشد', type: 'checkbox', default: true },
    ],
    values: driver || {},
    onSubmit: async (data) => {
      if (!data.password) delete data.password;
      const response = driver
        ? await api(`/municipal/drivers/${driver.id}`, { method: 'PATCH', body: JSON.stringify(data) })
        : await api('/municipal/drivers', { method: 'POST', body: JSON.stringify(data) });
      toast(driver ? 'راننده ویرایش شد.' : 'راننده ساخته شد.');
      await renderDriversTab();
      if (response.credentials) {
        showCredentials(response.credentials);
        return false;
      }
    },
  });
}

async function resetDriverPassword(driver) {
  if (!driver) return;
  if (!confirm(`رمز عبور ${driver.full_name} بازنشانی شود؟`)) return;
  try {
    const credentials = await api(`/municipal/drivers/${driver.id}/reset-password`, { method: 'POST', body: '{}' });
    showCredentials(credentials);
    await renderDriversTab();
  } catch (error) { toast(error.message, 'error'); }
}

function showCredentials(credentials) {
  $('#modal-title').textContent = 'اطلاعات ورود راننده';
  $('#modal-submit').textContent = 'متوجه شدم';
  $('#modal-body').innerHTML = `
    <div class="form-grid">
      <div class="form-field full"><label>کد راننده</label><input readonly value="${esc(credentials.driver_code)}" dir="ltr" /></div>
      <div class="form-field full"><label>رمز عبور</label><input readonly value="${esc(credentials.password)}" dir="ltr" /></div>
    </div>
    <p class="cell-sub" style="margin-top:10px">این اطلاعات را به راننده بده. رمز عبور دیگر نمایش داده نمی‌شود.</p>`;
  $('#modal-root').classList.remove('hidden');
  $('#modal-form').onsubmit = (event) => { event.preventDefault(); closeModal(); };
}

/* ---------------------------------------------------------------- modal */
function closeModal() {
  if (state.routeEditorMap) { try { state.routeEditorMap.remove(); } catch { /* ignore */ } state.routeEditorMap = null; }
  $('#modal-root').classList.add('hidden');
  $('#modal-body').innerHTML = '';
  $('#modal-form').onsubmit = null;
}

document.addEventListener('DOMContentLoaded', boot);
