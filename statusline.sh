#!/bin/bash
# "Neon Minimal" — a two-line Claude Code statusline
# Line 1: model · directory · git branch · lines changed
# Line 2: context bar · cost · session duration

input=$(cat)

# ── Extract fields ──────────────────────────────────────────────────
MODEL=$(echo "$input" | jq -r '.model.display_name')
DIR=$(echo "$input" | jq -r '.workspace.current_dir')
COST=$(echo "$input" | jq -r '.cost.total_cost_usd // 0')
PCT=$(echo "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)
DURATION_MS=$(echo "$input" | jq -r '.cost.total_duration_ms // 0')
LINES_ADD=$(echo "$input" | jq -r '.cost.total_lines_added // 0')
LINES_DEL=$(echo "$input" | jq -r '.cost.total_lines_removed // 0')
VIM_MODE=$(echo "$input" | jq -r '.vim.mode // empty')

# ── ANSI colors ─────────────────────────────────────────────────────
B='\033[1m'        # bold
D='\033[2m'        # dim
R='\033[0m'        # reset
MAG='\033[35m'     # magenta  — model
CYN='\033[36m'     # cyan     — branch
GRN='\033[32m'     # green    — additions / healthy bar
YEL='\033[33m'     # yellow   — cost / mid bar
RED='\033[31m'     # red      — deletions / hot bar
WHT='\033[37m'     # white    — labels

# ── Context progress bar ────────────────────────────────────────────
BAR_W=20
[ -z "$PCT" ] || [ "$PCT" = "null" ] && PCT=0
FILLED=$((PCT * BAR_W / 100))
EMPTY=$((BAR_W - FILLED))

if   [ "$PCT" -ge 80 ]; then BC="$RED"
elif [ "$PCT" -ge 50 ]; then BC="$YEL"
else                          BC="$GRN"; fi

BAR=""
[ "$FILLED" -gt 0 ] && BAR=$(printf "%${FILLED}s" | tr ' ' '━')
[ "$EMPTY"  -gt 0 ] && BAR="${BAR}$(printf "%${EMPTY}s" | tr ' ' '─')"

# ── Duration ────────────────────────────────────────────────────────
MINS=$((DURATION_MS / 60000))
SECS=$(((DURATION_MS % 60000) / 1000))

# ── Cost ────────────────────────────────────────────────────────────
COST_FMT=$(printf '$%.2f' "$COST")

# ── Git branch (cached for perf) ───────────────────────────────────
CACHE="/tmp/cc-sl-git"
MAX_AGE=5

needs_refresh() {
    [ ! -f "$CACHE" ] || \
    [ $(($(date +%s) - $(stat -f %m "$CACHE" 2>/dev/null || stat -c %Y "$CACHE" 2>/dev/null || echo 0))) -gt $MAX_AGE ]
}

if needs_refresh; then
    if git rev-parse --git-dir > /dev/null 2>&1; then
        git branch --show-current 2>/dev/null > "$CACHE"
    else
        : > "$CACHE"
    fi
fi

BRANCH=$(<"$CACHE")
BRANCH="${BRANCH%$'\n'}"

# ── Separator ───────────────────────────────────────────────────────
S="${D} │ ${R}"

# ── Line 1: model · dir · branch · delta ───────────────────────────
L1="${B}${MAG}${MODEL}${R}"
L1="${L1}${S}${WHT}${DIR##*/}${R}"
[ -n "$BRANCH" ] && L1="${L1}${S}${CYN}${BRANCH}${R}"
if [ "$LINES_ADD" -gt 0 ] || [ "$LINES_DEL" -gt 0 ]; then
    L1="${L1}${S}${GRN}+${LINES_ADD}${R} ${RED}-${LINES_DEL}${R}"
fi
[ -n "$VIM_MODE" ] && L1="${L1}${S}${D}${VIM_MODE}${R}"

# ── Line 2: bar · cost · duration ──────────────────────────────────
L2="${BC}${BAR}${R} ${WHT}${PCT}%${R}"
L2="${L2}${S}${YEL}${COST_FMT}${R}"
L2="${L2}${S}${D}${MINS}m ${SECS}s${R}"

printf '%b\n' "$L1"
printf '%b\n' "$L2"
