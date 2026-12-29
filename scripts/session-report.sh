#!/usr/bin/env bash
# Session report helper: scaffold session journals and reports under docs/status/.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
STATUS_DIR="${PROJECT_ROOT}/docs/status"
SESSIONS_DIR="${STATUS_DIR}/sessions"
TEMPLATES_DIR="${PROJECT_ROOT}/.kilocode/skills/session-report/templates"

die() { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }

usage() {
  cat <<'EOF'
Usage: session-report.sh <command> [args]

Commands:
  new <slug>          Create docs/status/sessions/<date>-<slug>/journal.md
  files [base]        List added/modified/deleted files (working tree or vs base ref)
  close <slug> [base] Generate report.md for a session, with file lists
  status              List sessions and whether report.md exists
  -h, --help          Show this help
EOF
}

require_git() {
  command -v git >/dev/null 2>&1 || die "git is not installed"
  git -C "${PROJECT_ROOT}" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || die "${PROJECT_ROOT} is not a git work tree"
}

slugify() {
  printf '%s' "$1" \
    | tr '[:upper:]' '[:lower:]' \
    | tr -c 'a-z0-9._-' '-' \
    | sed -e 's/-\{1,\}/-/g' -e 's/^-//' -e 's/-$//'
}

render() {
  local tpl="$1" out="$2" session="$3" date="$4"
  [[ -f "${tpl}" ]] || die "template not found: ${tpl}"
  sed -e "s/{{SESSION}}/${session}/g" -e "s/{{DATE}}/${date}/g" "${tpl}" > "${out}"
}

resolve_session() {
  local arg="$1" d bn
  local -a matches=()
  shopt -s nullglob
  for d in "${SESSIONS_DIR}"/*/; do
    bn="$(basename "${d}")"
    [[ "${bn}" == "${arg}" || "${bn}" == *"-${arg}" ]] && matches+=("${d%/}")
  done
  shopt -u nullglob
  [[ ${#matches[@]} -gt 0 ]] || die "session not found: ${arg}"
  [[ ${#matches[@]} -eq 1 ]] || die "ambiguous session '${arg}': ${matches[*]}"
  printf '%s' "${matches[0]}"
}

# Emit normalized "LETTER<TAB>PATH" lines (A=added, M=modified, D=deleted).
emit_files() {
  local base="${1:-}"
  if [[ -n "${base}" ]]; then
    git -C "${PROJECT_ROOT}" diff --name-status "${base}...HEAD"
    return 0
  fi
  local line code path
  while IFS= read -r line; do
    [[ -z "${line}" ]] && continue
    code="${line:0:2}"
    path="${line:3}"
    case "${code}" in
      "??") printf 'A\t%s\n' "${path}" ;;
      "R"*|"C"*) printf 'A\t%s\n' "${path##* -> }" ;;
      "A"*) printf 'A\t%s\n' "${path}" ;;
      "D"*) printf 'D\t%s\n' "${path}" ;;
      "M"*|"T"*) printf 'M\t%s\n' "${path}" ;;
      *) printf 'M\t%s\n' "${path}" ;;
    esac
  done < <(git -C "${PROJECT_ROOT}" status --porcelain=v1 -uall)
}

cmd_new() {
  local slug="${1:-}"
  [[ -n "${slug}" ]] || die "slug is required (e.g. new dual-camera-ui)"
  slug="$(slugify "${slug}")"
  [[ -n "${slug}" ]] || die "slug is empty after normalization"
  local date="${SESSION_DATE:-$(date +%F)}"
  local id="${date}-${slug}"
  local dir="${SESSIONS_DIR}/${id}"
  [[ -e "${dir}" ]] && die "session already exists: ${dir}"
  mkdir -p "${dir}"
  render "${TEMPLATES_DIR}/journal.md" "${dir}/journal.md" "${id}" "${date}"
  info "created ${dir#"${PROJECT_ROOT}/"}/journal.md"
}

cmd_files() {
  local base="${1:-}"
  require_git
  local data
  data="$(emit_files "${base}")"
  local section letter label
  for section in A:Added M:Modified D:Deleted; do
    letter="${section%%:*}"
    label="${section##*:}"
    echo "${label}:"
    if [[ -n "${data}" ]]; then
      printf '%s\n' "${data}" | awk -F'\t' -v l="${letter}" '$1==l{print "  - "$2}'
    fi
    echo
  done
}

cmd_close() {
  local slug="${1:-}" base="${2:-}"
  [[ -n "${slug}" ]] || die "slug is required (e.g. close dual-camera-ui)"
  require_git
  local dir date id
  dir="$(resolve_session "${slug}")"
  id="$(basename "${dir}")"
  date="${SESSION_DATE:-$(date +%F)}"

  local data tmp
  data="$(emit_files "${base}")"
  tmp="$(mktemp)"
  {
    printf '%s\n' "${data}" | awk -F'\t' '$1=="A"{print "- "$2}'
    if [[ -z "${data}" ]] || ! printf '%s\n' "${data}" | awk -F'\t' '$1=="A"{found=1} END{exit !found}'; then
      echo "(none)"
    fi
  } > "${tmp}.added"
  {
    printf '%s\n' "${data}" | awk -F'\t' '$1=="M"{print "- "$2}'
    if [[ -z "${data}" ]] || ! printf '%s\n' "${data}" | awk -F'\t' '$1=="M"{found=1} END{exit !found}'; then
      echo "(none)"
    fi
  } > "${tmp}.modified"
  {
    printf '%s\n' "${data}" | awk -F'\t' '$1=="D"{print "- "$2}'
    if [[ -z "${data}" ]] || ! printf '%s\n' "${data}" | awk -F'\t' '$1=="D"{found=1} END{exit !found}'; then
      echo "(none)"
    fi
  } > "${tmp}.deleted"

  render "${TEMPLATES_DIR}/report.md" "${tmp}.rendered" "${id}" "${date}"
  awk -v a="${tmp}.added" -v m="${tmp}.modified" -v d="${tmp}.deleted" '
    /^\{\{ADDED\}\}$/    { while ((getline l < a) > 0) print l; close(a); next }
    /^\{\{MODIFIED\}\}$/ { while ((getline l < m) > 0) print l; close(m); next }
    /^\{\{DELETED\}\}$/  { while ((getline l < d) > 0) print l; close(d); next }
    { print }
  ' "${tmp}.rendered" > "${dir}/report.md"
  rm -f "${tmp}" "${tmp}.added" "${tmp}.modified" "${tmp}.deleted" "${tmp}.rendered"
  info "created ${dir#"${PROJECT_ROOT}/"}/report.md"
  info "update ${STATUS_DIR#"${PROJECT_ROOT}/"}/PROJECT_STATUS.md changelog"
}

cmd_status() {
  shopt -s nullglob
  local d bn found=0
  for d in "${SESSIONS_DIR}"/*/; do
    bn="$(basename "${d}")"
    [[ "${bn}" == ".gitkeep" ]] && continue
    found=1
    if [[ -f "${d}report.md" ]]; then
      printf '%s  (report: yes)\n' "${bn}"
    else
      printf '%s  (report: no)\n' "${bn}"
    fi
  done
  shopt -u nullglob
  [[ "${found}" == 1 ]] || info "no sessions yet"
}

main() {
  local cmd="${1:-}"
  case "${cmd}" in
    new) shift; cmd_new "$@" ;;
    files) shift; cmd_files "$@" ;;
    close) shift; cmd_close "$@" ;;
    status) shift; cmd_status "$@" ;;
    -h|--help|"") usage ;;
    *) die "unknown command: ${cmd} (try --help)" ;;
  esac
}

main "$@"
