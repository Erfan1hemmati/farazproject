'use strict';

const API = '/api/v1';
const LS_KEY = 'faraz_admin_token';

const state = {
  token: localStorage.getItem(LS_KEY),
  user: null,
  page: 'dashboard',
  charts: {},
  map: null,
  reportMarkers: [],
  reports: [],
  selectedReport: null,
  eduTab: 'courses',
  poll: null,
};

const $ = (sel, root = document) => root.querySelector(sel);
const $$ = (sel, root = document) => Array.from(root.querySelectorAll(sel));

const PAGE_META = {
  dashboard: ['داشبورد', 'نمای کلی اپلیکیشن'],
  users: ['کاربران', 'مدیریت حساب‌ها و دسترسی‌ها'],
  reports: ['گزارش‌های شهری', 'نقشه و پیگیری وضعیت گزارش‌ها'],
  jobs: ['فرصت‌های شغلی', 'ثبت و مدیریت موقعیت‌های شغلی'],
  ideas: ['ایده‌ها', 'بررسی و مدیریت ایده‌های کاربران'],
  education: ['آموزش', 'مدیریت دوره‌ها و مقالات'],
  news: ['اخبار', 'مدیریت اخبار و محتوا'],
  sources: ['منابع خبری', 'افزودن و حذف منابع'],
};

const STATUS_LABELS = {
  submitted: 'ثبت‌شده',
  under_review: 'در حال بررسی',
  referred: 'ارجاع‌شده',
  in_progress: 'در حال پیگیری',
  resolved: 'حل‌شده',
};
const STATUS_CLASS = {
  submitted: 'blue',
  under_review: 'amber',
  referred: 'violet',
  in_progress: 'teal',
  resolved: 'green',
};
const STATUS_COLOR = {
  submitted: '#2f7bff',
  under_review: '#f5a623',
  referred: '#7c3aed',
  in_progress: '#0891b2',
  resolved: '#16a97a',
};
const ROLE_LABELS = {
  user: 'کاربر',
  content_manager: 'مدیر محتوا',
  municipal_operator: 'اپراتور شهری',
  administrator: 'مدیر کل',
};

function esc(value) {
  return String(value ?? '').replace(/[&<>"']/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[ch]));
}
function num(value) {
  return Number(value || 0).toLocaleString('fa-IR');
}
function fmtDate(value) {
  if (!value) return '—';
  try {
    return new Date(value).toLocaleDateString('fa-IR', { year: 'numeric', month: 'short', day: 'numeric' });
  } catch { return '—'; }
}
function shortDate(value) {
  try { return new Date(value).toLocaleDateString('fa-IR', { month: 'short', day: 'numeric' }); } catch { return value; }
}
function statusBadge(status) {
  return `<span class="badge ${STATUS_CLASS[status] || 'gray'}">${esc(STATUS_LABELS[status] || status)}</span>`;
}
function roleBadge(role) {
  return `<span class="badge ${role === 'administrator' ? 'violet' : role === 'municipal_operator' ? 'teal' : role === 'content_manager' ? 'amber' : 'gray'}">${esc(ROLE_LABELS[role] || role)}</span>`;
}
function activeBadge(active) {
  return active ? '<span class="badge green">فعال</span>' : '<span class="badge gray">غیرفعال</span>';
}
function initial(name) {
  return esc((name || 'ک').trim().charAt(0));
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
  const name = state.user?.full_name || 'مدیر';
  $('#admin-name').textContent = name;
  $('.admin-avatar').textContent = initial(name);
}

function logout(showMessage = true) {
  state.token = null;
  state.user = null;
  localStorage.removeItem(LS_KEY);
  destroyCharts();
  destroyMap();
  if (state.poll) clearInterval(state.poll);
  showLogin();
  if (showMessage) toast('از پنل خارج شدید.', 'success');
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
      const data = await api('/admin/login', { method: 'POST', body: JSON.stringify({ password }) });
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
    state.user = await api('/admin/me');
    showApp();
    if (!location.hash) location.hash = '#/dashboard';
    await route();
  } catch {
    showLogin();
  }

  state.poll = setInterval(refreshOnline, 20000);
}

async function refreshOnline() {
  if (!state.token) return;
  try {
    const stats = await api('/admin/stats');
    applyOnline(stats.online);
  } catch { /* silent */ }
}

function applyOnline(online) {
  const count = Number(online?.connections || 0);
  const text = `آنلاین: ${num(count)}`;
  $('#top-online').textContent = text;
  $('#sidebar-online').textContent = text;
  const card = $('.stat-card[data-key="online"] b');
  if (card) card.textContent = num(count);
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
    if (page === 'users') await renderUsers();
    if (page === 'reports') await renderReports();
    if (page === 'jobs') await renderJobs();
    if (page === 'ideas') await renderIdeas();
    if (page === 'education') await renderEducation();
    if (page === 'news') await renderNews();
    if (page === 'sources') await renderSources();
    $('#page').dataset.ready = '1';
  } catch (error) {
    $('#page').innerHTML = `<div class="panel"><div class="empty">${esc(error.message)}</div></div>`;
  }
}

function loadingPage() {
  $('#page').innerHTML = `
    <div class="grid stats-grid">
      ${Array.from({ length: 4 }).map(() => '<div class="panel loading-card skeleton"></div>').join('')}
    </div>
    <div class="panel loading-card skeleton"></div>`;
}

function destroyCharts() {
  Object.values(state.charts).forEach((chart) => { try { chart.destroy(); } catch { /* ignore */ } });
  state.charts = {};
}
function destroyMap() {
  state.reportMarkers = [];
  state.reports = [];
  state.selectedReport = null;
  if (state.map) { try { state.map.remove(); } catch { /* ignore */ } state.map = null; }
}

