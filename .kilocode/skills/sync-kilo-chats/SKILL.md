---
name: sync-kilo-chats
description: Синхронизация истории чатов Kilo Code между хостами по SSH (union-merge SQLite-базы kilo.db, без потери данных). Триггеры: "синхронизируй чаты", "перенеси историю Kilo", "объедини чаты между ПК", "sync-kilo-chats".
---

# Скилл sync-kilo-chats

Переносит историю чатов Kilo Code между двумя машинами по SSH с **объединением**
(union-merge), а не перезаписью: ничего не удаляется, недостающие записи
добавляются, общие — обновляются, только если копия-источник новее.

Скрипты: `scripts/sync-kilo-chats.sh` (оркестрация ssh/rsync) и
`scripts/merge-kilo-db.py` (слияние баз).

## Где хранятся чаты

Kilo Code держит всю историю в одном каталоге `~/.local/share/kilo`
(одинаково на Linux и macOS):

- **`kilo.db`** — SQLite-база: проекты, сессии, сообщения, части, todo и т.д.
  Сессии/сообщения имеют ULID-id, у сессий есть `time_created`/`time_updated`.
- `storage/session-visibility`, `storage/session_diff`, `storage/session_diff_base`
  — боковые JSON-файлы (видимость сессий, диффы).

**Секреты никогда не переносятся:** `auth.json`, системный keyring и таблицы
`credential`/`account`/`account_state`/`control_account`. Служебные таблицы версии
схемы (`migration`, `data_migration`) тоже не сливаются — у каждой машины своя.
Не переносятся также `log/`, `cache/`, `snapshot/`, `worktree-pool/`, `repos/`,
`tool-output/` и локальные блокировки.

## Как это работает

1. **Снимок** базы-источника делается консистентно через `VACUUM INTO`
   (безопасно при WAL, не рвёт файл).
2. **rsync** переносит снимок и боковые `storage/session_*` на приёмник.
3. **Слияние** (`merge-kilo-db.py`): `ATTACH` снимка к локальной `kilo.db` и
   построчный union по первичному ключу — `INSERT` отсутствующих,
   `ON CONFLICT ... DO UPDATE` для таблиц с `time_updated`, если источник новее.
   Операция **аддитивная и идемпотентная**.

## Конфигурация

Хосты берутся из того же файла, что и `sync-projects`
(`.kilocode/skills/sync-projects/sync-hosts.json`). Используются поля
`name`/`target`/`password`/`proxy_jump`/`port`; каталог Kilo на удалённой машине
по умолчанию `~/.local/share/kilo` (можно переопределить полем `kilo_data`):

```json
{
  "hosts": [
    { "name": "mbp", "target": "user@192.168.1.50", "kilo_data": "/Users/user/.local/share/kilo" }
  ]
}
```

## Использование

```bash
# Сначала — пробный прогон (ничего не меняет):
bash scripts/sync-kilo-chats.sh pull --dry-run

# Забрать чаты с удалённого хоста в локальную базу (по умолчанию pull):
bash scripts/sync-kilo-chats.sh pull

# Отправить локальные чаты на удалённый хост (merge на удалённой стороне):
bash scripts/sync-kilo-chats.sh push

# Только один хост:
bash scripts/sync-kilo-chats.sh pull --host mbp
```

Опции: `pull|push`, `--dry-run`, `--host NAME`, `--config PATH`, `-h`.

## Безопасность и ограничения

- **Закройте Kilo Code** на обеих машинах перед слиянием: база должна быть не
  занята; после слияния перезапустите Kilo, чтобы он увидел новые сессии.
- **Одинаковый абсолютный путь проекта.** `project.id` — хэш пути worktree, поэтому
  сессии сойдутся в один проект, только если репозиторий лежит по одному и тому же
  пути на обеих машинах. При разных путях сессии попадут в разные проекты.
- Слияние не удаляет и не «откатывает» — локальные чаты сохраняются всегда.
- Секреты и учётные данные остаются у каждой машины свои; при первом запуске на
  новой машине авторизуйтесь в Kilo как обычно.

## Требования

- `sqlite3`, `rsync`, `python3` на обеих машинах;
- `sshpass` — только если в конфиге хоста задан `password`;
- SSH-доступ к цели (`StrictHostKeyChecking=accept-new` применяется автоматически);
- при недоступности напрямую — `proxy_jump` (см. скилл `sync-projects`).
