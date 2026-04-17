#!/usr/bin/env bash
# Status line — three lines:
#   Line 1: model  cwd  git-branch
#   Line 2: context bar  token details  session duration
#   Line 3: rate limits  cost  cache
input=$(cat)

cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd')
model=$(echo "$input" | jq -r '.model.display_name // ""')
used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
remaining=$(echo "$input" | jq -r '.context_window.remaining_percentage // empty')

# ========== Token 详情 ==========
total_in=$(echo "$input" | jq -r '.context_window.total_input_tokens // 0')
total_out=$(echo "$input" | jq -r '.context_window.total_output_tokens // 0')
ctx_size=$(echo "$input" | jq -r '.context_window.context_window_size // 200000')

# 格式化为 k 单位
total_in_k=$(awk -v t="$total_in" 'BEGIN { printf "%.1fk", t/1000 }')
total_out_k=$(awk -v t="$total_out" 'BEGIN { printf "%.1fk", t/1000 }')
ctx_size_k=$(awk -v t="$ctx_size" 'BEGIN { printf "%.0fk", t/1000 }')

# ========== 会话时长 ==========
duration_ms=$(echo "$input" | jq -r '.cost.total_duration_ms // 0')
duration_sec=$((duration_ms / 1000))
if [ "$duration_sec" -ge 3600 ]; then
  duration_fmt=$(printf '%02d:%02d:%02d' $((duration_sec/3600)) $((duration_sec%3600/60)) $((duration_sec%60)))
else
  duration_fmt=$(printf '%02d:%02d' $((duration_sec/60)) $((duration_sec%60)))
fi

# ========== Rate Limits ==========
rate_5h_pct=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
rate_5h_reset=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
rate_7d_pct=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
rate_7d_reset=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')

# 计算重置时间显示
rate_5h_time=""
if [ -n "$rate_5h_reset" ] && [ "$rate_5h_reset" != "null" ]; then
  now_epoch=$(date +%s)
  reset_sec=$((rate_5h_reset - now_epoch))
  if [ "$reset_sec" -gt 0 ]; then
    rate_5h_time=$(printf '%02d:%02d' $((reset_sec/3600)) $((reset_sec%3600/60)))
  else
    rate_5h_time="now"
  fi
fi

rate_7d_time=""
if [ -n "$rate_7d_reset" ] && [ "$rate_7d_reset" != "null" ]; then
  now_epoch=$(date +%s)
  reset_sec=$((rate_7d_reset - now_epoch))
  if [ "$reset_sec" -gt 86400 ]; then
    # 显示日期（如 Sat）
    rate_7d_time=$(date -r "$rate_5h_reset" +%a 2>/dev/null || date -d "@$rate_5h_reset" +%a 2>/dev/null || echo "")
  elif [ "$reset_sec" -gt 0 ]; then
    rate_7d_time=$(printf '%02dd%02dh' $((reset_sec/86400)) $((reset_sec%86400/3600)))
  else
    rate_7d_time="now"
  fi
fi

# ========== Cache tokens ==========
cache_write=$(echo "$input" | jq -r '.context_window.current_usage.cache_creation_input_tokens // 0')
cache_read=$(echo "$input" | jq -r '.context_window.current_usage.cache_read_input_tokens // 0')
cache_write_k=$(awk -v t="$cache_write" 'BEGIN { printf "%.0fk", t/1000 }')
cache_read_k=$(awk -v t="$cache_read" 'BEGIN { printf "%.0fk", t/1000 }')

# ========== Session cost ==========
cost=$(echo "$input" | jq -r '.cost.total_cost_usd // empty')
if [ -n "$cost" ] && [ "$cost" != "null" ]; then
  cost_fmt=$(printf '$%.4f' "$cost")
else
  # 旧字段兼容
  total_in_tok=$(echo "$input" | jq -r '.context_window.total_input_tokens // 0')
  total_out_tok=$(echo "$input" | jq -r '.context_window.total_output_tokens // 0')
  if [ "$total_in_tok" -gt 0 ] || [ "$total_out_tok" -gt 0 ]; then
    cost_fmt=$(awk -v i="$total_in_tok" -v o="$total_out_tok" \
      'BEGIN { printf "$%.4f", (i/1000000)*3 + (o/1000000)*15 }')
  else
    cost_fmt=""
  fi
fi

# ========== Git branch ==========
git_branch=""
if git -C "$cwd" -c gc.auto=0 rev-parse --git-dir > /dev/null 2>&1; then
  git_branch=$(git -C "$cwd" -c gc.auto=0 symbolic-ref --short HEAD 2>/dev/null \
    || git -C "$cwd" -c gc.auto=0 rev-parse --short HEAD 2>/dev/null)
fi

# ========== ANSI colors ==========
RESET="\033[0m"
BOLD="\033[1m"
DIM="\033[2m"
GREEN="\033[32m"
YELLOW="\033[33m"
RED="\033[31m"
BLUE="\033[34m"
MAGENTA="\033[35m"
CYAN="\033[36m"
WHITE="\033[37m"

# ========== Line 1: model  cwd  git ==========
line1=""
if [ -n "$model" ]; then
  line1="${line1}$(printf "${MAGENTA}${BOLD}${model}${RESET}")"
