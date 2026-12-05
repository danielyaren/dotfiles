#!/usr/bin/env bash

set -euo pipefail

INPUT="$(cat)"

fmt_tokens() {
  local n="${1:-0}"
  if ! [[ "$n" =~ ^[0-9]+$ ]]; then
    printf '%s' "$n"
    return
  fi
  if (( n >= 1000000 )); then
    awk -v n="$n" 'BEGIN { printf "%.1fM", n / 1000000 }'
  elif (( n >= 1000 )); then
    awk -v n="$n" 'BEGIN { printf "%.1fk", n / 1000 }'
  else
    printf '%d' "$n"
  fi
}

fmt_duration() {
  local s="${1:-0}"
  if ! [[ "$s" =~ ^[0-9]+$ ]] || (( s <= 0 )); then
    return
  fi
  local h=$(( s / 3600 ))
  local m=$(( (s % 3600 + 30) / 60 ))
  if (( m == 60 )); then
    h=$(( h + 1 ))
    m=0
  fi
  if (( h > 0 && m > 0 )); then
    printf '%dh%dm' "$h" "$m"
  elif (( h > 0 )); then
    printf '%dh' "$h"
  else
    printf '%dm' "$m"
  fi
}

quota_bg() {
  local pct="${1:-100}"
  if (( pct <= 15 )); then
    printf '%s' "$C_RED"
  elif (( pct <= 40 )); then
    printf '%s' "$C_YLW"
  else
    printf '%s' "$C_PEACH"
  fi
}

ESC=$'\033'
RST="${ESC}[0m"
BOLD="${ESC}[1m"

# ef-autumn palette (RGB)
C_BG_MAIN="15;14;6"
C_BG_ML="105;42;18"
C_FG_ML="254;238;202"
C_GRN="0;176;102"
C_CYN="61;187;176"
C_BLU="106;132;175"
C_MAG="175;138;255"
C_PEACH="223;143;111"
C_YLW="196;135;2"
C_RED="239;101;106"

PREV_BG=""
OUT=""

add_seg() {
  local bg="$1"
  local fg="$2"
  local text="$3"
  if [[ -z "$PREV_BG" ]]; then
    OUT+="${ESC}[38;2;${bg}m"
  else
    OUT+="${ESC}[38;2;${PREV_BG}m${ESC}[48;2;${bg}m"
  fi
  OUT+="${ESC}[48;2;${bg}m${ESC}[38;2;${fg}m${text}${RST}"
  PREV_BG="$bg"
}

