# Шпаргалка по Repka Pi 4: киоск, звук, сеть, Vosk

Состояние на 22.11.2026, плата `kiosk-01`:

| Параметр | Значение |
|---|---|
| Система | ALT Workstation 11.2, ядро `6.6.44-repka4` |
| Экран | HDMI-1, `1920x1080` |
| Киоск | `kiosk.service` — active, **disabled** (автозапуск выключен) |
| Vosk | `vosk-listener.service` — active, enabled |
| Модель | `/usr/share/vosk-api/models/vosk-model-small-ru` |
| Микрофон | USB fifine, `plughw:CARD=Microphone,DEV=0` |
| Сеть | `end0` 192.168.0.20/24, `wlan0` 192.168.0.18/24 |
| Маршрут по умолчанию | через `end0`, metric 100; Wi-Fi — backup, metric 600 |

## 1. SSH и общее состояние

```bash
ssh student@192.168.0.20
hostname
cat /etc/os-release
uname -a
uptime
free -h
df -h /
systemctl --failed --no-pager
```

Если SSH не отвечает:

```bash
ping 192.168.0.20
ip -br a
```

## 2. Киоск

```bash
systemctl status kiosk --no-pager
journalctl -u kiosk -b -n 80 --no-pager
systemctl restart kiosk
systemctl stop kiosk
systemctl start kiosk
```

Автозапуск:

```bash
sudo systemctl enable kiosk
sudo systemctl disable kiosk
```

Что установлено:

```bash
cat /etc/kiosk/url
ls -l /usr/local/bin/kiosk /usr/local/bin/kiosk-client
ls -l /usr/share/kiosk/
sha256sum /usr/share/kiosk/index.html
```

`kiosk.sh` запускает Xorg, `kiosk-client.sh` — Chromium. Клиент при старте берёт размер экрана через `xrandr` и передаёт `--window-size`, поэтому окно не должно открываться на половину.

Если страница не на весь экран:

```bash
DISPLAY=:0 xrandr --current
journalctl -u kiosk -b -n 40 --no-pager
sudo systemctl restart kiosk
```

## 3. Экран и скриншот

```bash
DISPLAY=:0 xrandr --current
DISPLAY=:0 xdpyinfo | grep -E 'dimensions|resolution'
ps -eo pid,user,args | grep -E '[X]org|[c]hromium'
```

Снимок текущего экрана:

```bash
DISPLAY=:0 ffmpeg -y -loglevel error \
  -f x11grab -video_size 1920x1080 -i :0 \
  -frames:v 1 /tmp/screen.png
ls -l /tmp/screen.png
```

Забрать на компьютер:

```powershell
scp student@192.168.0.20:/tmp/screen.png .
```

## 4. Звук: устройства и маршрутизация

Список железа:

```bash
aplay -l       # воспроизведение
arecord -l     # запись
arecord -L     # ALSA-имена
```

На этой плате:

- card 0 — встроенный `ac200audio` (не умеет 16 кГц/моно для Vosk);
- card 1 — HDMI `sun9i-hdmi` (только воспроизведение);
- card 2 — USB `fifine Microphone` (запись).

PipeWire/WirePlumber:

```bash
wpctl status
wpctl inspect 46    # 46 — пример; id меняется
```

Определить устройства по `alsa.card_name`:

```bash
wpctl status
wpctl inspect <id> | grep -E 'alsa.card_name|node.name|node.description'
```

Переключить **вывод** на HDMI:

```bash
wpctl status                 # найти sink с alsa.card_name = sun9i-hdmi
wpctl set-default <id>       # например, 46
wpctl set-default <id>       # вернуть USB/встроенный
```

Громкость и mute:

```bash
wpctl set-volume <id> 0.5
wpctl set-mute <id> 0
```

Проверка HDMI напрямую через ALSA:

```bash
speaker-test -D plughw:CARD=sun9ihdmi,DEV=0 -c 2 -t sine -l 1
# или записать /tmp/test.wav и проиграть:
aplay -D plughw:CARD=sun9ihdmi,DEV=0 /tmp/test.wav
```

`wpctl` меняет маршрут PipeWire для Chromium и других приложений. **Vosk использует `arecord` напрямую через ALSA и от этого не зависит.**

## 5. Микрофон и HDMI

Короткий ответ: **при подключении HDMI микрофон не сменится**. HDMI — это выход видео/звука, обратного микрофонного канала там нет. Vosk продолжит брать USB-микрофон `CARD=Microphone`.

