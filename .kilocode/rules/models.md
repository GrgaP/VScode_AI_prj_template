# Роли моделей Kilo Code

Рекомендации, какие модели использовать в режимах агента, и как они закреплены
технически. Все роли используют провайдер **`routerai`**. Назначение ролей —
**карта `agent`** в `.kilo/kilo.jsonc` (для базовых режимов) и агенты
`.kilo/agent/*.md` (для спец-ролей).

> **Важно:** top-level `model` и `small_model` в проектном конфиге **не
> задаются** — они остаются из личного глобального конфига
> (`~/.config/kilo/kilo.jsonc`). Если продублировать их в проекте, значение
> перекроет глобальное, и Kilo предупредит о конфликте при сохранении глобальных
> настроек. Поэтому режимы закрепляются через `agent.<name>.model`.

## Таблица ролей

| Задача / режим | Модель | `provider/model` | Reasoning |
| --- | --- | --- | --- |
| Code / Plan / Debug (реализация, планирование, отладка) | DeepSeek V4.1 Flash | `routerai/deepseek/deepseek-v4.1-flash` | `high` / `max` |
| CR + теоретические рассуждения (ревью, архитектура, анализ) | DeepSeek V4 Pro | `routerai/deepseek/deepseek-v4-pro` | `high` / `max` |
| Графические/визуальные данные (скриншоты UI, кадры, схемы, сканы) | DeepSeek V4 Flash Vision Exp | `routerai/deepseek/deepseek-v4-flash-vision-exp` | `low` / `medium` |
| Заголовки и короткие сводки (`small_model`) | Qwen3.8 Flash | `routerai/qwen/qwen3.8-flash` | `none` |

## Как это применено в проекте

- **Базовые режимы** (Code / Plan / Debug) закреплены в `.kilo/kilo.jsonc` картой
  `agent`:
  `"code": { "model": "routerai/deepseek/deepseek-v4.1-flash", "variant": "high" }`.
  Ключи `plan` и `architect` заданы оба: фактический слаг зависит от версии Kilo
  (сверить на вкладке Agents или командой `/agents`); лишний ключ игнорируется.
- **CR и теория** — агент `.kilo/agent/cr.md`
  (`model: routerai/deepseek/deepseek-v4-pro`).
- **Визуал** — агент `.kilo/agent/vision.md`
  (`model: routerai/deepseek/deepseek-v4-flash-vision-exp`).
- **Значение по умолчанию** (поле `model`) берётся из глобального конфига и не
  переопределяется проектом.

## Оркестратор

Режим-оркестратор помечен как **deprecated** и в работе не используется. Для
параллельной работы вместо него применяется **Agent Manager** (отдельные
worktree/сессии), а для последовательной — обычный Code на Flash.

## Варианты рассуждений (reasoning variant)

Модели поддерживают несколько уровней (`none` / `low` / `medium` / `high` /
`max`). Для агента их можно задать полем `variant` в карте `agent` (например,
`"variant": "high"`) или переключить в UI/CLI при выборе модели. Ориентир: код,
ревью и архитектура — `high` / `max`; визуал и рутина — `low` / `medium`.

## Провайдер

Все роли используют провайдер **`routerai`** (объявлен в глобальном
`~/.config/kilo/kilo.jsonc`, baseURL `https://routerai.ru/api/v1`). Доступные
id: `routerai/deepseek/deepseek-v4-pro`, `routerai/deepseek/deepseek-v4.1-flash`,
`routerai/deepseek/deepseek-v4-flash-vision-exp`, `routerai/qwen/qwen3.8-flash`,
`routerai/qwen/qwen3-coder-next`.

Если нужен переносимый вариант без своего провайдера, замени префикс на шлюз
`kilo` (`kilo/deepseek/...`) — модели те же.

## Запасные варианты для визуала

Если `deepseek-v4-flash-vision-exp` недоступен (experimental), на `routerai`
подходит `routerai/qwen/qwen3.8-flash` (есть вход изображения). Через шлюз
`kilo` доступны также `qwen/qwen3-vl-235b-a22b-instruct`,
`google/gemini-3.5-flash`, `anthropic/claude-sonnet-5`.

## Как сменить модель

- В текущей сессии: команда `/models` (или `<leader>m`).
- Для базового режима: карта `agent.<name>.model` в `.kilo/kilo.jsonc`.
- Для спец-роли: поле `model:` в соответствующем `.kilo/agent/*.md`.
- Для всех сессий на машине: поле `model` в `~/.config/kilo/kilo.jsonc`.
