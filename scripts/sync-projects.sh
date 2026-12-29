#!/usr/bin/env bash
set -euo pipefail

# Sync the project working copy to remote hosts over rsync.
# The initiating host is the source; targets come from a JSON config.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DEFAULT_CONFIG="${PROJECT_ROOT}/.kilocode/skills/sync-projects/sync-hosts.json"
CONFIG="${SYNC_CONFIG:-$DEFAULT_CONFIG}"

DRY_RUN=()
DELETE=()
ONLY_HOST=""
PULL=0

die() { echo "ERROR: $*" >&2; exit 1; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN+=(--dry-run --itemize-changes); shift ;;
    --delete)  DELETE+=(--delete); shift ;;
    --pull)    PULL=1; shift ;;
    --host)    ONLY_HOST="${2:?host name required}"; shift 2 ;;
    --config)  CONFIG="${2:?config path required}"; shift 2 ;;
    -h|--help) echo "Usage: $0 [--dry-run] [--delete] [--pull] [--host NAME] [--config PATH]"; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
done

command -v rsync >/dev/null 2>&1 || die "rsync is not installed"
command -v python3 >/dev/null 2>&1 || die "python3 is not installed (required for JSON parsing)"
[[ -f "${CONFIG}" ]] || die "config ${CONFIG} not found. Copy sync-hosts.example.json -> sync-hosts.json"

# Resolve the source relative to the project root (where the script lives),
# not the current working directory, so the worktree's script always syncs
# the worktree and the main checkout's script always syncs main.
SRC_CFG="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("source","."))' "${CONFIG}")"
if [[ "${SRC_CFG}" = /* ]]; then
  SOURCE="${SRC_CFG}"
else
  SOURCE="${PROJECT_ROOT}/${SRC_CFG}"
fi
[[ -d "${SOURCE}" ]] || die "source directory ${SOURCE} not found"
SOURCE="$(cd "${SOURCE}" && pwd)/"

EXCLUDES=(--exclude="build/" --exclude=".venv/" --exclude="venv/" \
  --exclude="__pycache__/" --exclude=".pio/" --exclude="node_modules/" \
  --exclude="*.local.json" --exclude="*.log" --exclude=".DS_Store" \
  --exclude="*-connection.json" --exclude="sync-hosts.json" \
  --exclude=".kilo/worktrees/" --exclude=".kilo/agent-manager.json" \
  --exclude=".mypy_cache/" --exclude=".pytest_cache/" --exclude=".ruff_cache/")
while IFS= read -r e; do
  [[ -n "${e}" ]] && EXCLUDES+=("--exclude=${e}")
done < <(python3 -c 'import json,sys; [print(e) for e in json.load(open(sys.argv[1])).get("exclude",[])]' "${CONFIG}")

# A linked git worktree stores .git as a pointer *file*, while a normal
# checkout has a .git *directory*. Copying that file over a destination repo
# makes rsync fail (cannot replace a non-empty directory). Skip it so a
# worktree sync transfers the working tree without clobbering the target .git.
# Pulls skip remote .git for the same reason (never pull git metadata).
if [[ -f "${SOURCE}.git" || "${PULL}" == 1 ]]; then
  EXCLUDES+=(--exclude="/.git")
fi

sync_host() {
  local name="$1" target="$2" path="$3" password="$4" proxy="$5" port="$6"
  if [[ -n "${ONLY_HOST}" && "${name}" != "${ONLY_HOST}" ]]; then return 0; fi

  local ssh_cmd="ssh -o StrictHostKeyChecking=accept-new"
  [[ -n "${password}" ]] && ssh_cmd+=" -o PubkeyAuthentication=no -o PreferredAuthentications=password"
  [[ -n "${proxy}" ]] && ssh_cmd+=" -o ProxyJump=${proxy}"
  [[ -n "${port}" ]] && ssh_cmd+=" -p ${port}"

  local -a rsync_bin=(rsync -avz)
  if [[ -n "${password}" ]]; then
    command -v sshpass >/dev/null 2>&1 || die "sshpass required for host ${name}"
    rsync_bin=(sshpass -p "${password}" rsync -avz)
  fi
  local -a cmd=("${rsync_bin[@]}" "${DRY_RUN[@]+"${DRY_RUN[@]}"}" \
    "${DELETE[@]+"${DELETE[@]}"}" "${EXCLUDES[@]}")
  # On pull, never overwrite a local file that is newer than the remote one,
  # so a reverse sync cannot silently revert newer local work.
  [[ "${PULL}" == 1 ]] && cmd+=(--update)
  [[ -n "${target}" ]] && cmd+=(-e "${ssh_cmd}")

  local src dst
  if [[ "${PULL}" == 1 && -n "${target}" ]]; then
    src="${target}:${path}/"
    dst="${SOURCE}"
    echo "==> ${name} (pull): ${src} -> ${dst}"
  elif [[ -z "${target}" ]]; then
    src="${SOURCE}"
    dst="${path}/"
    echo "==> ${name}: ${src} -> ${dst}"
  else
    src="${SOURCE}"
    dst="${target}:${path}/"
    echo "==> ${name}: ${src} -> ${dst}"
  fi
  "${cmd[@]}" "${src}" "${dst}"
}

while IFS=$'\x1f' read -r name target path password proxy port; do
  [[ -n "${name}" ]] && sync_host "${name}" "${target}" "${path}" "${password}" "${proxy}" "${port}"
done < <(python3 -c '
import json,sys
for h in json.load(open(sys.argv[1])).get("hosts",[]):
    print(*[h.get("name",""),h["target"],h["path"],str(h.get("password","")),h.get("proxy_jump",""),str(h.get("port",""))], sep=chr(31))
' "${CONFIG}")

echo "Done."
