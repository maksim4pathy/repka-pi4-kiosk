/* ============================================================
   teachers.js — логика кабинета преподавателя.
   Неделя 1: вход — визуальная заглушка, данные из mock.js.
   Неделя 2: реальный Api.login() и токен в localStorage.
   ============================================================ */

(function () {
  'use strict';

  const TOKEN_KEY = 'lk_token';

  function $(id) {
    return document.getElementById(id);
  }

  function show(el) { if (el) el.classList.remove('hidden'); }
  function hide(el) { if (el) el.classList.add('hidden'); }

  function dateLabel(isoDate) {
    if (!isoDate) return '—';
    const d = new Date(isoDate + 'T00:00:00');
    const months = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
                    'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
    return d.getDate() + ' ' + months[d.getMonth()];
  }

  /* ---------- Вход (заглушка) ---------- */
  window.handleLogin = async function (event) {
    if (event) event.preventDefault();
    const username = $('login-username').value.trim();
    const password = $('login-password').value.trim();
    const errBox = $('login-error');

    if (!username || !password) {
      if (errBox) errBox.textContent = 'Введите логин и пароль.';
      show(errBox);
      return;
    }

    try {
      const res = await window.Api.login(username, password);
      localStorage.setItem(TOKEN_KEY, res.token || 'mock');
      hide(errBox);
      enterCabinet(res.full_name || username);
    } catch (e) {
      if (errBox) errBox.textContent = 'Неверный логин или пароль.';
      show(errBox);
    }
  };

  window.logout = function () {
    localStorage.removeItem(TOKEN_KEY);
    hide($('cabinet'));
    hide($('logout-btn'));
    show($('login-section'));
    $('header-user-name').textContent = '';
    hide($('site-user'));
    $('login-password').value = '';
  };

  function enterCabinet(name) {
    hide($('login-section'));
    show($('cabinet'));
    show($('site-user'));
    show($('logout-btn'));
    $('header-user-name').textContent = name;
    loadConsultations();
  }

  /* ---------- Список консультаций ---------- */
  async function loadConsultations() {
    const box = $('consultations-list');
    if (!box) return;
    try {
      const list = await window.Api.listConsultations();
      renderConsultations(list);
    } catch (e) {
      box.innerHTML = '<div class="lk-alert lk-alert--error">Не удалось загрузить консультации.</div>';
    }
  }

  function renderConsultations(list) {
    const box = $('consultations-list');
    if (!box) return;
    if (!list || !list.length) {
      box.innerHTML = '<p class="consultation__empty">Консультаций пока нет. Откройте время выше.</p>';
      return;
    }

    box.innerHTML = list.map(function (c) {
      const full = c.booked >= c.capacity;
      const counterClass = full ? ' is-full' : '';
      const studentsHtml = (c.students && c.students.length)
        ? '<table class="students-table">' +
            '<caption>Записавшиеся студенты</caption>' +
            '<thead><tr><th>ФИО</th><th>Группа</th><th>Тема</th></tr></thead>' +
            '<tbody>' +
              c.students.map(function (s) {
                return '<tr><td>' + s.full_name + '</td><td>' + s.group + '</td><td>' + s.topic + '</td></tr>';
              }).join('') +
            '</tbody>' +
          '</table>'
        : '<p class="consultation__empty">Пока никто не записался.</p>';

      return (
        '<details class="consultation"' + (full ? '' : ' open') + '>' +
          '<summary class="consultation__summary">' +
            '<span class="consultation__when">' + c.dateLabel + ', ' + c.time + '</span>' +
            '<span class="consultation__meta">' +
              '<span>Ауд. ' + c.room + '</span>' +
              '<span class="consultation__counter' + counterClass + '">' +
                'Занято ' + c.booked + ' из ' + c.capacity +
              '</span>' +
            '</span>' +
          '</summary>' +
          '<div class="consultation__body">' + studentsHtml + '</div>' +
        '</details>'
      );
    }).join('');
  }

  /* ---------- Создание консультации ---------- */
  window.handleCreateConsultation = async function () {
    const date = $('consultation-date').value;
    const time = $('consultation-time').value;
    const room = $('consultation-room').value.trim();
    const capacity = $('consultation-capacity').value;
    const alertBox = $('create-alert');

    if (!date || !time || !room || !capacity) {
      if (alertBox) {
        alertBox.className = 'lk-alert lk-alert--error';
        alertBox.textContent = 'Заполните дату, время, аудиторию и количество мест.';
        show(alertBox);
      }
      return;
    }

    try {
      await window.Api.createConsultation({
        date: date,
        time: time,
        room: room,
        capacity: Number(capacity)
      });
      if (alertBox) {
        alertBox.className = 'lk-alert lk-alert--ok';
        alertBox.textContent = 'Время открыто: ' + dateLabel(date) + ', ' + time + ', ауд. ' + room + '.';
        show(alertBox);
      }
      $('consultation-room').value = '';
      loadConsultations();
    } catch (e) {
      if (alertBox) {
        alertBox.className = 'lk-alert lk-alert--error';
        alertBox.textContent = 'Не удалось открыть время. Проверьте данные и связь.';
        show(alertBox);
      }
    }
  };

  /* ---------- Старт ---------- */
  document.addEventListener('DOMContentLoaded', function () {
    const token = localStorage.getItem(TOKEN_KEY);
    if (token) {
      /* Неделя 1: токен-заглушка просто открывает кабинет. */
      enterCabinet('Преподаватель');
    } else {
      show($('login-section'));
    }
  });
})();
