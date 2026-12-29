# Template Repository

Базовый шаблонный репозиторий для быстрого старта новых проектов с поддержкой хостовых приложений, Linux SoM (BeagleBone Black, Raspberry Pi, Orange Pi) и микроконтроллеров (ESP32, STM32).

## Быстрый старт на новой машине

### Способ 1. Через GitHub CLI (рекомендуется)

```bash
gh repo create my-new-project --template GrgaP/VScode_AI_prj_template --private --clone
cd my-new-project
code .
```

Замените `--private` на `--public`, если нужен открытый репозиторий.

### Способ 2. Обычный git clone с отвязкой от шаблона (если без GitHub)

Если нужно развернуть проект локально без создания нового репозитория на GitHub:

```bash
git clone --depth=1 https://github.com/GrgaP/VScode_AI_prj_template my-new-project
cd my-new-project
rm -rf .git
git init -b main
git add .
git commit -m "chore: initialize project from template"
code .
```

Флаг `--depth=1` скачает только актуальные файлы без лишней истории, а удаление `.git` и `git init` создаст чистый репозиторий с нуля.

### Открытие в VS Code

```bash
code .
```

### Запуск скилла `project-bootstrap` в режиме `Architect`

В VS Code с установленным расширением Kilo:
1. Откройте панель Agent Manager.
2. Выберите `Architect` в качестве режима работы.
3. Вызовите скилл `project-bootstrap`.

Скилл выполнит:
- Уточнение целей проекта
- Аудит окружения (ОС, компиляторы, отладчики)
- Генерацию скелета проекта под выбранный стек
- Настройку Git-репозитория

---

## Структура проекта

```
project/
├── .kilocode/          # Конфигурация проекта (правила, скиллы)
├── scripts/            # Скрипты сборки, развёртывания, тестирования
├── src/                # Исходный код
│   ├── host/           # Хостовые приложения
│   ├── target/         # Код для целевых платформ (SoM/MCU)
│   └── common/         # Общий код
├── build/              # Out-of-source сборка
├── .venv/              # Виртуальное окружение Python
├── CMakeLists.txt      # CMake конфигурация
├── pyproject.toml      # Python конфигурация
├── Makefile            # Task-runner
└── README.md
```

## Синхронизация между хостами (rsync)

Рабочую копию проекта (включая незакоммиченные файлы) можно синхронизировать с
других хостов через `rsync`. Хост, где запущен скрипт, — источник; список целей
задаётся в JSON.

```bash
cp .kilocode/skills/sync-projects/sync-hosts.example.json \
   .kilocode/skills/sync-projects/sync-hosts.json   # отредактируй хосты

bash scripts/sync-projects.sh --dry-run   # пробный прогон
bash scripts/sync-projects.sh             # синхронизация на все хосты (push)
bash scripts/sync-projects.sh --pull      # обратное направление: стянуть с цели
```

Источник привязан к расположению скрипта (корню проекта), поэтому скрипт из
worktree синхронизирует это worktree, а из основного checkout — `main`, из какого
бы каталога их ни запускали. Для работы ветки в одноимённом worktree на двух
машинах укажи в `hosts[].path` путь до такого же worktree на цели; вложенные
`.kilo/worktrees/` и указатель `.git` скрипт исключает сам. `--pull` работает с
`--update` и не перезаписывает более новые локальные правки.

Если цель недоступна напрямую (`No route to host`), укажи `proxy_jump` (SSH
`ProxyJump`) в записи хоста — синхронизация пойдёт через промежуточный
хост/туннель. Секреты (`*-connection.json`, `sync-hosts.json`, `*.local.json`,
`*.log`) не передаются.

Подробнее — скилл `.kilocode/skills/sync-projects/SKILL.md`.

## Синхронизация истории чатов Kilo Code

Историю чатов Kilo Code можно переносить между машинами по SSH с **объединением**
(union-merge, без потери данных). Чаты хранятся в `~/.local/share/kilo`
(SQLite-база `kilo.db` + боковые `storage/session_*`); секреты (`auth.json`,
keyring, таблицы `credential`/`account`) не передаются.

```bash
bash scripts/sync-kilo-chats.sh pull --dry-run   # пробный прогон
bash scripts/sync-kilo-chats.sh pull             # удалённые чаты -> локальная база
bash scripts/sync-kilo-chats.sh push             # локальные чаты -> удалённая база
```

Хосты берутся из `sync-hosts.json` (тот же файл, что у `sync-projects`).
Слияние идемпотентно и аддитивно; запускать при **закрытом Kilo**. Подробнее —
скилл `.kilocode/skills/sync-kilo-chats/SKILL.md`.

## Поддерживаемые платформы

- **Хост:** Linux / WSL2 / macOS
- **SoM:** BeagleBone Black (ARMv7), Raspberry Pi 3B/4/5+ (ARM64), Orange Pi 4/5/6 (ARM64)
- **MCU:** ESP32 (PlatformIO, ESP-IDF), STM32 (PlatformIO, STM32Cube)

## Стандарты

- Python 3.11+ (PEP 8, type hints, pathlib, logging)
- C/C++ (C11/C17, C++17/C++20, RAII, smart pointers)
- Bash (set -euo pipefail, double quotes)
- CMake (3.20+, target-oriented, out-of-source)
