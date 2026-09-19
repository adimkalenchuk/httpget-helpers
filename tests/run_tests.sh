#!/usr/bin/env bash
# Test runner for the httpget helpers. curl is stubbed, so no traffic leaves the host.
set -o pipefail

SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT_DIR=$(dirname -- "$SELF_DIR")
# shellcheck source=../lib/curlwrap.sh
. "$ROOT_DIR/lib/curlwrap.sh"
# shellcheck source=../lib/report.sh
. "$ROOT_DIR/lib/report.sh"

PASS=0
FAIL=0

check() {
  local label="$1" want="$2" got="$3"
  if [ "$want" = "$got" ]; then
    PASS=$((PASS + 1))
    printf 'ok   %s\n' "$label"
  else
    FAIL=$((FAIL + 1))
    printf 'FAIL %s (want %s, got %s)\n' "$label" "$want" "$got"
  fi
}

stub_dir() {
  local reply="$1" dir
  dir=$(mktemp -d)
  printf '#!/usr/bin/env bash\nprintf %%s "%s"\n' "$reply" > "$dir/curl"
  chmod +x "$dir/curl"
  printf '%s\n' "$dir"
}

check "http url accepted" "0" "$(cw_valid_url 'http://localhost:1/x' && echo 0 || echo 1)"
check "bare alias rejected" "1" "$(cw_valid_url 'health' && echo 0 || echo 1)"
check "status class 200" "ok" "$(cw_status_class 200)"
check "status class 404" "client" "$(cw_status_class 404)"
check "status class 503" "server" "$(cw_status_class 503)"
check "seconds formatting" "0.041s" "$(cw_fmt_seconds 0.0412)"

cw_read_timing "204 0.004 0.011 0.038 0.041"
check "parsed code" "204" "$CW_CODE"
check "parsed ttfb" "0.038" "$CW_TTFB"
check "slowest phase" "total" "$(cw_slowest_phase)"

check "config default timeout" "10" "$(cw_cfg_get "$ROOT_DIR/conf/httpget.json" defaults.timeout 99)"
check "config missing key" "fallback" "$(cw_cfg_get "$ROOT_DIR/conf/httpget.json" defaults.nope fallback)"
check "alias resolves" "http://localhost:8080/healthz" \
  "$(cw_resolve_target "$ROOT_DIR/conf/httpget.json" health)"

cw_build_args "http://localhost:1/x" GET 5 1 "httpget/0.2"
check "args include max-time" "5" "$(printf '%s\n' "${CW_ARGS[@]}" | grep -A0 -x 5 | head -n 1)"

json_line=$(rp_json health 200 ok)
check "json has slowest" "yes" "$(printf '%s' "$json_line" | grep -q '"slowest"' && echo yes || echo no)"
check "summary counts" "1 ok, 1 not ok" "$(rp_summary 200 500)"

ok_dir=$(stub_dir '200 0.004 0.011 0.038 0.041')
check "quiet run prints code" "200" "$(PATH="$ok_dir:$PATH" "$ROOT_DIR/bin/httpget" -q health)"
rm -rf "$ok_dir"

bad_dir=$(stub_dir '503 0.004 0.011 0.038 0.041')
PATH="$bad_dir:$PATH" "$ROOT_DIR/bin/httpget" -q health >/dev/null 2>&1
check "503 exit status" "3" "$?"
rm -rf "$bad_dir"

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
