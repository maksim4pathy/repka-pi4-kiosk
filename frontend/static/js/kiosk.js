/* ============================================================
   kiosk.js — логика страницы студента (киоск).
   Неделя 1: переключение экранов, фильтры, слоты, мок-бронь.
   Неделя 2: confirmBooking() заменим на реальный Api.book().
   ============================================================ */

(function () {
  'use strict';

  /* ---------- Состояние ---------- */
  let teachers = [];
  let activeTeacher = null;
  let activeDayIndex = 0;
  let selectedSlotId = null;
  let filterInst = 'ALL';
  let filterLetter = 'ALL';
  let returnTimer = null;

  const SCREENS = ['screen-start', 'screen-teachers', 'screen-booking', 'screen-success'];

  /* ---------- Служебное ---------- */
  function $(id) {
    return document.getElementById(id);
  }

  function initialsOf(name) {
    const parts = (name || '').trim().split(/\s+/);
    const first = parts[1] ? parts[1][0] : (parts[0] ? parts[0][0] : '');
    const second = parts[0] ? parts[0][0] : '';
    return (second + first).toUpperCase();
  }

  /* ---------- Часы в шапке ---------- */
  const MONTHS = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
                  'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
  const WEEKDAYS = ['вс', 'пн', 'вт', 'ср', 'чт', 'пт', 'сб'];

  function updateClock() {
    const now = new Date();
    const hh = String(now.getHours()).padStart(2, '0');
    const mm = String(now.getMinutes()).padStart(2, '0');
    const timeEl = $('header-clock');
    const dateEl = $('header-date');
    if (timeEl) timeEl.textContent = hh + ':' + mm;
    if (dateEl) {
      dateEl.textContent = WEEKDAYS[now.getDay()] + ', ' + now.getDate() + ' ' + MONTHS[now.getMonth()];
    }
  }

  /* ---------- Навигация по экранам ---------- */
  window.navigateTo = function (screenId) {
    SCREENS.forEach(function (id) {
      const el = $(id);
      if (!el) return;
      el.classList.toggle('hidden', id !== screenId);
      if (id === screenId) {
        el.classList.remove('screen-fade');
        void el.offsetWidth; /* перезапуск анимации */
        el.classList.add('screen-fade');
      }
    });
    if (screenId === 'screen-teachers') renderTeacherCards();
  };

  /* ---------- Список преподавателей ---------- */
  function getLetters() {
    const set = {};
    teachers.forEach(function (t) {
      set[t.name.trim()[0].toUpperCase()] = true;
    });
    return Object.keys(set).sort();
  }

  function getInstitutes() {
    const set = {};
    teachers.forEach(function (t) { if (t.institute) set[t.institute] = true; });
    return Object.keys(set).sort();
  }

  function renderFilters() {
    const box = $('teacher-filters');
    if (!box) return;

    let html = '';
    html += '<button type="button" class="chip ' + (filterInst === 'ALL' ? 'is-active' : '') +
            '" onclick="setInstitute(\'ALL\')">Все институты</button>';
    getInstitutes().forEach(function (inst) {
      html += '<button type="button" class="chip ' + (filterInst === inst ? 'is-active' : '') +
              '" onclick="setInstitute(\'' + inst + '\')">' + inst + '</button>';
    });
    box.innerHTML = html;

    const letterBar = document.createElement('div');
    letterBar.className = 'filters';
    letterBar.style.marginTop = '8px';
    let lh = '<button type="button" class="chip ' + (filterLetter === 'ALL' ? 'is-active' : '') +
             '" onclick="setLetter(\'ALL\')">Все буквы</button>';
    getLetters().forEach(function (l) {
      lh += '<button type="button" class="chip ' + (filterLetter === l ? 'is-active' : '') +
            '" onclick="setLetter(\'' + l + '\')">' + l + '</button>';
    });
    letterBar.innerHTML = lh;
    box.appendChild(letterBar);
  }

  window.setInstitute = function (inst) {
    filterInst = inst;
    renderFilters();
    renderTeacherCards();
  };

  window.setLetter = function (letter) {
    filterLetter = letter;
    renderFilters();
    renderTeacherCards();
  };

  function countFreeSlots(teacher) {
    let n = 0;
    (teacher.schedule || []).forEach(function (day) {
      day.slots.forEach(function (s) { if (!s.booked) n++; });
    });
    return n;
  }

  function getNextFreeSlotLabel(teacher) {
    for (let i = 0; i < (teacher.schedule || []).length; i++) {
      const day = teacher.schedule[i];
      for (let j = 0; j < day.slots.length; j++) {
        if (!day.slots[j].booked) {
          return day.dayLabel + ', ' + day.slots[j].time;
        }
      }
    }
    return 'Нет свободных часов';
  }

  window.renderTeacherCards = function () {
    const listEl = $('teachers-list');
    const emptyEl = $('teachers-empty');
    if (!listEl) return;

    const q = ($('search-teacher-input') && $('search-teacher-input').value || '').trim().toLowerCase();

    const filtered = teachers.filter(function (t) {
      if (filterInst !== 'ALL' && t.institute !== filterInst) return false;
      if (filterLetter !== 'ALL' && t.name.trim()[0].toUpperCase() !== filterLetter) return false;
      if (q && t.name.toLowerCase().indexOf(q) === -1) return false;
      return true;
    });

    if (!filtered.length) {
      listEl.innerHTML = '';
      emptyEl.classList.remove('hidden');
      return;
    }
    emptyEl.classList.add('hidden');

    listEl.innerHTML = filtered.map(function (t) {
      const free = countFreeSlots(t);
      const freeClass = free === 0 ? 'is-none' : '';
      return (
        '<button type="button" class="teacher-card" onclick="openTeacherBooking(' + t.id + ')">' +
          '<div class="teacher-card__top">' +
            '<span class="teacher-card__initials">' + (t.initials || initialsOf(t.name)) + '</span>' +
            '<div>' +
              '<div class="teacher-card__name">' + t.name + '</div>' +
              '<div class="teacher-card__meta">' + t.institute + ' · ' + t.role + '</div>' +
            '</div>' +
          '</div>' +
          '<div class="teacher-card__bottom">' +
            '<span>Ауд. ' + t.room + '</span>' +
            '<span class="teacher-card__free ' + freeClass + '">' +
              (free === 0 ? 'мест нет' : 'свободно: ' + free) +
            '</span>' +
          '</div>' +
        '</button>'
      );
    }).join('');
  };

  /* ---------- Бронь: карточка преподавателя, дни, слоты ---------- */
  window.openTeacherBooking = function (teacherId) {
    activeTeacher = teachers.find(function (t) { return t.id === teacherId; }) || teachers[0];
    activeDayIndex = 0;
    selectedSlotId = null;

    if (!activeTeacher) return;

    $('booking-line').textContent = 'ЛИНИЯ ' + activeTeacher.lineNumber;
    $('booking-inst').textContent = activeTeacher.institute;
    $('booking-name').textContent = activeTeacher.name;
    $('booking-room').textContent = 'Корпус «В», ауд. ' + activeTeacher.room;
    $('booking-role').textContent = '• ' + activeTeacher.role;

    $('form-error').classList.add('hidden');
    updateStatus();
    renderDayTabs();
    renderSlots();
    navigateTo('screen-booking');
  };

  function renderDayTabs() {
    const box = $('day-tabs');
    if (!box || !activeTeacher) return;
    box.innerHTML = activeTeacher.schedule.map(function (day, idx) {
      return '<button type="button" class="day-tab ' + (idx === activeDayIndex ? 'is-active' : '') +
             '" onclick="selectDayTab(' + idx + ')">' + day.dayLabel + '</button>';
    }).join('');
  }

  window.selectDayTab = function (index) {
    activeDayIndex = index;
    selectedSlotId = null;
    updateStatus();
    renderDayTabs();
    renderSlots();
  };

  function renderSlots() {
    const box = $('slots-grid');
    if (!box || !activeTeacher) return;
    const day = activeTeacher.schedule[activeDayIndex];
    if (!day) { box.innerHTML = ''; return; }

    box.innerHTML = day.slots.map(function (slot) {
      const selected = slot.id === selectedSlotId;
      if (slot.booked) {
        return '<div class="slot is-booked">' +
                 '<div class="slot__top">' +
                   '<span class="slot__lamp"></span>' +
                   '<span class="slot__status">занято</span>' +
                 '</div>' +
                 '<span class="slot__time">' + slot.time + '</span>' +
               '</div>';
      }
      return '<button type="button" class="slot is-free' + (selected ? ' is-selected' : '') +
             '" onclick="selectSlot(\'' + slot.id + '\')">' +
               '<div class="slot__top">' +
                 '<span class="slot__lamp"></span>' +
                 '<span class="slot__status">' + (selected ? 'выбрано' : 'свободно') + '</span>' +
               '</div>' +
               '<span class="slot__time">' + slot.time + '</span>' +
             '</button>';
    }).join('');
  }

  window.selectSlot = function (slotId) {
    selectedSlotId = slotId;
    $('form-error').classList.add('hidden');
    updateStatus();
    renderSlots();
  };

  function updateStatus() {
    const el = $('connection-status');
    if (!el) return;
    if (!selectedSlotId || !activeTeacher) {
      el.textContent = 'Ожидание выбора времени…';
      el.classList.remove('is-ok');
      return;
    }
    const day = activeTeacher.schedule[activeDayIndex];
    const slot = day && day.slots.find(function (s) { return s.id === selectedSlotId; });
    if (slot) {
      el.textContent = 'Выбрано: ' + day.dayLabel + ', ' + slot.time;
      el.classList.add('is-ok');
    }
  }

  /* ---------- Отправка брони ---------- */
  function showError(text) {
    const box = $('form-error');
    const msg = $('form-error-message');
    if (msg) msg.textContent = text;
    if (box) box.classList.remove('hidden');
  }

  window.confirmBooking = async function (event) {
    if (event) event.preventDefault();

    const fio = $('input-student-fio').value.trim();
    const group = $('input-student-group').value.trim();
    const topic = $('input-student-topic').value.trim();

    if (!selectedSlotId) return showError('Выберите свободное время слева');
    if (!fio) return showError('Укажите ваше ФИО');
    if (!group) return showError('Укажите шифр группы, например: ЭВМб-24-1');
    if (!topic) return showError('Напишите тему вопроса');

    const day = activeTeacher.schedule[activeDayIndex];
    const slot = day.slots.find(function (s) { return s.id === selectedSlotId; });
    if (!slot) return showError('Время не найдено, обновите список');

    const btn = event && event.target.querySelector('button[type="submit"]');
    if (btn) btn.disabled = true;

    try {
      /* Неделя 2: на реальном API здесь вернётся талон или 409 (место занято). */
      const result = await window.Api.book({
        teacher_id: activeTeacher.id,
        slot_id: selectedSlotId,
        student: { full_name: fio, group: group, topic: topic }
      });

      $('summary-teacher').textContent = activeTeacher.name;
      $('summary-room').textContent = 'Корпус «В», ауд. ' + activeTeacher.room;
      $('summary-datetime').textContent = day.dayLabel + ', ' + slot.time;
      $('summary-student').textContent = fio;
      $('summary-group').textContent = group;
      $('summary-topic').textContent = topic;

      navigateTo('screen-success');
      startCountdown();
    } catch (err) {
      if (err && err.status === 409) {
        renderSlots();
        showError('Это время уже заняли. Выберите другое.');
      } else {
        showError('Подтверждение не получено. Проверьте связь и попробуйте снова.');
      }
      if (btn) btn.disabled = false;
    }
  };

  function startCountdown() {
    clearInterval(returnTimer);
    let seconds = (window.APP_CONFIG && window.APP_CONFIG.SUCCESS_COUNTDOWN) || 10;
    const secEl = $('auto-return-seconds');
    if (secEl) secEl.textContent = seconds;

    returnTimer = setInterval(function () {
      seconds--;
      if (secEl) secEl.textContent = Math.max(seconds, 0);
      if (seconds <= 0) {
        clearInterval(returnTimer);
        resetTerminal();
      }
    }, 1000);
  }

  function resetTerminal() {
    clearInterval(returnTimer);
    ['input-student-fio', 'input-student-group', 'input-student-topic'].forEach(function (id) {
      const el = $(id);
      if (el) el.value = '';
    });
    if ($('search-teacher-input')) $('search-teacher-input').value = '';
    filterInst = 'ALL';
    filterLetter = 'ALL';
    selectedSlotId = null;
    renderFilters();
    navigateTo('screen-start');
  }

  /* ---------- Голос (заглушка на неделе 1) ---------- */
  window.startVoiceAssistant = function () {
    /* Неделя 2: вызов Vosk через VOICE_API. Пока честно сообщаем. */
    showError('Голосовой ввод подключается на 2-й неделе вместе с API Vosk.');
    if ($('form-error')) $('form-error').classList.remove('hidden');
  };

  /* ---------- Старт ---------- */
  async function init() {
    updateClock();
    setInterval(updateClock, 15000);

    try {
      teachers = await window.Api.listTeachers();
    } catch (e) {
      teachers = [];
      showError('Не удалось загрузить список преподавателей.');
    }

    renderFilters();
    renderTeacherCards();
    navigateTo('screen-start');
  }

  document.addEventListener('DOMContentLoaded', init);
})();
