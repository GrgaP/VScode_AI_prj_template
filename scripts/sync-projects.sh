#!/usr/bin/env bash
set -euo pipefail

# Sync the project working copy to remote hosts over rsync.
# The initiating host is the source; targets come from a JSON config.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_CONFIG="${SCRIPT_DIR}/../.kilocode/skills/sync-projects/sync-hosts.json"
CONFIG="${SYNC_CONFIG:-$DEFAULT_CONFIG}"

DRY_RUN=()
DELETE=()
ONLY_HOST=""

die() { echo "ERROR: $*" >&2; exit 1; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN+=(--dry-run --itemize-changes); shift ;;
    --delete)  DELETE+=(--delete); shift ;;
    --host)    ONLY_HOST="${2:?host name required}"; shift 2 ;;
    --config)  CONFIG="${2:?config path required}"; shift 2 ;;
    -h|--help) echo "Usage: $0 [--dry-run] [--delete] [--host NAME] [--config PATH]"; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
done

command -v rsync >/dev/null 2>&1 || die "rsync is not installed"
command -v python3 >/dev/null 2>&1 || die "python3 is not installed (required for JSON parsing)"
[[ -f "${CONFIG}" ]] || die "config ${CONFIG} not found. Copy sync-hosts.example.json -> sync-hosts.json"

SOURCE="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("source","."))' "${CONFIG}")"
SOURCE="${SOURCE%/}/"

EXCLUDES=(--exclude="build/" --exclude=".venv/" --exclude="venv/" \
  --exclude="__pycache__/" --exclude=".pio/" --exclude="node_modules/" \
  --exclude="*.local.json" --exclude="*.log" --exclude=".DS_Store" \
  --exclude="*-connection.json" --exclude="sync-hosts.json")
while IFS= read -r e; do
  [[ -n "${e}" ]] && EXCLUDES+=("--exclude=${e}")
done < <(python3 -c 'import json,sys; [print(e) for e in json.load(open(sys.argv[1])).get("exclude",[])]' "${CONFIG}")

sync_host() {
  local name="$1" target="$2" path="$3" password="$4" proxy="$5" port="$6"
  if [[ -n "${ONLY_HOST}" && "${name}" != "${ONLY_HOST}" ]]; then return 0; fi
  local dest
  if [[ -z "${target}" ]]; then
    dest="${path}"
  else
    dest="${target}:${path}"
  fi
  local -a cmd
  if [[ -n "${target}" ]]; then
    local ssh_cmd="ssh -o StrictHostKeyChecking=accept-new"
    [[ -n "${password}" ]] && ssh_cmd+=" -o PubkeyAuthentication=no -o PreferredAuthentications=password"
    [[ -n "${proxy}" ]] && ssh_cmd+=" -o ProxyJump=${proxy}"
    [[ -n "${port}" ]] && ssh_cmd+=" -p ${port}"
    if [[ -n "${password}" ]]; then
      command -v sshpass >/dev/null 2>&1 || die "sshpass required for host ${name}"
      cmd=(sshpass -p "${password}" rsync -avz "${DRY_RUN[@]+"${DRY_RUN[@]}"}" \
        "${DELETE[@]+"${DELETE[@]}"}" "${EXCLUDES[@]}" -e "${ssh_cmd}")
    else
      cmd=(rsync -avz "${DRY_RUN[@]+"${DRY_RUN[@]}"}" \
        "${DELETE[@]+"${DELETE[@]}"}" "${EXCLUDES[@]}" -e "${ssh_cmd}")
    fi
  else
    cmd=(rsync -avz "${DRY_RUN[@]+"${DRY_RUN[@]}"}" "${DELETE[@]+"${DELETE[@]}"}" "${EXCLUDES[@]}")
  fi
  echo "==> ${name}: ${SOURCE} -> ${dest}/"
  "${cmd[@]}" "${SOURCE}" "${dest}/"
}

while IFS=$'\x1f' read -r name target path password proxy port; do
  [[ -n "${name}" ]] && sync_host "${name}" "${target}" "${path}" "${password}" "${proxy}" "${port}"
done < <(python3 -c '
import json,sys
for h in json.load(open(sys.argv[1])).get("hosts",[]):
    print(*[h.get("name",""),h["target"],h["path"],str(h.get("password","")),h.get("proxy_jump",""),str(h.get("port",""))], sep=chr(31))
' "${CONFIG}")

echo "Done."