fi
if [ -n "$line1" ]; then line1="${line1}  "; fi
line1="${line1}$(printf "${BLUE}${BOLD}${cwd}${RESET}")"
if [ -n "$git_branch" ]; then
  line1="${line1}  $(printf "${GREEN}(${git_branch})${RESET}")"
fi
printf "%b\n" "$line1"

# ========== Line 2: ctx bar  tokens  duration ==========
line2_parts=0

# Context bar
if [ -n "$used" ] && [ -n "$remaining" ]; then
  bar_width=20
  used_int=$(printf "%.0f" "$used")
  filled=$(( used_int * bar_width / 100 ))
  empty=$(( bar_width - filled ))

  if [ "$used_int" -ge 80 ]; then bar_color="$RED"
  elif [ "$used_int" -ge 50 ]; then bar_color="$YELLOW"
  else bar_color="$GREEN"
  fi

  bar_filled=""
  for i in $(seq 1 "$filled"); do bar_filled="${bar_filled}#"; done
  bar_empty=""
  for i in $(seq 1 "$empty"); do bar_empty="${bar_empty}-"; done

  printf "%b" "$(printf "${DIM}ctx${RESET} ${WHITE}[${RESET}")"
  printf "%b" "$(printf "${bar_color}${bar_filled}${RESET}")"
  printf "%b" "$(printf "${DIM}${bar_empty}${RESET}${WHITE}]${RESET}")"
  printf "%b" "$(printf " ${bar_color}${used_int}%%${RESET}")"
  line2_parts=1
fi

# Token details
if [ "$total_in" -gt 0 ] || [ "$total_out" -gt 0 ]; then
  if [ "$line2_parts" -gt 0 ]; then printf "%b" "$(printf "  ${DIM}|${RESET}  ")"; fi
  printf "%b" "$(printf "${CYAN}in:${total_in_k}${RESET} ${WHITE}out:${total_out_k}${RESET} ${DIM}/${ctx_size_k}${RESET}")"
  line2_parts=1
fi

# Session duration
if [ "$duration_sec" -gt 0 ]; then
  if [ "$line2_parts" -gt 0 ]; then printf "%b" "$(printf "  ${DIM}|${RESET}  ")"; fi
  printf "%b" "$(printf "${DIM}⏱${RESET} ${WHITE}${duration_fmt}${RESET}")"
  line2_parts=1
fi

if [ "$line2_parts" -gt 0 ]; then printf "\n"; fi

# ========== Line 3: rate limits  cost  cache ==========
line3_parts=0

# Rate limits
if [ -n "$rate_5h_pct" ] || [ -n "$rate_7d_pct" ]; then
  if [ -n "$rate_5h_pct" ]; then
    rate_5h_int=$(printf "%.0f" "$rate_5h_pct")
    if [ "$rate_5h_int" -ge 80 ]; then rate_5h_color="$RED"
    elif [ "$rate_5h_int" -ge 50 ]; then rate_5h_color="$YELLOW"
    else rate_5h_color="$GREEN"
    fi
    printf "%b" "$(printf "${rate_5h_color}5h:${rate_5h_int}%%${RESET}")"
    if [ -n "$rate_5h_time" ]; then
      printf "%b" "$(printf "${DIM}⏳${rate_5h_time}${RESET}")"
    fi
  fi
  if [ -n "$rate_7d_pct" ]; then
    if [ -n "$rate_5h_pct" ]; then printf "%b" "$(printf "  ")"; fi
    rate_7d_int=$(printf "%.0f" "$rate_7d_pct")
    if [ "$rate_7d_int" -ge 80 ]; then rate_7d_color="$RED"
    elif [ "$rate_7d_int" -ge 50 ]; then rate_7d_color="$YELLOW"
    else rate_7d_color="$GREEN"
    fi
    printf "%b" "$(printf "${rate_7d_color}7d:${rate_7d_int}%%${RESET}")"
    if [ -n "$rate_7d_time" ]; then
      printf "%b" "$(printf "${DIM}⏳${rate_7d_time}${RESET}")"
    fi
  fi
  line3_parts=1
fi

# Cost
if [ -n "$cost_fmt" ]; then
  if [ "$line3_parts" -gt 0 ]; then printf "%b" "$(printf "  ${DIM}|${RESET}  ")"; fi
  printf "%b" "$(printf "${DIM}cost${RESET} ${WHITE}${cost_fmt}${RESET}")"
  line3_parts=1
fi

# Cache (仅当有缓存活动时显示)
if [ "$cache_write" -gt 0 ] || [ "$cache_read" -gt 0 ]; then
  if [ "$line3_parts" -gt 0 ]; then printf "%b" "$(printf "  ${DIM}|${RESET}  ")"; fi
  cache_str=""
  if [ "$cache_write" -gt 0 ]; then
    cache_str="${cache_str}+${cache_write_k}"
  fi
  if [ "$cache_read" -gt 0 ]; then
    if [ -n "$cache_str" ]; then cache_str="${cache_str} "; fi
    cache_str="${cache_str}read:${cache_read_k}"
  fi
  printf "%b" "$(printf "${DIM}cache${RESET} ${GREEN}${cache_str}${RESET}")"
  line3_parts=1
fi

if [ "$line3_parts" -gt 0 ]; then printf "\n"; fi