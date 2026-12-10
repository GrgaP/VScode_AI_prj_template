name: remote-dev-connection
description: Скилл подключения к удалённым Linux SoM устройствам (BeagleBone Black, Raspberry Pi, Orange Pi) через SSH.

---

# Скилл remote-dev-connection

Описывает стандартные процедуры подключения к удалённым Linux SoM устройствам через SSH.

## Пример подключения к BeagleBone Black

### 1. Подготовка конфигурации

Скопируйте шаблон подключения и настройте свои параметры:

```bash
cp .kilocode/skills/remote-dev-connection/remote_dev-connection.example.json \
   .kilocode/skills/remote-dev-connection/bbb-connection.local.json
```

Редактируйте `bbb-connection.local.json` (файл `.gitignore` исключает `*.local.json`):

```json
{
  "host": "beaglebone.local",
  "user": "debian",
  "port": 22,
  "password": "temppwd"
}
```

### 2. Проверка сетевой доступности

```bash
# Для USB-интерфейса (BeagleBone по умолчанию)
ping beaglebone.local
ping 192.168.7.2

# Для Wi-Fi/ETH
ping 192.168.1.100
```

### 3. Установка sshpass (если отсутствует)

```bash
# macOS
brew install hudochenkov/sshpass/sshpass

# Ubuntu/Debian
sudo apt install sshpass

# Arch Linux
yay -S sshpass
```

### 4. Неконтактное подключение (bash)

**Важно:** Используйте `-o PubkeyAuthentication=no` для предотвращения исчерпания `MaxAuthTries`.

```bash
# Подключение с паролем
sshpass -p "temppwd" ssh -o PubkeyAuthentication=no -o PreferredAuthentications=password debian@beaglebone.local

# Выполнение одной команды
sshpass -p "temppwd" ssh -o PubkeyAuthentication=no debian@beaglebone.local "hostname && cat /etc/os-release"

# Копирование файлов
sshpass -p "temppwd" scp -o PubkeyAuthentication=no script.sh debian@beaglebone.local:~/bin/
```

### 5. Проверка трёх уровней соединения

Для подтверждения готовности устройства проверьте:

1. **Сеть** — `ping beaglebone.local` отвечает → хост доступен
2. **SSH** — вход удачный и вывод `whoami` показывает `debian` → учётные данные работают
3. **Устройство** — `gpioinfo` или `cat /sys/class/gpio/export` выводит информацию → периферия доступна

### 6. Распространённые команды

```bash
# Информация о системе
sshpass -p "temppwd" ssh -o PubkeyAuthentication=no debian@beaglebone.local "uname -a && cat /etc/os-release"

# Просмотр GPIO
sshpass -p "temppwd" ssh -o PubkeyAuthentication=no debian@beaglebone.local "gpioinfo"

# Управление GPIO (пример: P8_10)
sshpass -p "temppwd" ssh -o PubkeyAuthentication=no debian@beaglebone.local "echo 60 > /sys/class/gpio/export && echo out > /sys/class/gpio/gpio60/direction && echo 1 > /sys/class/gpio/gpio60/value"

# Обновление системы
sshpass -p "temppwd" ssh -o PubkeyAuthentication=no debian@beaglebone.local "sudo apt update && sudo apt upgrade -y"
```

### 7. Настройка SSH-ключа (рекомендуется для продакшена)

```bash
# Генерация ключа
ssh-keygen -t ed25519 -C "bbb-key"

# Копирование на устройство
sshpass -p "temppwd" ssh-copy-id -o PubkeyAuthentication=no debian@beaglebone.local

# После этого подключение без пароля
ssh debian@beaglebone.local
```

## Настройка для других платформ

### Raspberry Pi

```json
{
  "host": "raspberrypi.local",
  "user": "pi",
  "port": 22,
  "password": "raspberry"
}
```

### Orange Pi

```json
{
  "host": "orangepi.local",
  "user": "ubuntu",
  "port": 22,
  "password": "ubuntu"
}
```

## Отладка

| Проблема | Решение |
|----------|---------|
| `Connection refused` | `sudo systemctl start ssh` на устройстве |
| `Too many authentication failures` | Добавьте `-o PubkeyAuthentication=no` |
| `Host key verification failed` | `ssh-keygen -R beaglebone.local` |
| `Permission denied (publickey,password)` | Проверьте пароль или SSH-ключ |

## Безопасность

- Никогда не коммитьте `*.local.json` файлы
- Предпочтительно использование SSH-ключей вместо паролей
- Для продакшена настройте `sudo` без пароля только для необходимых команд
