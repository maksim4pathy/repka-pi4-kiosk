# Repka Pi 4 — киоск на ALT Linux
# Проект находится на этапе реализации и не претендует на подробное описание всего процесса
Практическая история перевода **Repka Pi 4 Optimal 1.1** на eMMC и превращения платы в киоск для записи студентов на консультации: ALT Linux, вендорное ядро, Xorg + Chromium, systemd-служба и диагностика.

В репозитории — документация, скрипты установки и примеры конфигов. **Образ диска и резервные копии сюда не входят.**

> Проверено 17 ноября 2026 года на Repka Pi 4 Optimal 1.1 (Allwinner H6, 2 ГБ RAM), ALT Workstation 11.2, ядро `6.6.44-repka4`.

## Что умеет

- Загружаться с eMMC без SD-карты (SD остаётся аварийным носителем).
- Работать в серверном профиле: SSH и веб-сервер включены, десктопные службы выключены.
- Показывать веб-страницу в полноэкранном Chromium поверх Xorg на tty1.
- Запускаться вручную или автоматически через `kiosk.service`.
- Проверять себя скриптом `healthcheck.sh`: ядро, корень, сеть, systemd, киоск.

## Железо и программная база

| Компонент | Значение |
|---|---|
| Плата | Repka Pi 4 Optimal 1.1, Allwinner H6, 4×Cortex-A53, 2 ГБ RAM |
| Накопитель | eMMC 28.9 ГиБ, разделы `/dev/mmcblk2p1` (FAT) и `/dev/mmcblk2p2` (ext4) |
| Ядро | `kernel-image-repka4` 6.6.44 (вендорное) |
| Система | ALT Workstation 11.2 (Prometheus) |
| Графика | HDMI 1920×1080, panfrost; Xorg + Chromium |
| Сеть | Ethernet `end0`, 100 Мбит/полный дуплекс (RMII — это норма для платы) |

> **Главное ограничение.** Не удаляйте и не заменяйте `kernel-image-repka4`. На штатном ядре 6.12 у этой платы не работают Ethernet и eMMC: отсутствуют `MFD_AC200`/`ac200-ephy` и совместимость `allwinner,sun50i-h6-emmc`.

## Быстрый старт

### 1. Проверить, что плата готова

```bash
uname -r                  # ожидается 6.6.44-repka4...
findmnt -no SOURCE /      # ожидается /dev/mmcblk2p2
systemctl --failed        # не должно быть ошибок
ip -br a                  # end0 с нужным адресом
```

Если ядро не `repka4`, сначала верните его — см. [docs/operations.md](docs/operations.md), раздел 6.

### 2. Установить киоск

```bash
git clone https://github.com/<owner>/repka-pi4-kiosk.git
cd repka-pi4-kiosk

chmod +x scripts/*.sh kiosk/kiosk.sh

sudo ./scripts/install-kiosk.sh \
  --user student \
  --url "https://example.com/board"
```

Скрипт установит `/usr/local/bin/kiosk`, `/etc/kiosk/url`, `kiosk.service` и страницу-заглушку. Пользователя он не создаёт и паролей не знает.

> В примере используется существующий пользователь `student`. Для новой установки лучше завести отдельного `kiosk` без `sudo` — см. раздел «Безопасность».

### 3. Запустить и проверить

```bash
sudo systemctl start kiosk
./scripts/healthcheck.sh
```

Остановка: `sudo systemctl stop kiosk` — на tty1 возвращается приглашение входа.

### 4. Автозапуск (когда понадобится)

```bash
sudo systemctl enable kiosk
```

### 5. Сменить адрес страницы

```bash
sudo ./scripts/set-kiosk-url.sh "https://example.com/new-page"
```

Или отредактировать `/etc/kiosk/url` (одна строка) и перезапустить службу.

## Структура репозитория

```text
.
├── README.md
├── LICENSE
├── CHANGELOG.md
├── CONTRIBUTING.md
├── SECURITY.md
├── docs/
│   ├── report.md           # отчёт: диагностика, eMMC, загрузчик, киоск
│   ├── operations.md       # руководство: SSH, UART, сеть, службы, восстановление
│   └── troubleshooting.md  # быстрые сценарии «что сломалось и что делать»
├── kiosk/
│   ├── kiosk.sh            # /usr/local/bin/kiosk
│   ├── kiosk.service       # пример systemd-службы
│   └── url.example         # пример /etc/kiosk/url
├── scripts/
│   ├── install-kiosk.sh
│   ├── set-kiosk-url.sh
│   └── healthcheck.sh
├── config/
│   └── extlinux.conf.example
└── .github/workflows/checks.yml
```

## Документация

- [Отчёт о переносе на eMMC](docs/report.md) — почему не работали Ethernet/eMMC, как устроена загрузка, почему `cage` не подошёл.
- [Руководство по эксплуатации](docs/operations.md) — SSH/UART, сеть, службы, обновления, аварийная загрузка.
- [Диагностика](docs/troubleshooting.md) — короткие рецепты для типовых сбоев.
- [Пример extlinux.conf](config/extlinux.conf.example) — не копируйте UUID из чужой системы.

## Безопасность

Документация в репозитории обезличена: IP, MAC, SSID и UUID заменены примерами, пароли не публикуются. Но на самой плате важно навести порядок:

- **Не оставляйте демонстрационный пароль.** Если пароль совпадает с именем пользователя или задан по умолчанию — смените его. Для киоска заведите отдельного пользователя без `sudo`, например `kiosk`, и запускайте службу от него:
  ```bash
  sudo useradd -m -s /bin/bash kiosk
  sudo passwd kiosk
  sudo usermod -aG video,audio kiosk
  sudo ./scripts/install-kiosk.sh --user kiosk --url "https://example.com/board"
  ```
- SSH — только по ключам, вход root запрещён; парольный вход лучше отключить после настройки.
- Не коммитьте образы дисков, `authorized_keys`, приватные ключи и `.env`.
- Киоск не должен иметь доступ к административным учеткам: браузер запускается от непривилегированного пользователя.
- Если страница открывается по HTTPS, проверьте, что на плате корректны дата/время (`chronyd`).

## Ограничения

- Репозиторий не содержит готового образа eMMC: только инструкции и скрипты.
- Конфигурация рассчитана на одну плату и один киоск; для парка устройств нужна автоматизация (Ansible/образ).
- Wayland-путь (`cage`) не используется: `cage` 0.2.1 падает с SIGSEGV при подключении Chromium. Рабочий вариант — Xorg.
- 100 Мбит Ethernet - аппаратное ограничение платы, не ошибка настройки.

## Лицензия

MIT. См. [LICENSE](LICENSE).
