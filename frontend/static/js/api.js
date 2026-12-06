/* ============================================================
   api.js — единственное место, где живут сетевые вызовы.
   На неделе 1 USE_MOCK = true → тонкая обёртка над window.MOCK.
   Когда бэкенд готов: USE_MOCK = false, и работают методы fetch.
   Форматы — черновик docs/frontend-plan.md, раздел 8.
   ============================================================ */

window.Api = (function () {
  const CFG = window.APP_CONFIG || {};
  const API_BASE = CFG.API_BASE || '/api';
  const USE_MOCK = CFG.USE_MOCK !== false;

  async function request(method, path, body) {
    const res = await fetch(API_BASE + path, {
      method: method,
      headers: body ? { 'Content-Type': 'application/json' } : undefined,
      body: body ? JSON.stringify(body) : undefined
    });

    let data = null;
    try { data = await res.json(); } catch (e) { /* пустой ответ */ }

    if (!res.ok) {
      const err = new Error((data && data.error) || ('HTTP ' + res.status));
      err.status = res.status;
      err.data = data;
      throw err;
    }
    return data;
  }

  return {
    /* --- Киоск (студент) --- */
    listTeachers: function (params) {
      if (USE_MOCK) return window.MOCK.getTeachers();
      const q = new URLSearchParams(params || {}).toString();
      return request('GET', '/teachers' + (q ? '?' + q : ''));
    },

    listSlots: function (teacherId) {
      if (USE_MOCK) return window.MOCK.getSlots(teacherId);
      return request('GET', '/teachers/' + teacherId + '/slots');
    },

    book: function (payload) {
      if (USE_MOCK) return window.MOCK.book(payload);
      return request('POST', '/bookings', payload);
    },

    /* --- Кабинет преподавателя --- */
    login: function (username, password) {
      if (USE_MOCK) return Promise.resolve({ token: 'mock', full_name: 'Преподаватель' });
      return request('POST', '/auth/login', { username: username, password: password });
    },

    listConsultations: function () {
      if (USE_MOCK) return window.MOCK.getConsultations();
      return request('GET', '/me/consultations');
    },

    createConsultation: function (payload) {
      if (USE_MOCK) return window.MOCK.createConsultation(payload);
      return request('POST', '/consultations', payload);
    }
  };
})();
