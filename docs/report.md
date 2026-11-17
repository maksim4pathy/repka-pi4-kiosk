> **Публичная версия документа.** IP-адреса, MAC, SSID и UUID заменены примерами, пароли не публикуются. Перед применением сверьте команды со своей системой.

# Repka Pi 4 — перенос на eMMC и подготовка к киоску

**Дата работ:** 17 ноября 2026
**Плата:** Repka Pi 4 Optimal 1.1 (Allwinner H6, 4×Cortex-A53, 2 ГБ RAM)
**Исходная система:** ALT Workstation 11.2 (Prometheus) на SD-карте 29 ГБ
**Цель:** перенести систему на eMMC, привести к серверному профилю и подготовить показ веб-страницы на телевизоре

---

## 1. Итог коротко

| Что | Состояние |
|---|---|
| Загрузка | eMMC, автоматическая, без SD-карты |
| Ядро | 6.6.44-repka4 (вендорное) |
| Корень | `/dev/mmcblk2p2`, ext4, UUID `<ROOT_UUID>` |
| Ethernet | `end0`, 100 Мбит/полный дуплекс, MAC `<MAC>` |
| Wi-Fi | `wlan0`, 192.168.1.18 |
| Графика | GPU panfrost, X/GNOME выключены |
| Сервисы | SSH и веб-сервер (httpd) включены, остальное выключено |
| Киоск | Xorg + Chromium, запуск вручную (`systemctl start kiosk`) |
| SD-карта | не тронута, используется как аварийный носитель |

---

## 2. Исходная проблема: мёртвый Ethernet и невидимая eMMC

На штатном ядре ALT Workstation 11.2 (6.12.94) на этой плате **не работал Ethernet** и **не определялся eMMC**.
Причина — не железо, а ядро: в 6.12 отсутствовали

- драйвер PHY `MFD_AC200` / `ac200-ephy` (на этой ревизии платы Ethernet-физика подключена через AC200);
- совместимость `allwinner,sun50i-h6-emmc` в драйвере `sunxi-mmc` — без неё контроллер eMMC не поднимается вообще.

**Решение:** установлен вендорный пакет `kernel-image-repka4` версии `6.6.44-alt2_3.git4bdc0a7` из репозитория p11. После этого:

- появился `end0` (dwmac-sun8i + AC200 EPHY), линк 100 Мбит/полный дуплекс;
- появился `/dev/mmcblk2` — eMMC 28.9 ГиБ;
- появились thermal-зоны (CPU ~46 °C, GPU ~45 °C);
- заработали HDMI, Bluetooth, I2C 4/5/6, звук (HDMI + AC200).

> 100 Мбит, а не гигабит — это норма для данной платы: PHY подключён по RMII.

### Побочная находка: u-boot не умеет ходить по симлинкам

Штатный `extlinux.conf` ссылался на `../vmlinuz` и `../dtb` — символьные ссылки. u-boot 2020.04 не проходит через симлинк-каталоги, поэтому конфиг переписан на реальные имена файлов:

```
label repka4
	kernel ../vmlinuz-6.6.44-repka4-alt2_3.git4bdc0a7
	initrd ../initrd-6.6.44-repka4-alt2_3.git4bdc0a7.img
	fdtdir ../devicetree/6.6.44-repka4-alt2_3.git4bdc0a7
	append root=UUID=... ro quiet console=tty0 console=ttyS0,115200n8
```

---

## 3. Перенос системы на eMMC

### 3.1. Разметка

```
/dev/mmcblk2p1  241M   vfat   BOOT      UUID <BOOT_UUID>
/dev/mmcblk2p2  28.7G  ext4   altroot   UUID <ROOT_UUID>
```

UUID сделаны **новыми**, чтобы SD и eMMC не конфликтовали, если обе окажутся в системе одновременно.

### 3.2. Загрузчик

Вендорный `u-boot-sunxi-with-spl.bin` (версия 2020.04-rc3) записан по смещению 8 КиБ:

```
dd if=/usr/share/u-boot/repka_pi4/u-boot-sunxi-with-spl.bin of=/dev/mmcblk2 bs=1k seek=8 conv=fsync
```

Контрольная сумма совпала с SD и с пакетом:
`6d2444e9b0afc5f50593dd04d2ae27ad`

### 3.3. Данные

`rsync -aHAX --numeric-ids` — 12 ГБ, с сохранением прав, владельцев, ACL и расширенных атрибутов. Занято 45% раздела.

---

## 4. Почему eMMC сначала не грузилась

Первая попытка загрузиться без SD привела в приглашение `grub>`.

