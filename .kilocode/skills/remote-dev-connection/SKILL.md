---
name: remote-dev-connection
description: Используй этот скилл при работе с удалёнными Linux SoM устройствами (BeagleBone Black, Raspberry Pi 3B/4/5+, Orange Pi 4/5/6) по SSH — подключение, проверка доступа, запись/чтение файлов, диагностика. Триггеры: "подключись к BeagleBone/Pi/Orange Pi", "проверь доступ к устройству", "ssh debian@beaglebone.local", "remote_dev", ".local устройство". Содержит детали аутентификации, sshpass и проверки доступа.
---

# Скилл remote-dev-connection

Описывает проверенные процедуры подключения к удалённым Linux SoM устройствам
через SSH. Все команды выполняются инструментом `bash`.

## Конфигурация подключения (секреты не коммитятся)

Секреты хранятся рядом со скиллом в `*-connection.json`, которых **нет в Git**
(`.gitignore` исключает `*-connection.json`, берётся только `*-connection.example.json`).

```bash
cp .kilocode/skills/remote-dev-connection/remote_dev-connection.example.json \
   .kilocode/skills/remote-dev-connection/bbb-connection.json
```

Отредактируй `bbb-connection.json` под своё устройство:

```json
{
  "host": "beaglebone.local",
  "user": "debian",
  "port": 22,
  "password": "temppwd"
}
```

> Имя файла — ровно `bbb-connection.json` (без `.local`). Пароль в JSON храни
> строкой; если он числовой (например `1`), в JSON допустимо и число, тогда
> в `sshpass -p` передаётся как есть.

## Проверка доступа (что реально потребовалось)

### 1. sshpass установлен?

На macOS `sshpass` часто отсутствует. Проверяй наличие утилиты по правилам проекта:

```bash
command -v sshpass && sshpass -V
```

Установка:

```bash
# macOS
brew install hudochenkov/sshpass/sshpass

# Ubuntu/Debian
sudo apt install sshpass

# Arch Linux
sudo pacman -S sshpass
```

**Грабли macOS:** если ранее стоял `sshpass` из `homebrew/core`, install из tap
`hudochenkov/sshpass` падает с «formulae with the same name from different taps
cannot be installed at the same time». Сначала удали конфликтующий пакет:

```bash
brew uninstall sshpass && brew install hudochenkov/sshpass/sshpass
```

### 2. Не полагайся на ping / USB IP 192.168.7.2

- `ping beaglebone.local` может **не отвечать**, хотя SSH работает (ICMP/mDNS
  фильтруются или имя не резолвится через ping). Провал ping ≠ нет доступа.
- IP `192.168.7.2` — это USB-интерфейс `usb0` **самого устройства**; с хоста он
  часто **не маршрутизируется** и SSH по нему отваливается по таймауту.
- Устройство обычно доступно по mDNS-имени (`beaglebone.local`) через **eth0/Wi-Fi**
  (в нашем случае eth0 `192.168.59.123`), а не через usb0.

Поэтому проверяй доступ сразу через SSH-аутентификацию, а не через ping:

```bash
sshpass -p "$PASSWORD" ssh -o PubkeyAuthentication=no \
  -o PreferredAuthentications=password \
  -o StrictHostKeyChecking=accept-new \
  debian@beaglebone.local "hostname && whoami"
```

`StrictHostKeyChecking=accept-new` обязателен на новой машине: иначе первый коннект
повиснет на запросе подтверждения host key.

### 3. Гаси баннер входа в однакомандном режиме

Каждый неинтерактивный вызов печатает приглашение/баннер Debian
(`Debian GNU/Linux 12 ... default username is [debian]`), из-за чего вывод команды
смешивается с баннером и ломает парсинг. Добавляй `-q -T`:

```bash
sshpass -p "$PASSWORD" ssh -q -T -o PubkeyAuthentication=no \
  -o StrictHostKeyChecking=accept-new debian@beaglebone.local "cat /etc/hostname"
```

### 4. Запись и чтение файла (проверка доступа)

```bash
PASSWORD=1
HOST=debian@beaglebone.local

# Запись
sshpass -p "$PASSWORD" ssh -q -T -o PubkeyAuthentication=no \
  "$HOST" "printf 'hello from host\n' > /tmp/remote_dev_probe.txt"

# Чтение
sshpass -p "$PASSWORD" ssh -q -T -o PubkeyAuthentication=no \
  "$HOST" "cat /tmp/remote_dev_probe.txt"

# Уборка
sshpass -p "$PASSWORD" ssh -q -T -o PubkeyAuthentication=no \
  "$HOST" "rm -f /tmp/remote_dev_probe.txt"
```

Если запись+чтение вернули тот же текст — доступ подтверждён.

## Проверка трёх уровней (когда ping ненадёжен)

1. **SSH** — `whoami` возвращает `debian` → учётные данные работают (главный критерий).
2. **Файловая система** — запись/чтение `/tmp/...` возвращает записанное → сессия рабочая.
3. **Периферия** — `gpioinfo` выводит линии (если `libgpiod` доступен) → GPIO готов.

## Копирование файлов и ключи

```bash
# scp (тот же -o набор и -q)
sshpass -p "$PASSWORD" scp -q -o PubkeyAuthentication=no \
  script.sh debian@beaglebone.local:~/bin/

# SSH-ключ (после этого пароль не нужен)
ssh-copy-id -i ~/.ssh/id_ed25519.pub debian@beaglebone.local
ssh debian@beaglebone.local
```

## Настройка для других платформ

```json
{ "host": "raspberrypi.local", "user": "pi",     "port": 22, "password": "raspberry" }
```
```json
{ "host": "orangepi.local",    "user": "ubuntu", "port": 22, "password": "ubuntu" }
```

## Отладка

| Симптом | Причина / решение |
|---------|-------------------|
| `Operation timed out` на `192.168.7.2` | USB IP не маршрутизируется с хоста → используй `beaglebone.local` |
| `ping` молчит, но SSH работает | ICMP/mDNS фильтруются → не полагайся на ping |
| `sshpass: command not found` | `brew install hudochenkov/sshpass/sshpass` (см. грабли tap) |
| Вывод забит баннером Debian | добавь `-q -T` |
| Зависание на host key | `-o StrictHostKeyChecking=accept-new` |
| `Too many authentication failures` | `-o PubkeyAuthentication=no` |
| `Host key verification failed` | `ssh-keygen -R beaglebone.local` |
| `Permission denied` | проверь `user`/`password` в `bbb-connection.json` |

## Безопасность

- Не коммить `*-connection.json` — только `*-connection.example.json`.
- Предпочтительны SSH-ключи вместо паролей.
- Не выводи пароль в переиспользуемых логах; в скриптах бери его из конфиг-файла.
