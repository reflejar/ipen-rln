#!/usr/bin/env bash
# Pruebas de scripts/heartbeat.sh. No toca GitHub: usa un remoto bare local.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HEARTBEAT="${SCRIPT_DIR}/heartbeat.sh"
PASS=0
FAIL=0

ok()    { echo "  ok  $1"; PASS=$((PASS + 1)); }
bad()   { echo "  FAIL $1"; FAIL=$((FAIL + 1)); }
check() { if [[ "$2" == "$3" ]]; then ok "$1"; else bad "$1 (esperado '$3', obtenido '$2')"; fi; }

# Crea $1/remote.git (bare) y $1/work (clon de trabajo con 1 commit base)
setup_repo() {
  local dir="$1"
  mkdir -p "$dir"
  git init --bare -q "$dir/remote.git"
  git init -q -b main "$dir/work"
  git -C "$dir/work" config user.name t
  git -C "$dir/work" config user.email t@t
  git -C "$dir/work" remote add origin "$dir/remote.git"
  echo "# base" > "$dir/work/README.md"
  git -C "$dir/work" add README.md
  git -C "$dir/work" commit -qm base
  git -C "$dir/work" push -q origin main
}

# Corre el heartbeat en $1. Extra de entorno por parámetros KEY=VALUE.
run_hb() {
  local dir="$1"; shift
  ( cd "$dir" && env "$@" bash "$HEARTBEAT" ) >"$dir/hb.out" 2>&1
  echo $?
}

count_remote_commits() { git -C "$1/remote.git" rev-list --count main; }
count_entries()       { grep -cE '^## [0-9]{4}-[0-9]{2}-[0-9]{2}' "$1" 2>/dev/null || echo 0; }

TMP="$(mktemp -d "${TMPDIR:-/tmp}/hb-test.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

# t1: sin CHANGELOG, crea archivo, comitea y pushea
setup_repo "$TMP/t1"
rc="$(run_hb "$TMP/t1/work" MAX_AGE_DAYS=25)"
check "t1 exit 0" "$rc" "0"
check "t1 crea CHANGELOG.md" "$([[ -f "$TMP/t1/work/CHANGELOG.md" ]] && echo si || echo no)" "si"
check "t1 una entrada" "$(count_entries "$TMP/t1/work/CHANGELOG.md")" "1"
check "t1 commit pusheado al remoto" "$(count_remote_commits "$TMP/t1")" "2"

# t2: segunda corrida el mismo día no agrega nada
rc="$(run_hb "$TMP/t1/work" MAX_AGE_DAYS=25)"
check "t2 exit 0" "$rc" "0"
check "t2 sigue habiendo una entrada" "$(count_entries "$TMP/t1/work/CHANGELOG.md")" "1"
check "t2 no hay commit nuevo" "$(count_remote_commits "$TMP/t1")" "2"

# t3: entrada vieja (40 días) -> agrega la de hoy
setup_repo "$TMP/t3"
OLD="$(date -u -d '-40 days' +%Y-%m-%d)"
printf '# Changelog\n\n## %s — vieja\n' "$OLD" > "$TMP/t3/work/CHANGELOG.md"
git -C "$TMP/t3/work" add CHANGELOG.md
git -C "$TMP/t3/work" commit -qm changelog
git -C "$TMP/t3/work" push -q origin main
rc="$(run_hb "$TMP/t3/work" MAX_AGE_DAYS=25)"
check "t3 exit 0" "$rc" "0"
check "t3 dos entradas" "$(count_entries "$TMP/t3/work/CHANGELOG.md")" "2"
check "t3 última entrada es hoy" \
  "$(grep -oE '^## [0-9]{4}-[0-9]{2}-[0-9]{2}' "$TMP/t3/work/CHANGELOG.md" | tail -n1 | awk '{print $2}')" \
  "$(date -u +%Y-%m-%d)"
check "t3 commit pusheado" "$(count_remote_commits "$TMP/t3")" "3"

# t4: DRY_RUN no escribe ni comitea
setup_repo "$TMP/t4"
rc="$(run_hb "$TMP/t4/work" MAX_AGE_DAYS=25 DRY_RUN=1)"
check "t4 exit 0" "$rc" "0"
check "t4 no crea archivo" "$([[ -f "$TMP/t4/work/CHANGELOG.md" ]] && echo si || echo no)" "no"
check "t4 no comitea" "$(count_remote_commits "$TMP/t4")" "1"

# t5: umbral configurable — entrada de 10 días con MAX_AGE_DAYS=5 -> agrega
setup_repo "$TMP/t5"
REC="$(date -u -d '-10 days' +%Y-%m-%d)"
printf '# Changelog\n\n## %s — reciente\n' "$REC" > "$TMP/t5/work/CHANGELOG.md"
git -C "$TMP/t5/work" add CHANGELOG.md
git -C "$TMP/t5/work" commit -qm changelog
git -C "$TMP/t5/work" push -q origin main
rc="$(run_hb "$TMP/t5/work" MAX_AGE_DAYS=5)"
check "t5 exit 0" "$rc" "0"
check "t5 dos entradas" "$(count_entries "$TMP/t5/work/CHANGELOG.md")" "2"

# t6: entrada de 10 días con MAX_AGE_DAYS=25 -> no toca nada
setup_repo "$TMP/t6"
REC6="$(date -u -d '-10 days' +%Y-%m-%d)"
printf '# Changelog\n\n## %s — reciente\n' "$REC6" > "$TMP/t6/work/CHANGELOG.md"
git -C "$TMP/t6/work" add CHANGELOG.md
git -C "$TMP/t6/work" commit -qm changelog
git -C "$TMP/t6/work" push -q origin main
rc="$(run_hb "$TMP/t6/work" MAX_AGE_DAYS=25)"
check "t6 exit 0" "$rc" "0"
check "t6 una sola entrada" "$(count_entries "$TMP/t6/work/CHANGELOG.md")" "1"
check "t6 sin commit nuevo" "$(count_remote_commits "$TMP/t6")" "2"

# t7: el encabezado generado no trae backslashes escapados
setup_repo "$TMP/t7"
run_hb "$TMP/t7/work" MAX_AGE_DAYS=25 >/dev/null
check "t7 encabezado sin backslash" \
  "$(grep -c '\\`' "$TMP/t7/work/CHANGELOG.md")" "0"
check "t7 referencia al script" \
  "$(grep -c '^`scripts/heartbeat.sh`' "$TMP/t7/work/CHANGELOG.md")" "1"

# t8: empuja desde detached HEAD (así checkoutea Actions en schedule/dispatch)
setup_repo "$TMP/t8"
run_hb "$TMP/t8/work" MAX_AGE_DAYS=25 >/dev/null
git -C "$TMP/t8/work" checkout -q --detach
rc="$(run_hb "$TMP/t8/work" MAX_AGE_DAYS=0)"
check "t8 exit 0 en detached HEAD" "$rc" "0"
check "t8 commit llega al remoto" "$(count_remote_commits "$TMP/t8")" "3"
check "t8 main del remoto == HEAD local" \
  "$(git -C "$TMP/t8/remote.git" rev-parse main)" "$(git -C "$TMP/t8/work" rev-parse HEAD)"

echo
echo "resultado: ${PASS} ok, ${FAIL} fail"
[[ "$FAIL" -eq 0 ]]
