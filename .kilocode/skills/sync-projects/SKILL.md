---
name: sync-projects
description: Синхронизация рабочей копии проекта (включая незакоммиченные файлы) между хостами через rsync. Источник — хост, где запущен скрипт; цели — список из JSON-конфига. Триггеры: "синхронизируй проект", "rsync между хостами", "раскатай рабочую копию на BBB", "sync-projects".
---

# Скилл sync-projects

Синхронизирует рабочую копию проекта (в том числе **незакоммиченные** изменения)
с текущего хоста на удалённые хосты через `rsync` по SSH. Хост-инициатор —
источник; список целей задаётся в JSON.

Скрипт: `scripts/sync-projects.sh`.

## Конфигурация хостов

Список хостов хранится в `.kilocode/skills/sync-projects/sync-hosts.json`
(**не коммитится**, исключён в `.gitignore`; шаблон — `sync-hosts.example.json`).

```bash
cp .kilocode/skills/sync-projects/sync-hosts.example.json \
   .kilocode/skills/sync-projects/sync-hosts.json
```

Схема:

```json
{
  "source": ".",
  "exclude": ["*.local.json", "*.log"],
  "hosts": [
    { "name": "bbb",    "target": "debian@beaglebone.local", "path": "/home/debian/projects/my-project", "password": "temppwd" },
    { "name": "server", "target": "user@192.168.1.100",      "path": "/home/user/projects/my-project" }
  ]
}
```

Поля:
- `source` — локальный каталог-источник (по умолчанию `.`).
- `exclude` — дополнительные шаблоны исключений (к базовым).
- `hosts[]`:
  - `name` — метка (для `--host`).
  - `target` — `user@host`; для локального пути оставь `""`.
  - `path` — каталог назначения на удалённом хосте.
  - `password` — необязательно; если задан, используется `sshpass` (с `PubkeyAuthentication=no`).

## Базовые исключения

Всегда исключаются: `build/`, `.venv/`, `venv/`, `__pycache__/`, `.pio/`,
`node_modules/`, `*.local.json`, `*.log`, `.DS_Store`. Остальное (включая `.git/`
и незакоммиченные файлы) синхронизируется.

## Использование

```bash
# Сначала всегда пробный прогон
bash scripts/sync-projects.sh --dry-run

# Реальная синхронизация на все хосты
bash scripts/sync-projects.sh

# Только на один хост
bash scripts/sync-projects.sh --host bbb

# С удалением файлов, которых нет в источнике (осторожно!)
bash scripts/sync-projects.sh --delete
```

Опции: `--dry-run`, `--delete`, `--host NAME`, `--config PATH`, `-h`.

## Требования

- `rsync` на хосте-инициаторе и на всех целях.
- `sshpass` — только если в конфиге задан `password`:
  macOS `brew install hudochenkov/sshpass/sshpass`, Debian/Ubuntu `sudo apt install sshpass`.
- `python3` — для разбора JSON.
- SSH-доступ к целям (`StrictHostKeyChecking=accept-new` применяется автоматически).

## Порядок работы (безопасность)

1. `--dry-run` → просмотреть список изменений.
2. Убедиться, что направление верное (инициатор = источник).
3. Реальный прогон без `--delete`; `--delete` — только осознанно.
4. Для синхронизации в обратную сторону запусти скрипт **на другом хосте**.

## Проверка (выполнено)

Локальный прогон подтвердил копирование рабочих файлов и исключение
`*.local.json`, `*.log`, `build/`. Удалённый прогон требует доступного хоста
(на момент проверки BeagleBone был офлайн).