/* ----------------------------------------------------------- dashboard */
function svgIcon(name) {
  const icons = {
    users: '<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>',
    online: '<path d="M22 12h-4l-3 9L9 3l-3 9H2"/>',
    reports: '<path d="M21 10c0 7-9 13-9 13S3 17 3 10a9 9 0 1 1 18 0Z"/><circle cx="12" cy="10" r="3"/>',
    jobs: '<rect x="2" y="7" width="20" height="14" rx="2"/><path d="M16 7V5a2 2 0 0 0-2-2h-4a2 2 0 0 0-2 2v2"/>',
    ideas: '<path d="M9 18h6"/><path d="M10 22h4"/><path d="M12 2a7 7 0 0 0-4 12.7c.6.5 1 1.3 1 2.3h6c0-1 .4-1.8 1-2.3A7 7 0 0 0 12 2Z"/>',
    news: '<path d="M4 22h16a2 2 0 0 0 2-2V4a2 2 0 0 0-2-2H8a2 2 0 0 0-2 2v16a2 2 0 0 1-2 2Z"/><path d="M18 14h-8"/><path d="M15 18h-5"/><path d="M10 6h8v4h-8z"/>',
    courses: '<path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20"/><path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2Z"/>',
    articles: '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8Z"/><path d="M14 2v6h6"/><path d="M8 13h8"/><path d="M8 17h5"/>',
  };
  return `<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${icons[name] || ''}</svg>`;
}

async function renderDashboard() {
  destroyCharts();
  loadingPage();
  const stats = await api('/admin/stats');
  const totals = stats.totals || {};
  const cards = [
    ['users', 'کاربران', totals.users, 'users'],
    ['online', 'آنلاین در لحظه', stats.online?.connections || 0, 'online'],
    ['reports', 'گزارش‌های شهری', totals.reports, 'reports'],
    ['jobs', 'فرصت‌های شغلی', totals.jobs, 'jobs'],
    ['ideas', 'ایده‌ها', totals.ideas, 'ideas'],
    ['news', 'اخبار', totals.news, 'news'],
    ['courses', 'دوره‌ها', totals.courses, 'courses'],
    ['articles', 'مقالات', totals.articles, 'articles'],
  ];
  $('#page').innerHTML = `
    <div class="grid stats-grid">
      ${cards.map(([key, label, value, icon]) => `
        <div class="stat-card" data-key="${key}">
          <div class="stat-icon">${svgIcon(icon)}</div>
          <div class="stat-body"><b>${num(value)}</b><span>${label}</span></div>
        </div>`).join('')}
    </div>
    <div class="grid chart-grid">
      <div class="panel">
        <div class="panel-head"><div><h3>ثبت‌نام‌های هفته</h3><p>۷ روز اخیر</p></div></div>
        <div class="panel-body"><div class="chart-box"><canvas id="signup-chart"></canvas></div></div>
      </div>
      <div class="panel">
        <div class="panel-head"><div><h3>وضعیت گزارش‌ها</h3><p>نسبت وضعیت‌ها</p></div></div>
        <div class="panel-body"><div class="chart-box"><canvas id="report-chart"></canvas></div></div>
      </div>
    </div>
    <div class="split-2">
      <div class="panel">
        <div class="panel-head"><div><h3>کاربران تازه</h3><p>آخرین ثبت‌نام‌ها</p></div><a href="#/users" class="btn btn-ghost btn-sm">همه کاربران</a></div>
        <div class="panel-body"><div class="mini-list" id="recent-users"></div></div>
      </div>
      <div class="panel">
        <div class="panel-head"><div><h3>گزارش‌های تازه</h3><p>آخرین گزارش‌های شهری</p></div><a href="#/reports" class="btn btn-ghost btn-sm">نقشه گزارش‌ها</a></div>
        <div class="panel-body"><div class="mini-list" id="recent-reports"></div></div>
      </div>
    </div>`;
  applyOnline(stats.online);

  $('#recent-users').innerHTML = (stats.recent_users || []).map((user) => `
    <div class="mini-row">
      <div class="who"><div class="avatar sm">${initial(user.full_name)}</div><div><div>${esc(user.full_name)}</div><div class="cell-sub">${esc(user.mobile)}</div></div></div>
      <div class="muted">${fmtDate(user.created_at)}</div>
    </div>`).join('') || '<div class="empty">کاربری یافت نشد.</div>';

  $('#recent-reports').innerHTML = (stats.recent_reports || []).map((report) => `
    <div class="mini-row">
      <div><div class="cell-title">${esc(report.title)}</div><div class="cell-sub">${esc(report.author?.full_name || '—')} · ${esc(report.category)}</div></div>
      ${statusBadge(report.status)}
    </div>`).join('') || '<div class="empty">گزارشی یافت نشد.</div>';

  drawSignupChart(stats.signups || []);
  drawReportChart(stats.report_status || {});
}

function drawSignupChart(rows) {
  const ctx = $('#signup-chart');
  if (!ctx || !window.Chart) return;
  state.charts.signups = new Chart(ctx, {
    type: 'line',
    data: {
      labels: rows.map((r) => shortDate(r.date)),
      datasets: [{
        label: 'ثبت‌نام',
        data: rows.map((r) => r.count),
        borderColor: '#246bfe',
        backgroundColor: 'rgba(36,107,254,.12)',
        fill: true,
        tension: 0.42,
        borderWidth: 2.5,
        pointRadius: 3,
        pointBackgroundColor: '#fff',
        pointBorderColor: '#246bfe',
        pointBorderWidth: 2,
      }],
    },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      plugins: { legend: { display: false } },
      scales: {
        x: { grid: { display: false }, ticks: { color: '#7d89a6', font: { family: 'Yekan', size: 10 } } },
        y: { beginAtZero: true, grid: { color: '#eef2fa' }, ticks: { color: '#7d89a6', font: { family: 'Yekan', size: 10 }, precision: 0 } },
      },
    },
  });
}

