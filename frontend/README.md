# frontend/ — киоск студента и кабинет преподавателя

## Как запустить локально

Нужен Python 3.11+. Есть готовые скрипты в `scripts/`:

```powershell
cd frontend

# первый раз на новом устройстве: .venv + зависимости
scripts\setup.cmd

# каждый запуск: сервер + браузер на киоске
scripts\run.cmd

# проверка, что всё отвечает 200
scripts\check.cmd
```

`.cmd`-обёртки вызывают PowerShell с `-ExecutionPolicy Bypass`, поэтому работают
даже когда запуск `.ps1` запрещён политикой. Те же действия можно запускать и
вручную:

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe -m uvicorn app:app --reload
```

На Linux/macOS запуск — теми же командами `pip`/`uvicorn` из `.venv`
(`source .venv/bin/activate` или `.venv/bin/python -m uvicorn app:app --reload`).

Открыть в браузере:

- киоск студента — http://127.0.0.1:8000/
- кабинет преподавателя — http://127.0.0.1:8000/teachers

Остановить сервер — `Ctrl+C`.

Если порт 8000 занят, запустите на другом:

```powershell
.\.venv\Scripts\python.exe -m uvicorn app:app --reload --port 8001
```

и откройте `http://127.0.0.1:8001/`.

## Что где лежит

```text
frontend/
├── docs/                 # план фронтенда (frontend-plan.md)
├── templates/            # HTML-шаблоны Jinja2
│   ├── base.html         # общий скелет: <head>, шапка, блоки title/head/body/scripts
│   ├── index.html        # "/" — киоск студента (будка)
│   └── teachers.html     # "/teachers" — кабинет преподавателя
├── static/               # отдаётся браузеру как есть, кэшируется Chromium
│   ├── css/
│   │   ├── tokens.css    # палитра ИРНИТУ, шрифты, отступы
│   │   ├── base.css      # reset, кнопки, поля, шапка
│   │   ├── kiosk.css     # стили киоска
│   │   └── teachers.css  # стили кабинета (светлая тема)
│   ├── js/
│   │   ├── config.js     # API_BASE, VOICE_API, USE_MOCK
│   │   ├── api.js        # единственное место с fetch
│   │   ├── mock.js       # тестовые данные, пока бэкенда нет
│   │   ├── kiosk.js      # логика киоска
│   │   └── teachers.js   # логика кабинета
│   ├── img/              # логотипы, sprite.svg
│   └── fonts/            # локальные .woff2 (офлайн)
├── scripts/              # setup/run/check (.cmd + .ps1)
├── app.py                # отладочный сервер (заглушка бэкенда)
└── requirements.txt
```

## Принципы

- **Разметка — в `templates/`**, стили и скрипты — отдельными файлами в `static/`.
  Это требование ТЗ: не держать HTML многострочной строкой в `.py`.
- **Один слой API.** Все запросы к серверу — через `static/js/api.js`. Когда
  Саков пришлёт реальные эндпоинты, правится только этот файл.
- **Работаем без бэкенда.** `mock.js` повторяет методы API на локальных данных,
  переключается флагом `USE_MOCK` в `config.js`.
- **Стиль:** ретро-будка сохраняется, но палитра — синяя/голубая (ИРНИТУ).
  Кабинет преподавателя — та же гамма в обычном, читаемом оформлении.

## Что пока не трогаем

- `kiosk/index.html` — текущая рабочая страница, остаётся как резервная.
- Бэкенд, SQLite, Vosk, LLM2 — не зона фронтенда, только вызовы.