Микрофон может «смениться» только если:

- физически переткнуть USB-микрофон в другой порт/хаб;
- отключить его;
- подключить другой USB-микрофон.

При этом номер карты может измениться (`card 2` → `card 3`), но имя `Microphone` обычно сохраняется. Проверка:

```bash
arecord -l
```

Если имя/карта изменились:

```bash
sudo nano /etc/vosk-listener.env
# VOSK_DEVICE=plughw:CARD=Microphone,DEV=0
sudo systemctl restart vosk-listener
```

Если подключить USB-микрофон к USB-хабу на HDMI-мониторе, при выдёргивании HDMI он может исчезнуть вместе с хабом. Это не «переключение на HDMI-микрофон», а потеря USB-устройства.

При смене телевизора/разрешения:

```bash
DISPLAY=:0 xrandr --current
sudo systemctl restart kiosk
```

`kiosk-client` читает размер только при старте, поэтому после смены HDMI-режима киоск нужно перезапустить.

## 6. Сетевая маршрутизация

Текущая картина:

```bash
ip -br a
ip route show
ip route get 8.8.8.8
nmcli device status
nmcli connection show --active
```

Сейчас есть два default-маршрута:

- `end0` — metric 100;
- `wlan0` — metric 600.

Поэтому трафик идёт через Ethernet. Если Ethernet выдернуть, останется Wi-Fi.

Посмотреть имена подключений:

```bash
nmcli -t -f NAME,DEVICE,TYPE connection show --active
```

Переключить приоритет на Wi-Fi (имена подставьте свои):

```bash
sudo nmcli connection modify "RT-5GPON-4F39" ipv4.route-metric 50
sudo nmcli connection modify "Проводное подключение 1" ipv4.route-metric 200
sudo nmcli connection up "RT-5GPON-4F39"
sudo nmcli connection up "Проводное подключение 1"
ip route get 8.8.8.8
```

Запретить Wi-Fi быть default-маршрутом:

```bash
sudo nmcli connection modify "RT-5GPON-4F39" ipv4.never-default yes
sudo nmcli connection up "RT-5GPON-4F39"
```

Вернуть:

```bash
sudo nmcli connection modify "RT-5GPON-4F39" ipv4.never-default no
```

Временный маршрут до перезагрузки:

```bash
sudo ip route replace default via 192.168.0.1 dev wlan0 metric 50
```

Добавить маршрут в другую подсеть:

```bash
sudo ip route add 10.10.0.0/16 via 192.168.0.1 dev end0
ip route
```

Для постоянного маршрута в NetworkManager:

```bash
sudo nmcli connection modify "Проводное подключение 1" +ipv4.routes "10.10.0.0/16 192.168.0.1"
sudo nmcli connection up "Проводное подключение 1"
```

## 7. Vosk: служба и проверка

```bash
systemctl status vosk-listener --no-pager
systemctl restart vosk-listener
journalctl -u vosk-listener -b -n 80 --no-pager
cat /etc/vosk-listener.env
```

Проверка API:

```bash
curl http://127.0.0.1:2700/health
curl -X POST "http://127.0.0.1:2700/listen?seconds=4"
```

Запись напрямую:

```bash
arecord -D plughw:CARD=Microphone,DEV=0 \
  -f S16_LE -r 16000 -c 1 -d 5 -t wav /tmp/test.wav
aplay /tmp/test.wav
```

Уровень записи:

```bash
arecord -D plughw:CARD=Microphone,DEV=0 \
  -f S16_LE -r 16000 -c 1 -d 3 -t wav /tmp/level.wav
ffmpeg -hide_banner -i /tmp/level.wav -af volumedetect -f null - 2>&1 | grep volume
```

Модель и Python:

```bash
rpm -q python3-module-vosk vosk-model-small-ru alsa-utils
python3 -c "import vosk; print(vosk.__file__)"
ls -d /usr/share/vosk*/vosk-model-small-ru*
```

Проверка распознавания без микрофона:

```bash
espeak-ng -v ru -s 130 -w /tmp/speech.wav "Иванов Иван Иванович"
ffmpeg -y -loglevel error -i /tmp/speech.wav -ar 16000 -ac 1 /tmp/speech16.wav
python3 /usr/local/bin/vosk-listener.py --file /tmp/speech16.wav
```

## 8. Каталоги и файлы

