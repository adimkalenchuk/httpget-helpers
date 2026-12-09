#!/usr/bin/env bash
# Extra checks for status classification and timing fallbacks.
set -o pipefail

SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT_DIR=$(dirname -- "$SELF_DIR")
# shellcheck source=../lib/curlwrap.sh
. "$ROOT_DIR/lib/curlwrap.sh"

fails=0

expect() {
  local label="$1" want="$2" got="$3"
  if [ "$want" = "$got" ]; then
    printf 'ok   %s\n' "$label"
  else
    printf 'FAIL %s (want %s, got %s)\n' "$label" "$want" "$got"
    fails=$((fails + 1))
  fi
}

expect "000 is failed" "failed" "$(cw_status_class 000)"
expect "204 is ok" "ok" "$(cw_status_class 204)"
expect "301 is redirect" "redirect" "$(cw_status_class 301)"
expect "418 is client" "client" "$(cw_status_class 418)"
expect "503 is server" "server" "$(cw_status_class 503)"
expect "empty is failed" "failed" "$(cw_status_class '')"

cw_read_timing ""
expect "empty timing keeps zero" "000" "$CW_CODE"

expect "missing header rejected" "1" "$(cw_valid_url 'ftp://localhost/x' && echo 0 || echo 1)"

cw_read_timing "200 0.1 0.2 0.3 0.4"
expect "parsed code" "200" "$CW_CODE"
expect "parsed total" "0.4" "$CW_TOTAL"
expect "slowest phase" "total" "$(cw_slowest_phase)"

cw_read_timing "200 0.5 0.1 0.1 0.9"
expect "dns wins when largest" "dns" "$(cw_slowest_phase)"

if [ "$fails" -ne 0 ]; then
  printf '%d checks failed\n' "$fails"
  exit 1
fi
printf 'all edge checks passed\n'
