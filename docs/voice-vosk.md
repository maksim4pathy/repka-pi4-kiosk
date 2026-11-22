# Голосовой ввод Vosk

Киоск распознаёт речь локально: страница отправляет `POST` на `127.0.0.1:2700`, сервис записывает 4 секунды с микрофона через `arecord`, распознаёт лёгкой русской моделью Vosk и возвращает текст. В интернет ничего не уходит.

```text
Chromium (file:///usr/share/kiosk/index.html)
        │  fetch POST /listen
        ▼
vosk-listener.service  (127.0.0.1:2700)
        │  arecord -D plughw:CARD=Microphone,DEV=0
        ▼
/usr/share/vosk-api/models/vosk-model-small-ru
```

## Что нужно

- `python3-module-vosk`;
- `vosk-model-small-ru` (лёгкая модель, ~45 МБ);
- `alsa-utils` (`arecord`);
- микрофон, видимый в `arecord -l` (на этой плате — `card 0: ac200audio`).

Проверка:

```bash
python3 -c "import vosk; print('vosk ok')"
ls -d /usr/share/vosk*/vosk-model-small-ru*
arecord -l
```

Если пакетов нет:

```bash
sudo apt-get update
sudo apt-get install -y python3-module-vosk vosk-model-small-ru alsa-utils
```

## Установка сервиса

```bash
cd ~/repka-pi4-kiosk
sudo ./scripts/install-vosk.sh --user student
```

Скрипт:

- находит модель;
- пишет `/etc/vosk-listener.env`;
- ставит `/usr/local/bin/vosk-listener.py`;
- ставит и запускает `vosk-listener.service`;
- добавляет пользователя в группу `audio`, если нужно.

Проверить:

```bash
systemctl status vosk-listener --no-pager
journalctl -u vosk-listener -b -n 40 --no-pager
curl http://127.0.0.1:2700/health
```

Ожидаемый ответ:

```json
{"status":"ok","service":"vosk-listener","model":"/usr/share/vosk-api/models/vosk-model-small-ru","device":"plughw:CARD=Microphone,DEV=0","seconds":4,"sample_rate":16000}
```

## Проверка микрофона и распознавания

Записать 5 секунд:

```bash
arecord -D plughw:CARD=Microphone,DEV=0 -f S16_LE -r 16000 -c 1 -d 5 /tmp/test.wav
aplay /tmp/test.wav
```

На этой плате USB-микрофон fifine определяется как `card 2`, а внутренний `ac200audio` (card 0) не умеет 16 кГц/моно. Поэтому по умолчанию installer выбирает `plughw:CARD=Microphone,DEV=0`. Если USB-микрофона нет, используйте `plughw:0,0` или своё устройство.

Если устройство не подходит:

```bash
arecord -l
```

и укажите свою строку, например:

```bash
sudo sed -i 's|^VOSK_DEVICE=.*|VOSK_DEVICE=plughw:1,0|' /etc/vosk-listener.env
sudo systemctl restart vosk-listener
```

Распознать готовый WAV без HTTP:

```bash
python3 /usr/local/bin/vosk-listener.py \
  --model /usr/share/vosk-api/models/vosk-model-small-ru \
  --file /tmp/test.wav
```

Записать и распознать через сервис:

```bash
curl -X POST "http://127.0.0.1:2700/listen?seconds=4"
```

Ответ:

```json
{"text":"иванов иван иванович","seconds":4}
```

## Страница

В `kiosk/index.html`:

- плашка **«поднимите телефонную трубку»** на стартовом экране запускает голосовой поиск преподавателя по фамилии;
- кнопка **«Голосом»** в шапке бланка запускает последовательный диктант: ФИО → группа → тема;
- у каждого поля есть кнопка **«Голос»**, чтобы заполнить только его;
- всё распознанное можно исправить экранной клавиатурой.

Страница работает с `file://`, поэтому сервис обязан отдавать CORS-заголовок `Access-Control-Allow-Origin: *`. Он уже настроен в `vosk_listener.py`.

## API

### `GET /health`

Состояние сервиса, модель и устройство.

### `POST /listen?seconds=4`

Записывает `seconds` секунд (1–10), распознаёт и возвращает:

```json
{"text": "пересдача экзамена", "seconds": 4}
```

Одновременно обрабатывается один запрос: повторный во время записи получит `409`.

Ошибки:

| Код | Причина |
|---|---|
| `409` | микрофон уже занят |
| `503` | нет `arecord`, модель не загружена, ошибка записи |
| `404` | неизвестный путь |
| `500` | внутренняя ошибка |

## Настройка

Файл `/etc/vosk-listener.env`:

```ini
VOSK_MODEL=/usr/share/vosk-api/models/vosk-model-small-ru
VOSK_DEVICE=plughw:CARD=Microphone,DEV=0
VOSK_SECONDS=4
VOSK_PORT=2700
```

После изменения:

```bash
sudo systemctl restart vosk-listener
```

Если меняли порт, поправьте `VOICE_API` в `kiosk/index.html` (по умолчанию `http://127.0.0.1:2700`).

## Типичные проблемы

| Симптом | Решение |
|---|---|
| `ModuleNotFoundError: No module named 'vosk'` | `sudo apt-get install -y python3-module-vosk` |
| `Не найдена модель` | `sudo apt-get install -y vosk-model-small-ru`; проверьте `ls -d /usr/share/vosk*/vosk-model-small-ru*` |
| `arecord: device busy` | микрофон занят: `fuser -v /dev/snd/*`, остановите лишнее |
| Тишина в записи | не то устройство: `arecord -l`, проверьте `VOSK_DEVICE`, уровень в `alsamixer` |
| Сервис не отвечает | `systemctl status vosk-listener`, `journalctl -u vosk-listener -n 80` |
| Страница пишет «Сервис не ответил» | проверьте `curl http://127.0.0.1:2700/health`; сервис должен быть запущен |
| Плохо распознаёт группу | маленькая модель плохо знает латиницу и коды; поправьте поле клавиатурой или используйте пресеты группы |
| Шумно | говорите ближе к микрофону, уберите фоновый звук; большая модель на 2 ГБ RAM рискованна |

## Приватность

- Сервис слушает только `127.0.0.1`, снаружи недоступен.
- Временный WAV создаётся в `PrivateTmp` и удаляется после распознавания.
- Аудио не отправляется в облако; Vosk работает офлайн.