| Путь | Что это |
|---|---|
| `/home/student/repka-pi4-kiosk` | репозиторий/распакованный архив |
| `/usr/share/kiosk/index.html` | активная страница (121 КБ) |
| `/usr/share/kiosk/retro_switchboard_kiosk.html` | старая страница, не используется |
| `/usr/share/kiosk/test.html` | старый тест, не используется |
| `/home/student/index.html` | старая копия страницы, не используется |
| `/home/student/kiosk-client.sh` | копия установленного клиента |
| `/usr/local/bin/kiosk` | запуск Xorg |
| `/usr/local/bin/kiosk-client` | запуск Chromium |
| `/usr/local/bin/vosk-listener.py` | HTTP-сервис Vosk |
| `/etc/kiosk/url` | адрес страницы |
| `/etc/vosk-listener.env` | модель, микрофон, порт |
| `/etc/systemd/system/kiosk.service` | служба киоска |
| `/etc/systemd/system/vosk-listener.service` | служба Vosk |
| `~/.config/kiosk-chromium` | профиль Chromium киоска |
| `~/.cache/kiosk-chromium` | кэш Chromium киоска |
| `/var/log/Xorg.0.log` | лог Xorg |
| `/usr/share/vosk-api/models/vosk-model-small-ru` | модель Vosk |
| `/dev/snd` | звуковые устройства |
| `/dev/dri` | графика |
| `/run/user/1000` | XDG_RUNTIME_DIR пользователя student |

Старые копии можно удалить:

```bash
sudo rm /usr/share/kiosk/retro_switchboard_kiosk.html
rm /home/student/index.html /home/student/kiosk-client.sh
```

`/usr/share/kiosk/test.html` не трогать без необходимости — он принадлежит `student`.

## 9. Обновление и установка

Киоск:

```bash
cd ~/repka-pi4-kiosk
sudo ./scripts/install-kiosk.sh --user student
sudo systemctl restart kiosk
```

Vosk:

```bash
sudo ./scripts/install-vosk.sh --user student
```

Смена адреса страницы:

```bash
sudo ./scripts/set-kiosk-url.sh "https://example.com/board"
```

Архив с компьютера:

```powershell
scp "C:\Users\Maksim\Documents\deepseek-harness\default-workspace\repka-pi4-kiosk.tar.gz" student@192.168.0.20:/home/student/
```

```bash
cd /home/student
tar -xzf repka-pi4-kiosk.tar.gz
cd repka-pi4-kiosk
chmod +x scripts/*.sh kiosk/*.sh
sudo ./scripts/install-kiosk.sh --user student
sudo ./scripts/install-vosk.sh --user student
```

## 10. Встанет ли модель Vosk помощнее

Официальные данные [alphacephei.com/vosk/models](https://alphacephei.com/vosk/models):

| Модель | Размер | Назначение |
|---|---:|---|
| `vosk-model-small-ru-0.22` | 45 МБ | Raspberry Pi, мобильные, ~300 МБ RAM |
| `vosk-model-ru-0.42` | 1.8 ГБ | серверная, mixed band |
| `vosk-model-ru-0.22` | 1.5 ГБ | серверная |
| `vosk-model-ru-0.10` | 2.5 ГБ | серверная, narrowband |

На этой плате 2 ГБ RAM. Сейчас занято:

- Chromium ~330 МБ;
- Vosk small ~210–280 МБ;
- система и Xorg — остальное.

Свободно около 1,2 ГБ. Большая русская модель (`ru-0.42`, 1.8 ГБ) официально серверная; ей нужно больше памяти, чем есть, особенно вместе с Chromium. Даже если модель загрузится с swap на eMMC, распознавание будет медленным, а eMMC получит постоянную запись. Для киоска это плохой вариант.

Практичные варианты:

1. Оставить `small-ru` и сузить словарь через грамматику/постобработку (ФИО, группы, темы).
2. Вынести большую модель на отдельный сервер/ПК, а киоск оставить тонким клиентом.
3. Пробовать `ru-0.42` только без Chromium, с zram/swap и замером RAM/CPU; для продакшена не рекомендую.

## 11. Быстрая диагностика

```bash
systemctl --failed --no-pager
journalctl -b -p err -n 50 --no-pager
journalctl -u kiosk -b -n 50 --no-pager
journalctl -u vosk-listener -b -n 50 --no-pager
free -h
df -h /
ip route
arecord -l
curl http://127.0.0.1:2700/health
```
