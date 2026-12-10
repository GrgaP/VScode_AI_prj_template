name: project-bootstrap
description: Скилл первичного развёртывания нового проекта на базе шаблона Template Repository.

---

# Скилл project-bootstrap

Описывает пошаговый алгоритм первичной инициализации нового проекта на базе Template Repository.

## Режим Architect (План)

### Этап 1. Уточнение целей

Задать пользователю структурированные вопросы:

1. **Цель проекта:** Опишите основную задачу (например, измерение температуры, управление моторами, сбор данных с датчиков).
2. **Хостовая ОС:** Linux / WSL2 (Ubuntu/Debian/Arch) / macOS?
3. **Целевая платформа:**
   - Host (разработка под хостовую ОС)
   - Linux SoM (BeagleBone Black / Raspberry Pi 3B/4/5+ / Orange Pi 4/5/6)
   - MCU (ESP32 / STM32)
4. **Способ сборки для MCU:**
   - PlatformIO
   - ESP-IDF (для ESP32)
   - STM32Cube/CMake
5. **COM-порты трассировки / отладчики:** Планируется подключение J-Link, ST-Link, UART-переходников? Какие порты необходимы?
6. **SSH-доступ к SoM:** Будет ли использоваться SSH-доступ к целевой плате для удалённого развёртывания?
7. **Настройка Git-репозитория:** Новый репозиторий или перепривязка к существующему (`origin`)?

### Этап 2. Аудит окружения

После получения ответов выполнить проверку:

1. **ОС и архитектура:**
   ```bash
   uname -s && uname -m
   ```

2. **Наличие базовых инструментов:**
   - `gcc`, `g++`, `clang`
   - `cmake` (≥3.20), `make`, `ninja`
   - `python3` (≥3.11), `pip3`
   - `git`

3. **Наличие кросс-компиляторов (если требуется):**
   - `arm-linux-gnueabihf-gcc` (ARMv7)
   - `aarch64-linux-gnu-gcc` (ARM64)
   - `arm-none-eabi-gcc` (ARM Cortex-M)

4. **Инструменты сборки MCU:**
   - `pio` (PlatformIO CLI)
   - `idf.py` (ESP-IDF)

5. **COM-порты и отладчики:**
   - `/dev/ttyUSB*`, `/dev/ttyACM*` (Linux)
   - `/dev/cu.*` (macOS)
   - `/dev/serial/by-id/` и `/dev/serial/by-path/`
   - Проверка групп: `dialout` (Linux), `plugdev` (Debian/Ubuntu)
   - `lsusb` для проверки подключённых устройств

6. **SSH и Git:**
   - `ssh-add -L` (загруженные SSH-ключи)
   - `git config user.name`, `git config user.email`
   - `git remote -v`

### Этап 3. План и инициализация

На основе полученных данных сформировать и предложить план:

#### A. Установка недостающих инструментов
- Для Debian/Ubuntu: `apt install gcc g++ cmake make ninja-build`
- Для Arch Linux: `pacman -S gcc cmake make ninja`
- Для macOS: `brew install gcc cmake ninja python3`
- Кросс-компиляторы: инструкция по установке для конкретной ОС
- PlatformIO: `pip install platformio`
- ESP-IDF: официальная инструкция с сайта Espressif

#### B. Настройка прав и доступа
- Добавление в группу `dialout` или `plugdev` (Linux)
- Настройка `udev`-правил для отладчиков и UART-устройств
- SSH-ключ: `ssh-keygen -t ed25519`, добавление в `~/.ssh/config`

#### C. Генерация скелета проекта
- Создать `CMakeLists.txt` с таргетами под целевую платформу
- Создать `pyproject.toml` с зависимостями и `scripts/` для CLI
- Создать `.venv/` через `python -m venv .venv`
- Создать `Makefile` как task-runner для простых проектов
- Создать `scripts/deploy.sh` для автоматизации развёртывания на SoM
- Создать `src/host/`, `src/target/`, `src/common/` (при необходимости)

#### D. Обновление README.md
- Добавить разделы: Целевая платформа, Сборка, Развертывание, Порты и периферия
- Заполнить разделы настройки окружения и зависимостей

#### E. Git-репозиторий

##### Способ 1. GitHub — создать новый репозиторий и запушить

Если проект будет размещаться на GitHub:

```bash
git init -b main
git add .
git commit -m "chore: initialize project from template"
git remote add origin https://github.com/<username>/<repo>.git
git push -u origin main
```

##### Способ 2. GitHub — форк шаблона и отвязка

Если шаблон размещён как GitHub template repository:

1. Нажми "Use this template" на странице шаблона
2. Введи имя нового репозитория
3. Клонируй и отвяжи от шаблона:

```bash
git clone https://github.com/<username>/<repo>.git
cd <repo>
git remote remove origin
git remote add origin https://github.com/<username>/<repo>.git
git push -u origin main
```

##### Способ 3. Обычный git clone с отвязкой от шаблона (если без GitHub)

Если нужно развернуть проект локально без создания нового репозитория на GitHub:

```bash
git clone --depth=1 <URL-шаблона> my-new-project
cd my-new-project
rm -rf .git
git init -b main
git add .
git commit -m "chore: initialize project from template"
code .
```

Флаг `--depth=1` скачает только актуальные файлы без лишней истории, а удаление `.git` и `git init` создаст чистый репозиторий с нуля.

**Нужна ли помощь с настройкой SSH-ключей для GitHub на новой машине (Linux/WSL2/macOS), чтобы `git clone` и `git push` работали без ввода пароля и токенов?**

### Финальный отчёт

После выполнения всех шагов сформировать краткий отчёт:

1. Установленные/обновлённые инструменты
2. Созданные/изменённые файлы
3. Git-статус и удалённый репозиторий
4. Инструкции по следующим шагам (запуск скриптов, открытие в IDE)