**Что происходило:** u-boot сканирует **только разделы с флагом bootable**. При разметке этот флаг попал на раздел 1 (FAT), где лежит EFI-заглушка `EFI/BOOT/BOOTAA64.EFI`. u-boot честно находил её и запускал GRUB — а GRUB падал:

```
error: grub_arch_efi_linux_load_image_header: plain image kernel not supported
       - rebuild with CONFIG_(U)EFI_STUB enabled
```

То есть этот `grubaa64.efi` физически не умеет грузить обычное ARM-ядро из `/boot`. На SD флаг bootable стоял на **корневом** разделе, поэтому там u-boot шёл по пути extlinux и всё работало.

**Исправление:**

1. флаг bootable перенесён с `p1` на `p2` (`parted set 2 boot on`, `set 1 boot off`);
2. EFI-заглушка переименована в `BOOTAA64.EFI.disabled` — на случай, если флаг когда-нибудь вернётся.

После этого автозагрузка проходит штатно:

```
Trying to boot from MMC2
Scanning mmc 1:2...
Found /boot/extlinux/extlinux.conf
append: root=UUID=<ROOT_UUID> ...
Starting kernel ...
```

### Приоритет SD

BootROM у Allwinner пробует носители в порядке: SD → eMMC → USB. Поэтому:

- вставили SD с рабочей системой → грузится она (аварийный режим);
- вынули SD → грузится eMMC.

---

## 5. Серверный профиль (мягкий вариант)

Выбран щадящий путь: **ничего не удалять**, только выключить лишнее. GNOME и Xorg остаются установленными, но не запускаются.

### 5.1. Отключённые сервисы

| Сервис | Зачем отключён |
|---|---|
| `gdm` | графический вход, киоску не нужен |
| `cups`, `cups-browsed`, `cups.socket`, `cups.path` | печать не нужна |
| `avahi-daemon`, `avahi-daemon.socket` | mDNS-обнаружение не нужно |
| `smb`, `nmb` | Samba не нужна |
| `bluetooth` | BT не используется |
| `ModemManager` | модемов нет |
| `switcheroo-control` | переключение GPU, только для десктопа |

Оставлены включёнными: `sshd`, `httpd2` (веб-сервер), `NetworkManager`, `chronyd`, журналирование.

Default target — `multi-user.target`, то есть загрузка в текстовую консоль.

### 5.2. Установлено

| Пакет | Назначение |
|---|---|
| `alt-editions-server` | метаданные редакции «ALT Server» для alterator |
| `cage` | Wayland-композитор (установлен, но в работе не используется — см. п. 7) |
| `chromium` | браузер для показа страницы |

### 5.3. Чего сознательно не делали

- **Не ставили `branding-alt-server-*`** - в репозитории только версия 11.1.1, а система 11.2. Это косметика (логотипы, обои, release notes), риск конфликтов выше пользы.
- **Не удаляли GNOME/Xorg**. Место есть (15 ГБ свободно), а откат в случае чего проще.

---

## 6. Сеть

- `end0` — (Ethernet, MAC `<MAC>`)
- `wlan0` — (Wi-Fi, сеть `<SSID>`, DHCP)
- Шлюз и DNS — ______

Статический адрес задан в профиле NetworkManager (UUID `<NM_CONNECTION_UUID>`): `ipv4.method manual`, адрес, шлюз и DNS прописаны явно. Маршрут по умолчанию через `end0` имеет метрику 100, через `wlan0` — 600, то есть Ethernet приоритетнее.

Проверено после перезагрузки: адрес сохраняется, шлюз отвечает.

---

## 7. Киоск

### 7.1. Что не сработало: cage

Первым вариантом был `cage` — минимальный Wayland-композитор, который запускает ровно одно приложение во весь экран:

```
cage -d -s -- chromium --kiosk --app=<URL>
```

`cage` стартовал, получал DRM-сессию, поднимал GL на panfrost, выводил картинку 1920×1080 — но падал с `status=11/SEGV` сразу после того, как Chromium запрашивал протокол декораций окна:

```
new xdg_toplevel_decoration ...
systemd[1]: kiosk.service: Main process exited, code=killed, status=11/SEGV
```

Проверено: сам `cage` без клиента стабилен (работал 6 секунд и корректно завершился вместе с клиентом), падение возникает именно на подключении Chromium. Отключение серверных декораций в браузере (`--disable-features=WaylandWindowDecorations`) и разные режимы рендера (`--disable-gpu`, `--use-gl=swiftshader`, `WLR_RENDERER=pixman`) результат не изменили.