eval "$(
  printf '%s' "$INPUT" | jq -r '
    (if (.model | type) == "object" then (.model.display_name // .model.id // "unknown") else (.model // "unknown") end) as $model |
    (if ($model | ascii_downcase | contains("gemini")) then "gemini" else "3p" end) as $qprefix |
    (.quota[$qprefix + "-5h"] // .quota["gemini-5h"] // null) as $q5h |
    (.quota[$qprefix + "-weekly"] // .quota["gemini-weekly"] // null) as $qwk |
    @sh "MODEL=\($model)",
    @sh "EFFORT=\(if (.model | type) == "object" then (.model.effort // "") else "" end)",
    @sh "DIR=\(.workspace.current_dir // .workspace.project_dir // .cwd // "")",
    @sh "STATE=\(.agent_state // "")",
    @sh "CTX_PCT=\(.context_window.used_percentage // "")",
    @sh "TOTAL_IN=\(.context_window.total_input_tokens // "")",
    @sh "TOTAL_OUT=\(.context_window.total_output_tokens // "")",
    @sh "Q5H_PCT=\(if $q5h and ($q5h.remaining_fraction != null) then (($q5h.remaining_fraction * 100) | round) else "" end)",
    @sh "Q5H_RESET=\(if $q5h and ($q5h.reset_in_seconds != null) then ($q5h.reset_in_seconds | round) else "" end)",
    @sh "QWK_PCT=\(if $qwk and ($qwk.remaining_fraction != null) then (($qwk.remaining_fraction * 100) | round) else "" end)"
  ' 2>/dev/null || true
)"

MODEL="${MODEL:-agy}"
EFFORT="${EFFORT:-}"
DIR="${DIR:-$PWD}"
STATE="${STATE:-}"
CTX_PCT="${CTX_PCT:-}"
TOTAL_IN="${TOTAL_IN:-}"
TOTAL_OUT="${TOTAL_OUT:-}"
Q5H_PCT="${Q5H_PCT:-}"
Q5H_RESET="${Q5H_RESET:-}"
QWK_PCT="${QWK_PCT:-}"

LABEL="$MODEL"
if [[ -n "$EFFORT" ]]; then
  MODEL_LOWER="$(printf '%s' "$MODEL" | tr '[:upper:]' '[:lower:]')"
  EFFORT_LOWER="$(printf '%s' "$EFFORT" | tr '[:upper:]' '[:lower:]')"
  if [[ "$MODEL_LOWER" != *"(${EFFORT_LOWER})"* ]]; then
    LABEL="$LABEL ($EFFORT)"
  fi
fi
add_seg "$C_BG_ML" "$C_FG_ML" "${BOLD}✨ ${LABEL} "

if [[ -n "$DIR" ]]; then
  SHORT_DIR="${DIR/#$HOME/~}"
  add_seg "$C_GRN" "$C_BG_MAIN" "${BOLD} 📁 ${SHORT_DIR} "
  if git -C "$DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    BRANCH="$(git -C "$DIR" symbolic-ref --short HEAD 2>/dev/null || git -C "$DIR" rev-parse --short HEAD 2>/dev/null || true)"
    if [[ -n "$BRANCH" ]]; then
      DIRTY=""
      if [[ -n "$(git -C "$DIR" status --porcelain 2>/dev/null | head -n 1)" ]]; then
        DIRTY="*"
      fi
      add_seg "$C_CYN" "$C_BG_MAIN" " 🌿 ${BRANCH}${DIRTY} "
    fi
  fi
fi

if [[ -n "$CTX_PCT" ]]; then
  PCT_INT="${CTX_PCT%%.*}"
  if [[ "$PCT_INT" =~ ^[0-9]+$ ]]; then
    if (( PCT_INT >= 85 )); then
      CTX_BG="$C_RED"
      CTX_ICON="●"
    elif (( PCT_INT >= 60 )); then
      CTX_BG="$C_YLW"
      CTX_ICON="◕"
    elif (( PCT_INT >= 35 )); then
      CTX_BG="$C_BLU"
      CTX_ICON="◑"
    elif (( PCT_INT >= 10 )); then
      CTX_BG="$C_BLU"
      CTX_ICON="◔"
    else
      CTX_BG="$C_BLU"
      CTX_ICON="○"
    fi
    add_seg "$CTX_BG" "$C_BG_MAIN" "${BOLD} ${CTX_ICON} ${PCT_INT}% "
  fi
fi

if [[ -n "$TOTAL_IN" || -n "$TOTAL_OUT" ]]; then
  IN_FMT="$(fmt_tokens "${TOTAL_IN:-0}")"
  OUT_FMT="$(fmt_tokens "${TOTAL_OUT:-0}")"
  add_seg "$C_MAG" "$C_BG_MAIN" " ↑${IN_FMT} ↓${OUT_FMT} "
fi

if [[ -n "$Q5H_PCT" || -n "$QWK_PCT" ]]; then
  Q_MIN=100
  Q_TEXT=" ⚡"
  if [[ -n "$Q5H_PCT" && "$Q5H_PCT" =~ ^[0-9]+$ ]]; then
    (( Q5H_PCT < Q_MIN )) && Q_MIN="$Q5H_PCT"
    Q_TEXT+=" 5h ${BOLD}${Q5H_PCT}%${RST}${ESC}[48;2;__QBG__m${ESC}[38;2;${C_BG_MAIN}m"
    if [[ -n "$Q5H_RESET" ]] && (( Q5H_PCT < 100 )); then
      RST_FMT="$(fmt_duration "$Q5H_RESET")"
      [[ -n "$RST_FMT" ]] && Q_TEXT+=" (${RST_FMT})"
    fi
  fi
  if [[ -n "$QWK_PCT" && "$QWK_PCT" =~ ^[0-9]+$ ]]; then
    (( QWK_PCT < Q_MIN )) && Q_MIN="$QWK_PCT"
    [[ -n "$Q5H_PCT" ]] && Q_TEXT+=" ·"
    Q_TEXT+=" 7d ${BOLD}${QWK_PCT}%${RST}${ESC}[48;2;__QBG__m${ESC}[38;2;${C_BG_MAIN}m"
  fi
  Q_BG="$(quota_bg "$Q_MIN")"
  Q_TEXT="${Q_TEXT//__QBG__/$Q_BG} "
  add_seg "$Q_BG" "$C_BG_MAIN" "$Q_TEXT"
fi

if [[ -n "$STATE" && "$STATE" != "idle" ]]; then
  add_seg "$C_YLW" "$C_BG_MAIN" "${BOLD} ⚙️ ${STATE} "
fi

if [[ -n "$PREV_BG" ]]; then
  OUT+="${ESC}[38;2;${PREV_BG}m${RST}"
fi

printf '%s\n' "$OUT"
