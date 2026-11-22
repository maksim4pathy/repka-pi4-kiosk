# Changelog

Формат — [Keep a Changelog](https://keepachangelog.com/ru/1.1.0/), версии — [SemVer](https://semver.org/lang/ru/).

## [1.3.3] — 2026-11-22

### Added

- `docs/vocabulary.md`: runtime-грамматика Vosk, свои списки имён/групп, нечёткое сопоставление и требования к пересборке модели.

## [1.3.2] — 2026-11-22

### Added

- `docs/cheatsheet.md`: команды диагностики киоска, экрана, PipeWire/ALSA, HDMI, сетевой маршрутизации и Vosk; карта каталогов и оценка памяти для больших моделей.

## [1.3.1] — 2026-11-22

### Fixed

- Vosk по умолчанию использовал `plughw:0,0`; встроенный `ac200audio` не поддерживает 16 кГц/моно. Теперь установщик и сервис выбирают USB-микрофон `plughw:CARD=Microphone,DEV=0`, если он есть.
- На фактической плате проверены запись с USB-микрофона и ответ `POST /listen` (200).

## [1.3.0] — 2026-11-22

### Added

- Локальный HTTP-сервис Vosk `voice/vosk_listener.py` (запись через `arecord`, русская модель, CORS для `file://`).
- `voice/vosk-listener.service` и установщик `scripts/install-vosk.sh`.
- Голосовой ввод на странице: поиск преподавателя по фамилии, последовательное заполнение ФИО/группы/темы, кнопки «Голос» у полей и диалог распознавания.
- Документация `docs/voice-vosk.md`, тесты HTTP-сервиса без Vosk.
- CI-проверка Python-кода и тестов.

## [1.2.0] — 2026-11-22

### Fixed

- Chromium мог открыться не на весь экран: теперь `kiosk-client.sh` определяет размер X-экрана через `xrandr` и передаёт `--window-size`/`--window-position`, а также `--force-device-scale-factor=1`.
- Добавлена диагностика `scripts/display-info.sh` для проверки разрешения Xorg и геометрии окна.

## [1.1.0] — 2026-11-22

### Added

- Самодостаточная страница `kiosk/index.html` со встроенным статическим CSS вместо Tailwind CDN.
- SVG-спрайт вместо внешних иконок Phosphor; системные шрифты вместо Google Fonts.
- Автоматический масштаб интерфейса под 720p/1080p/4K.
- Установщик копирует страницу в `/usr/share/kiosk/` и переключает старый URL на неё.

### Changed

- Убраны лишние бесконечные анимации и фильтры `drop-shadow`, поиск перерисовывается через `requestAnimationFrame`.
- Обновлён `kiosk/url.example` — по умолчанию локальная страница.

## [1.0.0] — 2026-11-17

### Added

- Документация по переносу ALT Linux на eMMC Repka Pi 4 и использования в виде терминала для записи на консультации: разметка, u-boot, extlinux, аварийная загрузка с SD.
- Руководство по эксплуатации: SSH, UART, сеть, службы, обновления, восстановление.
- Скрипт киоска `kiosk/kiosk.sh` (Xorg + Chromium, чтение URL из `/etc/kiosk/url`).
- Пример systemd-службы `kiosk/kiosk.service`.
- Установщик `scripts/install-kiosk.sh`, смена URL `scripts/set-kiosk-url.sh`, проверка состояния `scripts/healthcheck.sh`.
- Пример `config/extlinux.conf.example` с реальными именами файлов вместо симлинков.
- Раздел диагностики типовых сбоев.
- CI: проверка синтаксиса bash и ShellCheck.