function drawReportChart(map) {
  const ctx = $('#report-chart');
  if (!ctx || !window.Chart) return;
  const entries = Object.entries(map);
  const labels = entries.map(([key]) => STATUS_LABELS[key] || key);
  const colors = entries.map(([key]) => STATUS_COLOR[key] || '#94a3b8');
  state.charts.reports = new Chart(ctx, {
    type: 'doughnut',
    data: { labels, datasets: [{ data: entries.map(([, value]) => value), backgroundColor: colors, borderWidth: 0, hoverOffset: 6 }] },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      cutout: '66%',
      plugins: { legend: { position: 'bottom', labels: { color: '#7d89a6', font: { family: 'Yekan', size: 10 }, boxWidth: 9, boxHeight: 9, usePointStyle: true, pointStyle: 'circle', padding: 12 } } },
    },
  });
}

/* --------------------------------------------------------------- users */
async function renderUsers() {
  loadingPage();
  const result = await api('/admin/users?page=1&page_size=50');
  $('#page').innerHTML = `
    <div class="panel">
      <div class="toolbar">
        <div class="search"><input id="user-search" placeholder="جستجو در نام، موبایل یا شهر..." /></div>
        <select id="user-role"><option value="">همه نقش‌ها</option><option value="user">کاربر</option><option value="content_manager">مدیر محتوا</option><option value="municipal_operator">اپراتور شهری</option><option value="administrator">مدیر کل</option></select>
        <select id="user-active"><option value="">همه وضعیت‌ها</option><option value="true">فعال</option><option value="false">غیرفعال</option></select>
      </div>
      <div class="table-wrap"><table><thead><tr><th>کاربر</th><th>موبایل</th><th>شهر</th><th>نقش</th><th>وضعیت</th><th>تاریخ عضویت</th><th>عملیات</th></tr></thead><tbody id="users-body"></tbody></table></div>
      <div class="pager"><span id="users-total"></span></div>
    </div>`;
  let users = result.items || [];
  $('#users-total').textContent = `${num(result.total)} کاربر`;
  const draw = () => {
    const search = $('#user-search').value.trim().toLowerCase();
    const role = $('#user-role').value;
    const active = $('#user-active').value;
    const filtered = users.filter((user) => {
      const matchSearch = !search || `${user.full_name} ${user.mobile} ${user.city}`.toLowerCase().includes(search);
      const matchRole = !role || user.role === role;
      const matchActive = !active || String(user.is_active) === active;
      return matchSearch && matchRole && matchActive;
    });
    $('#users-body').innerHTML = filtered.map((user) => `
      <tr>
        <td><div class="user-cell"><div class="avatar">${initial(user.full_name)}</div><div><div class="cell-title">${esc(user.full_name)}</div><div class="cell-sub">${esc(user.verified ? 'تأیید شده' : 'تأیید نشده')}</div></div></div></td>
        <td dir="ltr">${esc(user.mobile)}</td>
        <td>${esc(user.city || '—')}</td>
        <td>${roleBadge(user.role)}</td>
        <td>${activeBadge(user.is_active)}</td>
        <td class="nowrap">${fmtDate(user.created_at)}</td>
        <td><div class="cell-actions"><button class="btn btn-ghost btn-sm" data-edit="${user.id}">ویرایش</button></div></td>
      </tr>`).join('') || '<tr><td colspan="7"><div class="empty">کاربری پیدا نشد.</div></td></tr>';
    $$('[data-edit]', $('#users-body')).forEach((button) => {
      button.addEventListener('click', () => {
        const user = users.find((item) => item.id === button.dataset.edit);
        editUser(user);
      });
    });
  };
  draw();
  $('#user-search').addEventListener('input', draw);
  $('#user-role').addEventListener('change', draw);
  $('#user-active').addEventListener('change', draw);
}

function editUser(user) {
  openFormModal({
    title: `ویرایش ${user.full_name}`,
    fields: [
      { name: 'role', label: 'نقش کاربر', type: 'select', options: [['user', 'کاربر'], ['content_manager', 'مدیر محتوا'], ['municipal_operator', 'اپراتور شهری'], ['administrator', 'مدیر کل']] },
      { name: 'is_active', label: 'حساب فعال باشد', type: 'checkbox' },
      { name: 'verified', label: 'تأیید شده', type: 'checkbox' },
    ],
    values: user,
    onSubmit: async (data) => {
      await api(`/admin/users/${user.id}`, { method: 'PATCH', body: JSON.stringify(data) });
      toast('کاربر به‌روزرسانی شد.');
      await renderUsers();
    },
  });
}