Альтернативных композиторов в репозитории p11 для aarch64 нет: `weston`, `sway`, `labwc`, Xwayland отсутствуют, есть только `cage` и `mutter` (последний — часть GNOME). Поэтому Wayland-путь отложен: это известная несовместимость `cage` 0.2.1 с новым Chromium.

### 7.2. Что работает: Xorg + Chromium

На плате уже был установлен полный Xorg (`xorg-server 21.1.24`, `xinit`), поэтому киоск собран на нём:

```
xinit /usr/bin/chromium --kiosk --app=<URL> -- :0 vt1 -keeptty -nolisten tcp
```

Проверено после перезагрузки:

| Проверка | Результат |
|---|---|
| Экран | X-сервер `:0`, 1920×1080, глубина 24 |
| Chromium | 11 процессов, GPU-процесс и рендерер живы |
| HDMI | `connected`, `enabled` |
| Остановка | `systemctl stop kiosk` → 0 процессов Chromium, возвращается логин-приглашение на tty1 |
| Ошибки | `systemctl --failed` — пусто |

### 7.3. Как устроено

| Файл | Назначение |
|---|---|
| `/usr/local/bin/kiosk` | запуск Xorg + Chromium, читает адрес из `/etc/kiosk/url` |
| `/etc/kiosk/url` | одна строка — адрес страницы |
| `/usr/share/kiosk/index.html` | страница-заглушка |
| `/etc/systemd/system/kiosk.service` | служба для запуска одной командой; **не включена** в автозапуск |

Запуск вручную: `sudo systemctl start kiosk` (из SSH или консоли) либо команда `kiosk` в консоли на tty1. Автозапуск включается одной командой `sudo systemctl enable kiosk`, когда понадобится.

Служба корректно уступает tty1 службе `getty`, а при остановке возвращает её обратно — после `systemctl stop kiosk` на телевизоре снова появляется приглашение входа.

---

## 8. Резервные копии и откат

| Что | Где |
|---|---|
| Конфиги до изменений | `/root/backup-2026-11-17-0819/` на eMMC |
| Список пакетов до изменений | `/root/backup-2026-11-17-0819/pkgs-before.txt` |
| Аварийная загрузка | SD-карта (не изменялась) |
| Консоль | UART, 115200 8N1 |

---

## 9. Итоги финальной проверки

После перезагрузки (SD-карты в слоте нет):

| Проверка | Результат |
|---|---|
| Ядро | `6.6.44-repka4-alt2_3.git4bdc0a7` |
| Корень | `/dev/mmcblk2p2` (ext4) |
| Сеть | `end0` — `____`, статически |
| Маршрут по умолчанию | `____` через `end0`, metric 100 |
| Ошибки systemd | нет |
| `sshd`, `httpd2` | включены, работают |
| `gdm`, `cups`, `avahi`, `smb`, `nmb`, `bluetooth`, `ModemManager` | выключены |
| Default target | `multi-user.target` |
| Веб-сервер | `http://localhost/` → 200 |
| Имя хоста | `kiosk-01` |
| Киоск | запуск/остановка вручную работают |

## 10. Что осталось на плате после работ

| Объект | Где | Зачем оставлен |
|---|---|---|
| Резервные копии конфигов | `/root/backup-2026-11-17-0819/` | откат |
| Скрипт киоска | `/usr/local/bin/kiosk` | рабочий инструмент |
| Адрес страницы | `/etc/kiosk/url` | меняется без правки скрипта |
| Заглушка | `/usr/share/kiosk/index.html` | временная страница |
| Служба киоска | `/etc/systemd/system/kiosk.service` | запуск вручную, автозапуск выключен |

Временные скрипты, журналы и кэш пакетов удалены, тестовые службы киоска удалены.

## 11. Приложение: скрипт киоска

`/usr/local/bin/kiosk`:

```bash
#!/bin/bash
URL_FILE=/etc/kiosk/url
URL="$(head -n1 "$URL_FILE" 2>/dev/null | tr -d '\r\n')"
[ -z "$URL" ] && URL="file:///usr/share/kiosk/index.html"

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
mkdir -p "$XDG_RUNTIME_DIR" 2>/dev/null
chmod 700 "$XDG_RUNTIME_DIR" 2>/dev/null

exec /usr/bin/xinit /usr/bin/chromium \
    --kiosk \
    --app="$URL" \
    --noerrdialogs \
    --disable-infobars \
    --no-first-run \
    --disable-session-crashed-bubble \
    --disable-features=Translate \
    --check-for-update-interval=31536000 \
    --user-data-dir="$HOME/.config/kiosk-chromium" \
    -- :0 vt1 -keeptty -nolisten tcp
```