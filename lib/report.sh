#!/usr/bin/env bash
# shellcheck shell=bash
# Output formatting for httpget: table rows, JSON lines, short summaries.

rp_header() {
  printf '%-14s %-5s %-8s %s\n' "target" "code" "class" "timings"
}

rp_row() {
  local target="$1" code="$2" class="$3"
  local dns="$4" connect="$5" ttfb="$6" total="$7"
  local name="$target"

  if [ "${#name}" -gt 14 ]; then
    name="${name:0:11}..."
  fi

  if [ "$class" = "failed" ]; then
    printf '%-14s %-5s %-8s %s\n' "$name" "$code" "$class" "no response"
    return 0
  fi

  printf '%-14s %-5s %-8s dns %s  connect %s  ttfb %s  total %s\n' \
    "$name" "$code" "$class" \
    "$(cw_fmt_seconds "$dns")" \
    "$(cw_fmt_seconds "$connect")" \
    "$(cw_fmt_seconds "$ttfb")" \
    "$(cw_fmt_seconds "$total")"
}

rp_escape() {
  printf '%s' "$1" | tr -d '"\\'
}

rp_num() {
  awk -v value="$1" 'BEGIN { printf "%.3f", value + 0 }'
}

rp_json() {
  local target="$1" code="$2" class="$3"
  printf '{"target":"%s","code":"%s","class":"%s","dns":%s,"connect":%s,"ttfb":%s,"total":%s,"slowest":"%s"}\n' \
    "$(rp_escape "$target")" "$code" "$class" \
    "$(rp_num "$CW_DNS")" "$(rp_num "$CW_CONNECT")" \
    "$(rp_num "$CW_TTFB")" "$(rp_num "$CW_TOTAL")" \
    "$(cw_slowest_phase)"
}

rp_summary() {
  local ok=0 bad=0 code
  for code in "$@"; do
    case "$code" in
      2[0-9][0-9]) ok=$((ok + 1)) ;;
      *) bad=$((bad + 1)) ;;
    esac
  done
  printf '%d ok, %d not ok\n' "$ok" "$bad"
}
