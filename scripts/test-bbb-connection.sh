#!/usr/bin/env bash
set -euo pipefail

# Проверка доступа к BeagleBone Black: SSH + запись/чтение файла.
# Пароль/хост берутся из конфига скилла (файл не коммитится).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG="${SCRIPT_DIR}/../.kilocode/skills/remote-dev-connection/bbb-connection.json"

if ! command -v sshpass >/dev/null 2>&1; then
    echo "ERROR: sshpass не установлен (macOS: brew install hudochenkov/sshpass/sshpass)" >&2
    exit 1
fi

if [[ ! -f "${CONFIG}" ]]; then
    echo "ERROR: нет ${CONFIG}. Скопируй remote_dev-connection.example.json -> bbb-connection.json" >&2
    exit 1
fi

HOST="$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['user']+'@'+json.load(open(sys.argv[1]))['host'])" "${CONFIG}")"
PASSWORD="$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['password'])" "${CONFIG}")"

SSH_OPTS=(-q -T -o PubkeyAuthentication=no -o PreferredAuthentications=password -o StrictHostKeyChecking=accept-new)

echo "Testing SSH connection to ${HOST}..."
sshpass -p "${PASSWORD}" ssh "${SSH_OPTS[@]}" "${HOST}" "hostname && whoami"
echo "OK: SSH authentication"

echo "Writing probe file..."
sshpass -p "${PASSWORD}" ssh "${SSH_OPTS[@]}" "${HOST}" "printf 'hello from host\n' > /tmp/remote_dev_probe.txt"

echo "Reading probe file..."
OUT="$(sshpass -p "${PASSWORD}" ssh "${SSH_OPTS[@]}" "${HOST}" "cat /tmp/remote_dev_probe.txt")"
echo "  remote: ${OUT}"
[[ "${OUT}" == "hello from host" ]] || { echo "ERROR: несовпадение содержимого" >&2; exit 1; }

sshpass -p "${PASSWORD}" ssh "${SSH_OPTS[@]}" "${HOST}" "rm -f /tmp/remote_dev_probe.txt"
echo "All checks passed."
