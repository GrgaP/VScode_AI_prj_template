#!/usr/bin/env bash
set -euo pipefail

# Sync Kilo Code chat history between hosts over ssh/rsync.
#
# Chats live in ~/.local/share/kilo (a SQLite database kilo.db plus the
# storage/session_* side files). This performs a *union merge*: nothing is
# deleted, missing rows are added, and shared rows are refreshed only when the
# source copy is newer. Secrets (auth.json, the keyring and the
# credential/account tables) are never transferred.
#
# Usage: sync-kilo-chats.sh [pull|push] [--dry-run] [--host NAME] [--config PATH]
#   pull (default) - remote chats -> local database
#   push           - local chats  -> remote database
#
# Hosts come from the sync-projects config (name/target/password/proxy_jump/port);
# an optional "kilo_data" field overrides the remote Kilo data dir
# (default: ~/.local/share/kilo). Requires sqlite3, rsync and python3 on both
# sides. Close Kilo Code before merging so it does not hold the database busy.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DEFAULT_CONFIG="${PROJECT_ROOT}/.kilocode/skills/sync-projects/sync-hosts.json"
CONFIG="${KILO_CHATS_CONFIG:-${SYNC_CONFIG:-$DEFAULT_CONFIG}}"
MERGE_PY="${SCRIPT_DIR}/merge-kilo-db.py"
LOCAL_KILO="${KILO_DATA:-${HOME}/.local/share/kilo}"
REMOTE_KILO_REL=".local/share/kilo"
SIDE_DIRS=(session-visibility session_diff session_diff_base)

MODE="pull"
DRY_RUN=0
ONLY_HOST=""
SSH_OPTS=()
SSH_PREFIX=()
TMP_DIR=""

die() { echo "ERROR: $*" >&2; exit 1; }
cleanup() { [[ -n "${TMP_DIR}" ]] && rm -rf "${TMP_DIR}"; }
trap cleanup EXIT

usage() { sed -n '3,18p' "$0" | sed 's/^# \{0,1\}//'; }

while [[ $# -gt 0 ]]; do
    case "$1" in
        pull | push) MODE="$1"; shift ;;
        --dry-run) DRY_RUN=1; shift ;;
        --host) ONLY_HOST="${2:?host name required}"; shift 2 ;;
        --config) CONFIG="${2:?config path required}"; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) die "unknown argument: $1" ;;
    esac
done

command -v rsync >/dev/null 2>&1 || die "rsync is not installed"
command -v python3 >/dev/null 2>&1 || die "python3 is not installed"
command -v sqlite3 >/dev/null 2>&1 || die "sqlite3 is not installed"
[[ -f "${MERGE_PY}" ]] || die "merge script not found: ${MERGE_PY}"
[[ -f "${CONFIG}" ]] || die "config ${CONFIG} not found (copy sync-hosts.example.json)"
[[ -f "${LOCAL_KILO}/kilo.db" ]] || die "local Kilo database not found: ${LOCAL_KILO}/kilo.db"

setup_ssh() {
    local password="$1" proxy="$2" port="$3"
    SSH_OPTS=(-o StrictHostKeyChecking=accept-new)
    [[ -n "${password}" ]] && SSH_OPTS+=(-o PubkeyAuthentication=no -o PreferredAuthentications=password)
    [[ -n "${proxy}" ]] && SSH_OPTS+=(-o "ProxyJump=${proxy}")
    [[ -n "${port}" ]] && SSH_OPTS+=(-p "${port}")
    SSH_PREFIX=()
    if [[ -n "${password}" ]]; then
        command -v sshpass >/dev/null 2>&1 || die "sshpass is required for password auth"
        SSH_PREFIX=(sshpass -p "${password}")
    fi
}

ssh_run() { # target remote_command
    "${SSH_PREFIX[@]+"${SSH_PREFIX[@]}"}" ssh "${SSH_OPTS[@]+"${SSH_OPTS[@]}"}" "$1" "$2"
}

rsync_run() { # source destination
    local -a cmd=("${SSH_PREFIX[@]+"${SSH_PREFIX[@]}"}" rsync -az --partial -e "ssh ${SSH_OPTS[*]}")
    [[ "${DRY_RUN}" -eq 1 ]] && cmd+=(--dry-run --itemize-changes)
    cmd+=("$1" "$2")
    echo "    rsync: $1 -> $2"
    "${cmd[@]}"
}

