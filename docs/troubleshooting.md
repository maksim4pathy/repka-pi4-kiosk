# Диагностика и восстановление

Короткие сценарии для Repka Pi 4 после переноса на eMMC. Подробности — в [руководстве](operations.md) и [отчёте](report.md).

## Плата не загружается

1. Подключите UART (115200 8N1) и включите плату — по последней строке лога видно, где остановка:
   - `Trying to boot from MMC2` — SPL с eMMC прочитан;
   - `Scanning mmc 1:2...` → `Found /boot/extlinux/extlinux.conf` — конфиг найден;
   - `Starting kernel ...` - ядро запущено.
2. Если появилось приглашение `grub>` - u-boot нашёл EFI-заглушку на FAT-разделе. Проверьте флаг bootable:
   ```bash
   sudo parted /dev/mmcblk2 print
   ```
   Флаг должен стоять на `p2` (корневой ext4), а не на `p1`. Исправление:
   ```bash
   sudo parted /dev/mmcblk2 set 1 boot off
   sudo parted /dev/mmcblk2 set 2 boot on
   ```
   Дополнительно можно переименовать `EFI/BOOT/BOOTAA64.EFI` в `BOOTAA64.EFI.disabled`.
3. Если u-boot пишет, что не находит ядро, проверьте `extlinux.conf`: u-boot 2020.04 **не проходит через симлинки**. В `kernel`, `initrd` и `fdtdir` должны быть реальные имена файлов, а не `../vmlinuz`/`../dtb`.
4. Аварийный путь - SD-карта: она имеет приоритет при загрузке, eMMC при этом не меняется.

## Нет Ethernet или не видно eMMC

Причина почти всегда - ядро. Проверьте:

```bash
uname -r
```

Должно быть `6.6.44-repka4...`. Если загрузилось 6.12 — верните вендорное ядро:

```bash
grep -E '^(default|label)' /boot/extlinux/extlinux.conf
sudo sed -i 's/^default .*/default repka4/' /boot/extlinux/extlinux.conf
sudo reboot
```

Не удаляйте `kernel-image-repka4`: на штатном ядре отсутствуют драйвер AC200 EPHY и совместимость `allwinner,sun50i-h6-emmc`, поэтому пропадают и сеть, и внутренний диск.

## Киоск не запускается

```bash
systemctl status kiosk --no-pager
journalctl -u kiosk -b --no-pager -n 80
```

Типичные причины:

- служба запущена от `root` — Chromium от root не работает; нужен непривилегированный пользователь;
- пользователь не в группе `video`:
  ```bash
  sudo usermod -aG video,audio student
  ```
  После изменения групп нужен повторный вход (или перезагрузка).
- не установлен `xinit` или `chromium`;
- в `/etc/kiosk/url` пустая строка или битый URL — проверьте:
  ```bash
  head -n 1 /etc/kiosk/url
  ```
- Xorg не стартует: смотрите `~/.local/share/xorg/Xorg.0.log` и `journalctl -b`.

Быстрый ручной запуск из консоли (tty2, `Ctrl+Alt+F2`):

```bash
sudo systemctl stop kiosk
kiosk
```

## Чёрный экран, но SSH работает

Киоск занимает tty1, поэтому зайдите по SSH или переключитесь на tty2 (`Ctrl+Alt+F2`):

```bash
sudo systemctl stop kiosk
```

После остановки на tty1 должно вернуться приглашение входа. Если его нет:

```bash
sudo systemctl start getty@tty1
```

Посмотреть, что занимает видеовыход:

```bash
ps aux | grep -E 'Xorg|chromium'
```

## После остановки киоска не возвращается getty

В `kiosk.service` за это отвечает строка:

```ini
ExecStopPost=-/usr/bin/systemctl --no-block start getty@tty1.service
```

Если её нет или она не сработала — запустите вручную:

```bash
sudo systemctl start getty@tty1
```

## `cage` падает с SIGSEGV

Это известная несовместимость `cage` 0.2.1 с Chromium: падение происходит при запросе протокола декораций окна. Отключение `WaylandWindowDecorations`, `--disable-gpu`, `swiftshader` и `WLR_RENDERER=pixman` не помогают. Рабочий вариант — Xorg + Chromium, он и используется в репозитории.

## u-boot: «Reading file would overwrite reserved memory»

При ручном запуске из u-boot используйте адрес `0x42000000`, а не `0x8000000`:

```text
sysboot mmc 1:2 ext2 0x42000000 /boot/extlinux/extlinux.conf
```

## Плата зависла / не отвечает по сети

1. Не выдёргивайте питание во время записи на eMMC.
2. Подключите UART и посмотрите лог загрузки.
3. Если система не стартует — вставьте SD-карту и загрузитесь с неё; eMMC можно смонтировать и починить:
   ```bash
   sudo mount /dev/mmcblk2p2 /mnt
   sudo mount /dev/mmcblk2p1 /mnt/boot/efi
   # правки
   sudo umount /mnt/boot/efi /mnt
   ```

## Что приложить к issue

- вывод `uname -r`, `findmnt -no SOURCE /`, `systemctl --failed`;
- `journalctl -u kiosk -b -n 100`;
- версию `chromium --version` и `xorg-server`;
- последние строки UART-лога, если проблема на этапе загрузки.
