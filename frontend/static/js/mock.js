/* ============================================================
   mock.js — временные данные, пока бэкенд не готов.
   Повторяет ответы будущего FastAPI. Заменяется реальным fetch,
   когда участник 2 отдаст API (правится только api.js).
   ============================================================ */

window.MOCK = (function () {
  /* Преподаватели и расписание — перенос из kiosk/index.html */
  const teachers = [
    {
      id: 1,
      lineNumber: '№104',
      name: 'Аношко Алексей Федорович',
      initials: 'АА',
      institute: 'ИИТиАД',
      role: 'доцент',
      room: 'В-208',
      schedule: [
        {
          dayLabel: 'Сегодня',
          slots: [
            { id: 'a1', time: '14:00', booked: true },
            { id: 'a2', time: '14:30', booked: false },
            { id: 'a3', time: '15:00', booked: false },
            { id: 'a4', time: '15:30', booked: false }
          ]
        },
        {
          dayLabel: 'Завтра',
          slots: [
            { id: 'a5', time: '11:30', booked: false },
            { id: 'a6', time: '12:00', booked: true },
            { id: 'a7', time: '12:30', booked: false }
          ]
        },
        {
          dayLabel: 'Пятница',
          slots: [
            { id: 'a8', time: '16:00', booked: false },
            { id: 'a9', time: '16:30', booked: false }
          ]
        }
      ]
    },
    {
      id: 2,
      lineNumber: '№208',
      name: 'Бучнев Олег Сергеевич',
      initials: 'БО',
      institute: 'ИИТиАД',
      role: 'ст. преподаватель',
      room: 'В-312',
      schedule: [
        {
          dayLabel: 'Сегодня',
          slots: [
            { id: 'b1', time: '13:30', booked: false },
            { id: 'b2', time: '14:00', booked: false },
            { id: 'b3', time: '14:30', booked: true }
          ]
        },
        {
          dayLabel: 'Четверг',
          slots: [
            { id: 'b4', time: '10:00', booked: false },
            { id: 'b5', time: '10:30', booked: false },
            { id: 'b6', time: '11:00', booked: false }
          ]
        }
      ]
    },
    {
      id: 3,
      lineNumber: '№312',
      name: 'Власов Валерий Георгиевич',
      initials: 'ВВ',
      institute: 'ИАМиТ',
      role: 'профессор',
      room: 'В-105',
      schedule: [
        {
          dayLabel: 'Сегодня',
          slots: [
            { id: 'v1', time: '15:30', booked: true },
            { id: 'v2', time: '16:00', booked: false },
            { id: 'v3', time: '16:30', booked: false }
          ]
        },
        {
          dayLabel: 'Пятница',
          slots: [
            { id: 'v4', time: '13:00', booked: false },
            { id: 'v5', time: '13:30', booked: false },
            { id: 'v6', time: '14:00', booked: false }
          ]
        }
      ]
    },
    {
      id: 4,
      lineNumber: '№415',
      name: 'Дмитриева Лариса Юрьевна',
      initials: 'ДЛ',
      institute: 'ИИТиАД',
      role: 'доцент',
      room: 'В-214',
      schedule: [
        {
          dayLabel: 'Завтра',
          slots: [
            { id: 'd1', time: '12:00', booked: false },
            { id: 'd2', time: '12:30', booked: false },
            { id: 'd3', time: '13:00', booked: true }
          ]
        },
        {
          dayLabel: 'Четверг',
          slots: [
            { id: 'd4', time: '14:00', booked: false },
            { id: 'd5', time: '14:30', booked: false },
            { id: 'd6', time: '15:00', booked: false }
          ]
        }
      ]
    }
  ];

  /* Консультации преподавателя — из черновика teachers.html */
  const consultations = [
    {
      id: 1,
      dateLabel: '10 декабря',
      time: '14:00',
      datetime: '2026-12-10T14:00',
      room: 'В-305',
      capacity: 5,
      booked: 2,
      students: [
        { full_name: 'Мария Иванова', group: 'ЭВМб-24-1', topic: 'Настройка DHCP' },
        { full_name: 'Алексей Петров', group: 'ЭВМб-24-2', topic: 'Маршрутизация OSPF' }
      ]
    },
    {
      id: 2,
      dateLabel: '11 декабря',
      time: '12:00',
      datetime: '2026-12-11T12:00',
      room: 'В-410',
      capacity: 4,
      booked: 0,
      students: []
    }
  ];

  /* Простейший «сеть»-латентный вызов, чтобы UI умел ждать */
  function respond(data, ms) {
    return new Promise(function (resolve) {
      setTimeout(function () { resolve(data); }, ms || 120);
    });
  }

  return {
    teachers: teachers,
    consultations: consultations,

    getTeachers: function () {
      return respond(teachers.slice());
    },

    getSlots: function (teacherId) {
      const t = teachers.find(function (x) { return x.id === teacherId; });
      return respond(t ? t.schedule : []);
    },

    getConsultations: function () {
      return respond(consultations.slice());
    },

    createConsultation: function (payload) {
      const nextId = consultations.length + 1;
      const item = {
        id: nextId,
        dateLabel: payload.date || '—',
        time: payload.time || '—',
        datetime: (payload.date || '') + 'T' + (payload.time || ''),
        room: payload.room || '—',
        capacity: Number(payload.capacity) || 0,
        booked: 0,
        students: []
      };
      consultations.push(item);
      return respond(item, 200);
    },

    book: function (payload) {
      /* Мок-бронь: ставим booked у слота, если нашли */
      const t = teachers.find(function (x) { return x.id === payload.teacher_id; });
      if (t) {
        t.schedule.some(function (day) {
          const slot = day.slots.find(function (s) { return s.id === payload.slot_id; });
          if (slot) {
            if (slot.booked) {
              return true;
            }
            slot.booked = true;
            return false;
          }
          return false;
        });
      }
      return respond({
        id: Date.now(),
        number: 'Т-' + String(Math.floor(Math.random() * 9000) + 1000),
        teacher: t ? t.name : '—',
        slot: payload
      }, 250);
    }
  };
})();
