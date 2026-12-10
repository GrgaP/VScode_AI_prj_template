# Template Repository

Базовый шаблонный репозиторий для быстрого старта новых проектов с поддержкой хостовых приложений, Linux SoM (BeagleBone Black, Raspberry Pi, Orange Pi) и микроконтроллеров (ESP32, STM32).

## Быстрый старт на новой машине

### 1. Клонирование шаблона

```bash
git clone <URL-шаблона> <имя-проекта>
cd <имя-проекта>
```

### 2. Открытие в VS Code

```bash
code .
```

### 3. Запуск скилла `project-bootstrap` в режиме `Architect`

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