do_pull() { # name target remote_kilo
    local name="$1" target="$2" rkilo="$3"
    ssh_run "${target}" "test -f '${rkilo}/kilo.db'" || die "[${name}] remote database not found: ${rkilo}/kilo.db"
    TMP_DIR="$(mktemp -d)"
    local rsnap="/tmp/kilo-chats-snapshot.db"
    echo "    snapshot: ${target}:${rkilo}/kilo.db"
    ssh_run "${target}" "rm -f '${rsnap}' && sqlite3 '${rkilo}/kilo.db' \"VACUUM INTO '${rsnap}'\""
    rsync_run "${target}:${rsnap}" "${TMP_DIR}/kilo-remote.db"
    ssh_run "${target}" "rm -f '${rsnap}'" || true
    local d
    for d in "${SIDE_DIRS[@]}"; do
        if ssh_run "${target}" "test -d '${rkilo}/storage/${d}'"; then
            rsync_run "${target}:${rkilo}/storage/${d}/" "${LOCAL_KILO}/storage/${d}/"
        fi
    done
    if [[ "${DRY_RUN}" -eq 1 ]]; then
        echo "    [dry-run] merge remote -> local: ${LOCAL_KILO}/kilo.db"
    else
        echo "    merge remote -> local:"
        python3 "${MERGE_PY}" "${LOCAL_KILO}/kilo.db" "${TMP_DIR}/kilo-remote.db" | sed 's/^/      /'
    fi
}

do_push() { # name target remote_kilo
    local name="$1" target="$2" rkilo="$3"
    ssh_run "${target}" "test -f '${rkilo}/kilo.db'" || die "[${name}] remote database not found: ${rkilo}/kilo.db"
    TMP_DIR="$(mktemp -d)"
    local lsnap="${TMP_DIR}/kilo-local.db"
    local rtmp="/tmp/kilo-chats-push"
    local rsnap="${rtmp}/kilo-local.db"
    echo "    snapshot: local ${LOCAL_KILO}/kilo.db"
    sqlite3 "${LOCAL_KILO}/kilo.db" "VACUUM INTO '${lsnap}'"
    ssh_run "${target}" "rm -rf '${rtmp}' && mkdir -p '${rtmp}'"
    rsync_run "${lsnap}" "${target}:${rsnap}"
    rsync_run "${MERGE_PY}" "${target}:${rtmp}/merge-kilo-db.py"
    local d
    for d in "${SIDE_DIRS[@]}"; do
        [[ -d "${LOCAL_KILO}/storage/${d}" ]] && rsync_run "${LOCAL_KILO}/storage/${d}/" "${target}:${rkilo}/storage/${d}/"
    done
    if [[ "${DRY_RUN}" -eq 1 ]]; then
        echo "    [dry-run] merge local -> remote: ${target}:${rkilo}/kilo.db"
    else
        echo "    merge local -> remote:"
        ssh_run "${target}" "python3 '${rtmp}/merge-kilo-db.py' '${rkilo}/kilo.db' '${rsnap}'" | sed 's/^/      /'
    fi
    ssh_run "${target}" "rm -rf '${rtmp}'" || true
}

sync_host() { # name target password proxy port kilo_data
    local name="$1" target="$2" password="$3" proxy="$4" port="$5" kilo_data="$6"
    [[ -n "${ONLY_HOST}" && "${name}" != "${ONLY_HOST}" ]] && return 0
    setup_ssh "${password}" "${proxy}" "${port}"
    local rkilo
    if [[ -n "${kilo_data}" ]]; then
        rkilo="${kilo_data}"
    else
        local rhome
        rhome="$(ssh_run "${target}" 'printf %s "$HOME"')"
        rkilo="${rhome}/${REMOTE_KILO_REL}"
    fi
    echo "==> ${name} (${MODE}): ${target}:${rkilo}"
    if [[ "${MODE}" == "pull" ]]; then
        do_pull "${name}" "${target}" "${rkilo}"
    else
        do_push "${name}" "${target}" "${rkilo}"
    fi
}

while IFS=$'\x1f' read -r name target password proxy port kilo_data; do
    [[ -n "${name}" ]] && sync_host "${name}" "${target}" "${password}" "${proxy}" "${port}" "${kilo_data}"
done < <(python3 -c '
import json,sys
for h in json.load(open(sys.argv[1])).get("hosts",[]):
    print(*[h.get("name",""),h["target"],str(h.get("password","")),h.get("proxy_jump",""),
            str(h.get("port","")),h.get("kilo_data","")], sep=chr(31))
' "${CONFIG}")

echo "Done. Restart Kilo Code to pick up merged sessions."
