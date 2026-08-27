#!/usr/bin/env bash
# shellcheck shell=bash
# Shared helpers for bin/httpget: config lookup, argument building, timing maths.

CW_DEFAULT_TIMEOUT=10
CW_DEFAULT_RETRIES=2
CW_DEFAULT_UA="httpget/0.2"

CW_ARGS=()
CW_CODE="000"
CW_DNS="0.000"
CW_CONNECT="0.000"
CW_TTFB="0.000"
CW_TOTAL="0.000"

cw_err() {
  printf 'httpget: %s\n' "$*" >&2
}

# cw_cfg_get <file> <dotted.key> [fallback]
cw_cfg_get() {
  local file="$1" key="$2" fallback="${3:-}"
  if [ ! -r "$file" ]; then
    printf '%s\n' "$fallback"
    return 0
  fi
  python3 - "$file" "$key" "$fallback" <<'PY'
import json
import sys

path, dotted, fallback = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    with open(path, encoding="utf-8") as handle:
        node = json.load(handle)
except (OSError, ValueError):
    print(fallback)
    raise SystemExit(0)

for part in dotted.split("."):
    if isinstance(node, dict) and part in node:
        node = node[part]
    else:
        print(fallback)
        raise SystemExit(0)

if isinstance(node, bool):
    print("true" if node else "false")
elif isinstance(node, (int, float)):
    print(node)
elif isinstance(node, str):
    print(node)
else:
    print(fallback)
PY
}

cw_valid_url() {
  case "$1" in
    http://?*|https://?*) return 0 ;;
    *) return 1 ;;
  esac
}

# cw_resolve_target <config> <url|alias>
cw_resolve_target() {
  local file="$1" target="$2"
  case "$target" in
    http://*|https://*)
      printf '%s\n' "$target"
      return 0
      ;;
  esac
  cw_cfg_get "$file" "endpoints.$target" ""
}

cw_build_args() {
  local url="$1" method="$2" timeout="$3" retries="$4" ua="$5"
  CW_ARGS=(
    --silent --show-error --location
    --max-time "$timeout"
    --retry "$retries" --retry-connrefused
    --user-agent "$ua"
    --request "$method"
    --output /dev/null
    --write-out '%{http_code} %{time_namelookup} %{time_connect} %{time_starttransfer} %{time_total}'
    "$url"
  )
}

cw_read_timing() {
  local line="$1"
  CW_CODE="000"
  CW_DNS="0.000"
  CW_CONNECT="0.000"
  CW_TTFB="0.000"
  CW_TOTAL="0.000"
  [ -n "$line" ] || return 0
  read -r CW_CODE CW_DNS CW_CONNECT CW_TTFB CW_TOTAL <<< "$line"
  CW_CODE=${CW_CODE:-000}
  CW_DNS=${CW_DNS:-0.000}
  CW_CONNECT=${CW_CONNECT:-0.000}
  CW_TTFB=${CW_TTFB:-0.000}
  CW_TOTAL=${CW_TOTAL:-0.000}
}

cw_fmt_seconds() {
  awk -v value="$1" 'BEGIN { printf "%.3fs", value + 0 }'
}

cw_slowest_phase() {
  awk -v dns="$CW_DNS" -v conn="$CW_CONNECT" -v ttfb="$CW_TTFB" -v total="$CW_TOTAL" 'BEGIN {
    best = "dns"
    top = dns + 0
    if (conn + 0 > top) { best = "connect"; top = conn + 0 }
    if (ttfb + 0 > top) { best = "ttfb"; top = ttfb + 0 }
    if (total + 0 > top) { best = "total"; top = total + 0 }
    printf "%s", best
  }'
}

cw_status_class() {
  case "$1" in
    2[0-9][0-9]) printf 'ok' ;;
    3[0-9][0-9]) printf 'redirect' ;;
    4[0-9][0-9]) printf 'client' ;;
    5[0-9][0-9]) printf 'server' ;;
    000|"") printf 'failed' ;;
    *) printf 'other' ;;
  esac
}
