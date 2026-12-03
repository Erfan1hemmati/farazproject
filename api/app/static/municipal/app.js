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
  poll: null,
};

const $ = (sel, root = document) => root.querySelector(sel);
const $$ = (sel, root = document) => Array.from(root.querySelectorAll(sel));

const PAGE_META = {
  dashboard: ['داشبورد شهرداری', 'نمای کلی گزارش‌ها و ایده‌های شهری'],
  reports: ['گزارش‌های شهری', 'نقشه، پیگیری و تغییر وضعیت گزارش‌ها'],
  ideas: ['ایده‌ها', 'بررسی ایده‌های شهری شهروندان'],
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
function statusBadge(status) {
  return `<span class="badge ${STATUS_CLASS[status] || 'gray'}">${esc(STATUS_LABELS[status] || status)}</span>`;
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

/* ----------------------------------------------------------- dashboard */
function svgIcon(name) {
  const icons = {
    reports: '<path d="M21 10c0 7-9 13-9 13S3 17 3 10a9 9 0 1 1 18 0Z"/><circle cx="12" cy="10" r="3"/>',
    open: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    resolved: '<path d="M20 6 9 17l-5-5"/>',
    today: '<rect x="3" y="4" width="18" height="18" rx="2"/><path d="M16 2v4M8 2v4M3 10h18"/>',
    ideas: '<path d="M9 18h6"/><path d="M10 22h4"/><path d="M12 2a7 7 0 0 0-4 12.7c.6.5 1 1.3 1 2.3h6c0-1 .4-1.8 1-2.3A7 7 0 0 0 12 2Z"/>',
    rate: '<path d="M3 3v18h18"/><path d="m7 14 4-4 3 3 5-6"/>',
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
  ];
  $('#page').innerHTML = `
    <div class="grid stats-grid">
      ${cards.map(([key, label, value, icon]) => `<div class="stat-card"><div class="stat-icon">${svgIcon(icon)}</div><div class="stat-body"><b>${typeof value === 'string' ? value : num(value)}</b><span>${label}</span></div></div>`).join('')}
    </div>
    <div class="grid chart-grid">
      <div class="panel"><div class="panel-head"><div><h3>گزارش‌های هفته</h3><p>۷ روز اخیر</p></div></div><div class="panel-body"><div class="chart-box"><canvas id="reports-chart"></canvas></div></div></div>
      <div class="panel"><div class="panel-head"><div><h3>وضعیت گزارش‌ها</h3><p>نسبت وضعیت‌ها</p></div></div><div class="panel-body"><div class="chart-box"><canvas id="status-chart"></canvas></div></div></div>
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
        <span class="badge gray" id="report-count"></span>
      </div>
      <div class="panel-body">
        <div class="reports-grid"><div id="report-map"></div><div><div class="report-list" id="report-list"></div></div></div>
      </div>
    </div>
    <div class="panel" id="report-detail-panel" style="display:none"></div>`;
  initMap();
  const draw = () => {
    const search = $('#report-search').value.trim().toLowerCase();
    const status = $('#report-status').value;
    const filtered = state.reports.filter((report) => {
      const matchSearch = !search || `${report.title} ${report.tracking_code} ${report.address} ${report.description}`.toLowerCase().includes(search);
      const matchStatus = status === 'all' || report.status === status;
      return matchSearch && matchStatus;
    });
    $('#report-count').textContent = `${num(filtered.length)} گزارش`;
    $('#report-list').innerHTML = filtered.map((report) => `
      <div class="report-item ${state.selectedReport?.id === report.id ? 'active' : ''}" data-report="${report.id}">
        <h4>${esc(report.title)}</h4><p>${esc(report.category)} · ${esc(report.address || 'بدون آدرس')}</p>
        <div style="margin-top:5px;display:flex;justify-content:space-between;align-items:center"><span class="cell-sub" dir="ltr">${esc(report.tracking_code)}</span>${statusBadge(report.status)}</div>
      </div>`).join('') || '<div class="empty">گزارشی پیدا نشد.</div>';
    $$('[data-report]', $('#report-list')).forEach((el) => el.addEventListener('click', () => selectReport(el.dataset.report)));
    drawMarkers(filtered);
  };
  draw();
  $('#report-search').addEventListener('input', draw);
  $('#report-status').addEventListener('change', draw);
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

/* ---------------------------------------------------------------- modal */
function closeModal() {
  $('#modal-root').classList.add('hidden');
  $('#modal-body').innerHTML = '';
  $('#modal-form').onsubmit = null;
}

document.addEventListener('DOMContentLoaded', boot);
