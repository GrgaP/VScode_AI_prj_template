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

**Нужна ли помощь с настройкой SSH-ключей для GitHub на новой машине (Linux/WSL2/macOS), чтобы `git clone` и `git push` работали без ввода пароля и токенов?**

### 1. Открытие в VS Code

```bash
code .
```

### 2. Запуск скилла `project-bootstrap` в режиме `Architect`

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

## Поддерживаемые платформы

- **Хост:** Linux / WSL2 / macOS
- **SoM:** BeagleBone Black (ARMv7), Raspberry Pi 3B/4/5+ (ARM64), Orange Pi 4/5/6 (ARM64)
- **MCU:** ESP32 (PlatformIO, ESP-IDF), STM32 (PlatformIO, STM32Cube)

## Стандарты

- Python 3.11+ (PEP 8, type hints, pathlib, logging)
- C/C++ (C11/C17, C++17/C++20, RAII, smart pointers)
- Bash (set -euo pipefail, double quotes)
- CMake (3.20+, target-oriented, out-of-source)
