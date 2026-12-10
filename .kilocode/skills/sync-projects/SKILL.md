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
    { "name": "bbb",    "target": "debian@192.168.59.123", "path": "/home/debian/projects/my-project", "password": "temppwd", "proxy_jump": "user@127.0.0.1:2223", "port": 22 },
    { "name": "server", "target": "user@192.168.1.100",    "path": "/home/user/projects/my-project" }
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
  - `proxy_jump` — необязательно; SSH `ProxyJump` (`[user@]host[:port]`), если цель доступна только через промежуточный хост/туннель.
  - `port` — необязательно; порт SSH цели (по умолчанию 22).

## Базовые исключения

Всегда исключаются: `build/`, `.venv/`, `venv/`, `__pycache__/`, `.pio/`,
`node_modules/`, `*.local.json`, `*.log`, `.DS_Store`, а также секреты
`*-connection.json` и `sync-hosts.json` (шаблоны `*.example.json` синхронизируются).
Остальное (включая `.git/` и незакоммиченные файлы) синхронизируется.

## Туннель / промежуточный хост (No route to host)

Если цель не маршрутизируется напрямую (например, процесс работает в
ограниченной сети, а плата доступна только через промежуточный хост или
локальный SSH-туннель), задай `proxy_jump` — используется `ssh -o ProxyJump`.

Пример: на хосте поднят туннель `127.0.0.1:2223 → на машину в сети платы`, и
эта машина видит `192.168.59.123:22`:

```json
{ "name": "bbb", "target": "debian@192.168.59.123", "path": "/home/debian/VScode_AI_prj_template",
  "password": "temppwd", "proxy_jump": "user@127.0.0.1:2223" }
```

`ProxyJump`-хост аутентифицируется по ключу, финальный хост — по паролю (sshpass).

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
