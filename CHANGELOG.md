# Changelog

Формат — [Keep a Changelog](https://keepachangelog.com/ru/1.1.0/), версии — [SemVer](https://semver.org/lang/ru/).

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