/* -------------------------------------------------------------- reports */
async function renderReports() {
  destroyMap();
  loadingPage();
  const result = await api('/admin/reports?page_size=300');
  state.reports = result.items || [];
  $('#page').innerHTML = `
    <div class="panel">
      <div class="toolbar">
        <div class="search"><input id="report-search" placeholder="جستجو در عنوان، کد پیگیری یا آدرس..." /></div>
        <select id="report-status"><option value="all">همه وضعیت‌ها</option>${Object.entries(STATUS_LABELS).map(([key, label]) => `<option value="${key}">${label}</option>`).join('')}</select>
        <span class="badge gray" id="report-count"></span>
      </div>
      <div class="panel-body">
        <div class="reports-grid">
          <div id="report-map"></div>
          <div>
            <div class="report-list" id="report-list"></div>
          </div>
        </div>
      </div>
    </div>
    <div class="panel" id="report-detail-panel" style="display:none"></div>`;

  initReportMap();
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
        <h4>${esc(report.title)}</h4>
        <p>${esc(report.category)} · ${esc(report.address || 'بدون آدرس')}</p>
        <div style="margin-top:5px;display:flex;justify-content:space-between;align-items:center"><span class="cell-sub" dir="ltr">${esc(report.tracking_code)}</span>${statusBadge(report.status)}</div>
      </div>`).join('') || '<div class="empty">گزارشی پیدا نشد.</div>';
    $$('[data-report]', $('#report-list')).forEach((el) => el.addEventListener('click', () => selectReport(el.dataset.report)));
    drawReportMarkers(filtered);
  };
  draw();
  $('#report-search').addEventListener('input', draw);
  $('#report-status').addEventListener('change', draw);
}

function initReportMap() {
  if (!window.L) return;
  state.map = L.map('report-map', { zoomControl: true, attributionControl: true }).setView([35.84, 50.99], 10);
  L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', { maxZoom: 18, attribution: '© OpenStreetMap' }).addTo(state.map);
}

function drawReportMarkers(reports) {
  if (!state.map) return;
  state.reportMarkers.forEach((marker) => marker.remove());
  state.reportMarkers = [];
  reports.forEach((report) => {
    const marker = L.marker([report.latitude, report.longitude], {
      icon: L.divIcon({
        className: '',
        html: `<div class="map-dot" style="background:${STATUS_COLOR[report.status] || '#2f7bff'}"></div>`,
        iconSize: [16, 16],
        iconAnchor: [8, 8],
      }),
    }).addTo(state.map);
    marker.bindPopup(`<b>${esc(report.title)}</b>${esc(STATUS_LABELS[report.status] || report.status)} · ${esc(report.category)}`);
    marker.on('click', () => selectReport(report.id));
    state.reportMarkers.push(marker);
  });
}

async function selectReport(id) {
  let report = state.reports.find((item) => item.id === id);
  if (!report) return;
  try { report = await api(`/admin/reports/${id}`); } catch { /* keep list data */ }
  state.selectedReport = report;
  const panel = $('#report-detail-panel');
  panel.style.display = 'block';
  panel.innerHTML = `<div class="panel-body" style="display:grid;grid-template-columns:1.3fr .9fr;gap:18px">
    <div class="report-detail">
      <div style="display:flex;justify-content:space-between;gap:10px;align-items:start">
        <div><h3 style="margin:0 0 4px">${esc(report.title)}</h3><div class="muted">${esc(report.category)} · <span dir="ltr">${esc(report.tracking_code)}</span></div></div>
        ${statusBadge(report.status)}
      </div>
      <div class="detail-row"><span>ثبت‌کننده</span><span>${esc(report.author?.full_name || '—')} · <span dir="ltr">${esc(report.author?.mobile || '')}</span></span></div>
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
      <div class="form-field" style="margin-top:8px"><label>یادداشت</label><textarea id="detail-note" placeholder="توضیح برای کاربر..."></textarea></div>
      <button class="btn btn-primary btn-block" id="detail-save" style="margin-top:10px">ثبت تغییر وضعیت</button>
    </div>
  </div>`;
  $('#detail-save').addEventListener('click', async () => {
    const button = $('#detail-save');
    button.disabled = true;
    button.textContent = 'در حال ذخیره...';
    try {
      await api(`/admin/reports/${report.id}`, {
        method: 'PATCH',
        body: JSON.stringify({ status: $('#detail-status').value, note: $('#detail-note').value.trim() }),
      });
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

/* ----------------------------------------------------------------- jobs */
async function renderJobs() {
  loadingPage();
  const result = await api('/admin/jobs?page_size=300');
  const jobs = result.items || [];
  $('#page').innerHTML = `
    <div class="panel">
      <div class="toolbar">
        <div class="search"><input id="job-search" placeholder="جستجو در عنوان یا شرکت..." /></div>
        <select id="job-active"><option value="">همه</option><option value="true">فعال</option><option value="false">غیرفعال</option></select>
        <button class="btn btn-primary" id="job-new">+ فرصت جدید</button>
      </div>
      <div class="table-wrap"><table><thead><tr><th>موقعیت</th><th>دسته</th><th>شهر</th><th>وضعیت</th><th>درخواست‌ها</th><th>تاریخ</th><th>عملیات</th></tr></thead><tbody id="jobs-body"></tbody></table></div>
      <div class="pager"><span>${num(result.total)} موقعیت</span></div>
    </div>`;
  const draw = () => {
    const search = $('#job-search').value.trim().toLowerCase();
    const active = $('#job-active').value;
    const filtered = jobs.filter((job) => {
      const matchSearch = !search || `${job.title} ${job.company_name} ${job.category}`.toLowerCase().includes(search);
      const matchActive = !active || String(job.is_active) === active;
      return matchSearch && matchActive;
    });
    $('#jobs-body').innerHTML = filtered.map((job) => `
      <tr>
        <td><div class="cell-title">${esc(job.title)}</div><div class="cell-sub">${esc(job.company_name)}</div></td>
        <td>${esc(job.category || '—')}</td>
        <td>${esc(job.location || '—')}</td>
        <td>${activeBadge(job.is_active)}</td>
        <td>${num(job.applicant_count)}</td>
        <td class="nowrap">${fmtDate(job.created_at)}</td>
        <td><div class="cell-actions"><button class="btn btn-ghost btn-sm" data-edit="${job.id}">ویرایش</button><button class="btn btn-danger btn-sm" data-delete="${job.id}">حذف</button></div></td>
      </tr>`).join('') || '<tr><td colspan="7"><div class="empty">موقعیتی پیدا نشد.</div></td></tr>';
    $$('[data-edit]', $('#jobs-body')).forEach((button) => button.addEventListener('click', () => editJob(jobs.find((job) => job.id === button.dataset.edit))));
    $$('[data-delete]', $('#jobs-body')).forEach((button) => button.addEventListener('click', () => deleteEntity('job', button.dataset.delete)));
  };
  draw();
  $('#job-search').addEventListener('input', draw);
  $('#job-active').addEventListener('change', draw);
  $('#job-new').addEventListener('click', () => editJob(null));
}

const JOB_FIELDS = [
  { name: 'title', label: 'عنوان موقعیت', required: true },
  { name: 'company_name', label: 'نام شرکت', required: true },
  { name: 'category', label: 'دسته‌بندی' },
  { name: 'location', label: 'شهر / موقعیت' },
  { name: 'employment_type', label: 'نوع همکاری', default: 'تمام‌وقت' },
  { name: 'experience_level', label: 'سطح تجربه' },
  { name: 'salary', label: 'حقوق', default: 'توافقی' },
  { name: 'source_name', label: 'منبع' },
  { name: 'source_url', label: 'لینک منبع', type: 'url' },
  { name: 'description', label: 'توضیحات', type: 'textarea', full: true },
  { name: 'company_about', label: 'درباره شرکت', type: 'textarea', full: true },
  { name: 'responsibilities', label: 'شرح وظایف (هر خط یک مورد)', type: 'textarea', list: true, full: true },
  { name: 'requirements', label: 'نیازمندی‌ها (هر خط یک مورد)', type: 'textarea', list: true, full: true },
  { name: 'benefits', label: 'مزایا (هر خط یک مورد)', type: 'textarea', list: true, full: true },
  { name: 'remote', label: 'دورکاری', type: 'checkbox' },
  { name: 'is_active', label: 'نمایش در اپ', type: 'checkbox', default: true },
];

function editJob(job) {
  openFormModal({
    title: job ? 'ویرایش فرصت شغلی' : 'فرصت شغلی جدید',
    fields: JOB_FIELDS,
    values: job || {},
    onSubmit: async (data) => {
      if (job) await api(`/admin/jobs/${job.id}`, { method: 'PATCH', body: JSON.stringify(data) });
      else await api('/admin/jobs', { method: 'POST', body: JSON.stringify(data) });
      toast(job ? 'فرصت شغلی ویرایش شد.' : 'فرصت شغلی اضافه شد.');
      await renderJobs();
    },
  });
}

/* ---------------------------------------------------------------- ideas */
async function renderIdeas() {
  loadingPage();
  const result = await api('/admin/ideas?page_size=100');
  const ideas = result.items || [];
  $('#page').innerHTML = `
    <div class="panel">
      <div class="toolbar">
        <div class="search"><input id="idea-search" placeholder="جستجو در عنوان، دسته یا نویسنده..." /></div>
        <select id="idea-visibility"><option value="all">همه</option><option value="visible">منتشرشده</option><option value="hidden">پنهان‌شده</option></select>
      </div>
      <div class="table-wrap"><table><thead><tr><th>ایده</th><th>نویسنده</th><th>دسته</th><th>تعامل</th><th>وضعیت</th><th>تاریخ</th><th>عملیات</th></tr></thead><tbody id="ideas-body"></tbody></table></div>
      <div class="pager"><span>${num(result.total)} ایده</span></div>
    </div>`;
  const draw = () => {
    const search = $('#idea-search').value.trim().toLowerCase();
    const visibility = $('#idea-visibility').value;
    const filtered = ideas.filter((idea) => {
      const matchSearch = !search || `${idea.title} ${idea.category} ${idea.author?.name || ''}`.toLowerCase().includes(search);
      const matchVisibility = visibility === 'all' || (visibility === 'hidden' ? idea.hidden : !idea.hidden);
      return matchSearch && matchVisibility;
    });
    $('#ideas-body').innerHTML = filtered.map((idea) => `
      <tr>
        <td><div class="cell-title">${esc(idea.title)}</div><div class="cell-sub">${esc(idea.summary || '')}</div></td>
        <td>${esc(idea.author?.name || '—')}</td>
        <td>${esc(idea.category || '—')}</td>
        <td>${num(idea.like_count)} پسند · ${num(idea.comment_count)} نظر</td>
        <td>${idea.hidden ? '<span class="badge gray">پنهان</span>' : '<span class="badge green">منتشرشده</span>'}</td>
        <td class="nowrap">${fmtDate(idea.created_at)}</td>
        <td><div class="cell-actions"><button class="btn ${idea.hidden ? 'btn-success' : 'btn-danger'} btn-sm" data-toggle="${idea.id}">${idea.hidden ? 'انتشار' : 'پنهان'}</button></div></td>
      </tr>`).join('') || '<tr><td colspan="7"><div class="empty">ایده‌ای پیدا نشد.</div></td></tr>';
    $$('[data-toggle]', $('#ideas-body')).forEach((button) => button.addEventListener('click', async () => {
      const idea = ideas.find((item) => item.id === button.dataset.toggle);
      try {
        await api(`/admin/ideas/${idea.id}`, { method: 'PATCH', body: JSON.stringify({ hidden: !idea.hidden }) });
        toast(idea.hidden ? 'ایده منتشر شد.' : 'ایده پنهان شد.');
        await renderIdeas();
      } catch (error) { toast(error.message, 'error'); }
    }));
  };
  draw();
  $('#idea-search').addEventListener('input', draw);
  $('#idea-visibility').addEventListener('change', draw);
}

/* ------------------------------------------------------------ education */
async function renderEducation() {
  $('#page').innerHTML = `
    <div class="panel">
      <div class="tabs"><button class="tab ${state.eduTab === 'courses' ? 'active' : ''}" data-tab="courses">دوره‌ها</button><button class="tab ${state.eduTab === 'articles' ? 'active' : ''}" data-tab="articles">مقالات</button></div>
      <div id="edu-content"></div>
    </div>`;
  $$('.tab', $('#page')).forEach((tab) => tab.addEventListener('click', () => { state.eduTab = tab.dataset.tab; renderEducation(); }));
  if (state.eduTab === 'courses') await renderCoursesTab();
  else await renderArticlesTab();
}

async function renderCoursesTab() {
  $('#edu-content').innerHTML = '<div class="loading-card skeleton"></div>';
  const result = await api('/admin/courses?page_size=100');
  const courses = result.items || [];
  $('#edu-content').innerHTML = `
    <div class="toolbar"><div class="search"><input id="course-search" placeholder="جستجوی دوره..." /></div><button class="btn btn-primary" id="course-new">+ دوره جدید</button></div>
    <div class="table-wrap"><table><thead><tr><th>دوره</th><th>مدرس</th><th>سطح</th><th>وضعیت</th><th>تاریخ</th><th>عملیات</th></tr></thead><tbody id="courses-body"></tbody></table></div>`;
  const draw = () => {
    const search = $('#course-search').value.trim().toLowerCase();
    const filtered = courses.filter((course) => !search || `${course.title} ${course.instructor} ${course.category}`.toLowerCase().includes(search));
    $('#courses-body').innerHTML = filtered.map((course) => `
      <tr><td><div class="cell-title">${esc(course.title)}</div><div class="cell-sub">${esc(course.category || '')}</div></td><td>${esc(course.instructor || '—')}</td><td>${esc(course.level || '—')}</td><td>${activeBadge(course.is_active)}</td><td class="nowrap">${fmtDate(course.created_at)}</td><td><div class="cell-actions"><button class="btn btn-ghost btn-sm" data-edit="${course.id}">ویرایش</button><button class="btn btn-danger btn-sm" data-delete="${course.id}">حذف</button></div></td></tr>`).join('') || '<tr><td colspan="6"><div class="empty">دوره‌ای پیدا نشد.</div></td></tr>';
    $$('[data-edit]', $('#courses-body')).forEach((button) => button.addEventListener('click', () => editCourse(courses.find((course) => course.id === button.dataset.edit))));
    $$('[data-delete]', $('#courses-body')).forEach((button) => button.addEventListener('click', () => deleteEntity('course', button.dataset.delete)));
  };
  draw();
  $('#course-search').addEventListener('input', draw);
  $('#course-new').addEventListener('click', () => editCourse(null));
}

const COURSE_FIELDS = [
  { name: 'title', label: 'عنوان دوره', required: true },
  { name: 'category', label: 'دسته‌بندی' },
  { name: 'instructor', label: 'مدرس' },
  { name: 'level', label: 'سطح' },
  { name: 'duration_minutes', label: 'مدت (دقیقه)', type: 'number' },
  { name: 'rating', label: 'امتیاز', type: 'number', step: '0.1' },
  { name: 'students_count', label: 'تعداد دانشجو', type: 'number' },
  { name: 'price_label', label: 'قیمت', default: 'رایگان' },
  { name: 'cover_image_url', label: 'لینک تصویر', type: 'url' },
  { name: 'description', label: 'توضیحات', type: 'textarea', full: true },
  { name: 'instructor_bio', label: 'درباره مدرس', type: 'textarea', full: true },
  { name: 'objectives', label: 'اهداف (هر خط یک مورد)', type: 'textarea', list: true, full: true },
  { name: 'is_free', label: 'رایگان', type: 'checkbox', default: true },
  { name: 'is_active', label: 'نمایش در اپ', type: 'checkbox', default: true },
];

function editCourse(course) {
  openFormModal({
    title: course ? 'ویرایش دوره' : 'دوره جدید',
    fields: COURSE_FIELDS,
    values: course || {},
    onSubmit: async (data) => {
      if (course) await api(`/admin/courses/${course.id}`, { method: 'PATCH', body: JSON.stringify(data) });
      else await api('/admin/courses', { method: 'POST', body: JSON.stringify(data) });
      toast(course ? 'دوره ویرایش شد.' : 'دوره اضافه شد.');
      await renderCoursesTab();
    },
  });
}

async function renderArticlesTab() {
  $('#edu-content').innerHTML = '<div class="loading-card skeleton"></div>';
  const result = await api('/admin/articles?page_size=100');
  const articles = result.items || [];
  $('#edu-content').innerHTML = `
    <div class="toolbar"><div class="search"><input id="article-search" placeholder="جستجوی مقاله..." /></div><button class="btn btn-primary" id="article-new">+ مقاله جدید</button></div>
    <div class="table-wrap"><table><thead><tr><th>مقاله</th><th>نویسنده</th><th>دسته</th><th>وضعیت</th><th>تاریخ</th><th>عملیات</th></tr></thead><tbody id="articles-body"></tbody></table></div>`;
  const draw = () => {
    const search = $('#article-search').value.trim().toLowerCase();
    const filtered = articles.filter((article) => !search || `${article.title} ${article.author} ${article.category}`.toLowerCase().includes(search));
    $('#articles-body').innerHTML = filtered.map((article) => `
      <tr><td><div class="cell-title">${esc(article.title)}</div><div class="cell-sub">${esc(article.summary || '')}</div></td><td>${esc(article.author || '—')}</td><td>${esc(article.category || '—')}</td><td>${activeBadge(article.is_active)}</td><td class="nowrap">${fmtDate(article.published_at)}</td><td><div class="cell-actions"><button class="btn btn-ghost btn-sm" data-edit="${article.id}">ویرایش</button><button class="btn btn-danger btn-sm" data-delete="${article.id}">حذف</button></div></td></tr>`).join('') || '<tr><td colspan="6"><div class="empty">مقاله‌ای پیدا نشد.</div></td></tr>';
    $$('[data-edit]', $('#articles-body')).forEach((button) => button.addEventListener('click', () => editArticle(articles.find((article) => article.id === button.dataset.edit))));
    $$('[data-delete]', $('#articles-body')).forEach((button) => button.addEventListener('click', () => deleteEntity('article', button.dataset.delete)));
  };
  draw();
  $('#article-search').addEventListener('input', draw);
  $('#article-new').addEventListener('click', () => editArticle(null));
}

const ARTICLE_FIELDS = [
  { name: 'title', label: 'عنوان مقاله', required: true },
  { name: 'category', label: 'دسته‌بندی' },
  { name: 'author', label: 'نویسنده' },
  { name: 'reading_minutes', label: 'زمان مطالعه (دقیقه)', type: 'number', default: 4 },
  { name: 'cover_image_url', label: 'لینک تصویر', type: 'url' },
  { name: 'summary', label: 'خلاصه', type: 'textarea', full: true },
  { name: 'content', label: 'متن مقاله', type: 'textarea', full: true },
  { name: 'is_active', label: 'نمایش در اپ', type: 'checkbox', default: true },
];

function editArticle(article) {
  openFormModal({
    title: article ? 'ویرایش مقاله' : 'مقاله جدید',
    fields: ARTICLE_FIELDS,
    values: article || {},
    onSubmit: async (data) => {
      if (article) await api(`/admin/articles/${article.id}`, { method: 'PATCH', body: JSON.stringify(data) });
      else await api('/admin/articles', { method: 'POST', body: JSON.stringify(data) });
      toast(article ? 'مقاله ویرایش شد.' : 'مقاله اضافه شد.');
      await renderArticlesTab();
    },
  });
}

/* ----------------------------------------------------------------- news */
async function renderNews() {
  loadingPage();
  const result = await api('/admin/news?page_size=100');
  const news = result.items || [];
  $('#page').innerHTML = `
    <div class="panel">
      <div class="toolbar"><div class="search"><input id="news-search" placeholder="جستجوی خبر یا منبع..." /></div><button class="btn btn-primary" id="news-new">+ خبر جدید</button></div>
      <div class="table-wrap"><table><thead><tr><th>خبر</th><th>منبع</th><th>دسته</th><th>ویژه</th><th>وضعیت</th><th>تاریخ</th><th>عملیات</th></tr></thead><tbody id="news-body"></tbody></table></div>
      <div class="pager"><span>${num(result.total)} خبر</span></div>
    </div>`;
  const draw = () => {
    const search = $('#news-search').value.trim().toLowerCase();
    const filtered = news.filter((item) => !search || `${item.title} ${item.source_name} ${item.category}`.toLowerCase().includes(search));
    $('#news-body').innerHTML = filtered.map((item) => `
      <tr><td><div class="cell-title">${esc(item.title)}</div><div class="cell-sub">${esc(item.summary || '')}</div></td><td>${esc(item.source_name || '—')}</td><td>${esc(item.category || '—')}</td><td>${item.featured ? '<span class="badge amber">ویژه</span>' : '—'}</td><td>${activeBadge(item.is_active)}</td><td class="nowrap">${fmtDate(item.published_at)}</td><td><div class="cell-actions"><button class="btn btn-ghost btn-sm" data-edit="${item.id}">ویرایش</button><button class="btn btn-danger btn-sm" data-delete="${item.id}">حذف</button></div></td></tr>`).join('') || '<tr><td colspan="7"><div class="empty">خبری پیدا نشد.</div></td></tr>';
    $$('[data-edit]', $('#news-body')).forEach((button) => button.addEventListener('click', () => editNews(news.find((item) => item.id === button.dataset.edit))));
    $$('[data-delete]', $('#news-body')).forEach((button) => button.addEventListener('click', () => deleteEntity('news', button.dataset.delete)));
  };
  draw();
  $('#news-search').addEventListener('input', draw);
  $('#news-new').addEventListener('click', () => editNews(null));
}

const NEWS_FIELDS = [
  { name: 'title', label: 'عنوان خبر', required: true },
  { name: 'category', label: 'دسته‌بندی' },
  { name: 'author', label: 'نویسنده / تحریریه' },
  { name: 'source_name', label: 'نام منبع' },
  { name: 'source_url', label: 'لینک منبع', type: 'url' },
  { name: 'cover_image_url', label: 'لینک تصویر', type: 'url' },
  { name: 'reading_minutes', label: 'زمان مطالعه (دقیقه)', type: 'number', default: 4 },
  { name: 'summary', label: 'خلاصه', type: 'textarea', full: true },
  { name: 'content', label: 'متن خبر', type: 'textarea', full: true },
  { name: 'featured', label: 'خبر ویژه', type: 'checkbox' },
  { name: 'is_active', label: 'نمایش در اپ', type: 'checkbox', default: true },
];

function editNews(item) {
  openFormModal({
    title: item ? 'ویرایش خبر' : 'خبر جدید',
    fields: NEWS_FIELDS,
    values: item || {},
    onSubmit: async (data) => {
      if (item) await api(`/admin/news/${item.id}`, { method: 'PATCH', body: JSON.stringify(data) });
      else await api('/admin/news', { method: 'POST', body: JSON.stringify(data) });
      toast(item ? 'خبر ویرایش شد.' : 'خبر اضافه شد.');
      await renderNews();
    },
  });
}

/* --------------------------------------------------------------- sources */
async function renderSources() {
  loadingPage();
  const result = await api('/admin/sources');
  const sources = result.items || [];
  $('#page').innerHTML = `
    <div class="panel">
      <div class="toolbar"><div><h3 style="margin:0">منابع خبری</h3><p class="muted" style="margin:0;font-size:11px">دامنه‌های مجاز برای جمع‌آوری خودکار اخبار</p></div><span style="flex:1"></span><button class="btn btn-primary" id="source-new">+ منبع جدید</button></div>
      <div class="panel-body"><div class="source-list" id="sources-list"></div></div>
    </div>`;
  $('#sources-list').innerHTML = sources.map((source) => `
    <div class="source-row"><div><div class="cell-title">${esc(source.name)}</div><div class="cell-sub" dir="ltr">${esc(source.domain)}</div></div><div style="display:flex;align-items:center;gap:8px">${activeBadge(source.is_active)}<button class="btn btn-ghost btn-sm" data-edit="${source.id}">ویرایش</button><button class="btn btn-danger btn-sm" data-delete="${source.id}">حذف</button></div></div>`).join('') || '<div class="empty">منبعی ثبت نشده است.</div>';
  $('#source-new').addEventListener('click', () => editSource(null));
  $$('[data-edit]', $('#sources-list')).forEach((button) => button.addEventListener('click', () => editSource(sources.find((source) => source.id === button.dataset.edit))));
  $$('[data-delete]', $('#sources-list')).forEach((button) => button.addEventListener('click', async () => {
    if (!confirm('این منبع حذف شود؟')) return;
    try { await api(`/admin/sources/${button.dataset.delete}`, { method: 'DELETE' }); toast('منبع حذف شد.'); await renderSources(); } catch (error) { toast(error.message, 'error'); }
  }));
}

const SOURCE_FIELDS = [
  { name: 'name', label: 'نام منبع', required: true },
  { name: 'domain', label: 'دامنه (مثال: example.ir)', required: true, dir: 'ltr' },
  { name: 'is_active', label: 'فعال', type: 'checkbox', default: true },
];

function editSource(source) {
  openFormModal({
    title: source ? 'ویرایش منبع' : 'منبع خبری جدید',
    fields: SOURCE_FIELDS,
    values: source || {},
    onSubmit: async (data) => {
      if (source) await api(`/admin/sources/${source.id}`, { method: 'PATCH', body: JSON.stringify(data) });
      else await api('/admin/sources', { method: 'POST', body: JSON.stringify(data) });
      toast(source ? 'منبع ویرایش شد.' : 'منبع اضافه شد.');
      await renderSources();
    },
  });
}

/* ---------------------------------------------------------------- delete */
async function deleteEntity(kind, id) {
  const labels = { job: 'فرصت شغلی', course: 'دوره', article: 'مقاله', news: 'خبر' };
  if (!confirm(`${labels[kind] || 'آیتم'} حذف/غیرفعال شود؟`)) return;
  const paths = { job: 'jobs', course: 'courses', article: 'articles', news: 'news' };
  try {
    await api(`/admin/${paths[kind] || kind}/${id}`, { method: 'DELETE' });
    toast('با موفقیت حذف شد.');
    if (kind === 'job') await renderJobs();
    if (kind === 'course') await renderCoursesTab();
    if (kind === 'article') await renderArticlesTab();
    if (kind === 'news') await renderNews();
  } catch (error) { toast(error.message, 'error'); }
}

/* ----------------------------------------------------------------- modal */
function closeModal() {
  $('#modal-root').classList.add('hidden');
  $('#modal-body').innerHTML = '';
  $('#modal-form').onsubmit = null;
}

function fieldInput(field, value) {
  const full = field.full ? ' full' : '';
  const dir = field.dir ? ` dir="${field.dir}"` : '';
  if (field.type === 'checkbox') {
    return `<div class="form-field check${full}"><input type="checkbox" name="${field.name}" id="f-${field.name}" ${value ? 'checked' : ''} /><label for="f-${field.name}">${esc(field.label)}</label></div>`;
  }
  if (field.type === 'textarea') {
    const text = Array.isArray(value) ? value.join('\n') : (value ?? '');
    return `<div class="form-field${full}"><label for="f-${field.name}">${esc(field.label)}</label><textarea id="f-${field.name}" name="${field.name}"${dir}>${esc(text)}</textarea></div>`;
  }
  if (field.type === 'select') {
    return `<div class="form-field${full}"><label for="f-${field.name}">${esc(field.label)}</label><select id="f-${field.name}" name="${field.name}">${(field.options || []).map(([val, label]) => `<option value="${esc(val)}" ${String(value) === String(val) ? 'selected' : ''}>${esc(label)}</option>`).join('')}</select></div>`;
  }
  const type = field.type === 'number' ? 'number' : field.type === 'url' ? 'url' : 'text';
  const step = field.step ? ` step="${field.step}"` : '';
  return `<div class="form-field${full}"><label for="f-${field.name}">${esc(field.label)}</label><input id="f-${field.name}" name="${field.name}" type="${type}"${step}${dir} value="${esc(value ?? '')}" ${field.required ? 'required' : ''} /></div>`;
}

function openFormModal({ title, fields, values = {}, submitLabel = 'ذخیره', onSubmit }) {
  $('#modal-title').textContent = title;
  $('#modal-submit').textContent = submitLabel;
  $('#modal-body').innerHTML = `<div class="form-grid">${fields.map((field) => fieldInput(field, values[field.name] ?? field.default ?? (field.type === 'checkbox' ? false : ''))).join('')}</div>`;
  $('#modal-root').classList.remove('hidden');
  $('#modal-form').onsubmit = async (event) => {
    event.preventDefault();
    const form = event.target;
    const data = {};
    fields.forEach((field) => {
      const input = form.elements[field.name];
      if (!input) return;
      if (field.type === 'checkbox') data[field.name] = input.checked;
      else if (field.type === 'number') data[field.name] = input.value === '' ? 0 : Number(input.value);
      else if (field.list) data[field.name] = String(input.value || '').split('\n').map((line) => line.trim()).filter(Boolean);
      else data[field.name] = String(input.value || '').trim();
    });
    const button = $('#modal-submit');
    button.disabled = true;
    const original = button.textContent;
    button.textContent = 'در حال ذخیره...';
    try {
      await onSubmit(data);
      closeModal();
    } catch (error) {
      toast(error.message, 'error');
    } finally {
      button.disabled = false;
      button.textContent = original;
    }
  };
}

document.addEventListener('DOMContentLoaded', boot);
