#!/usr/bin/env bash
# =============================================================================
#  cnspeed.sh  —  中国大陆（含大湾区）三网测速（仅 SPEEDTEST.NET 模块）
#  版本: 1.0.0
#
#  来源: 裁剪自 xykt/NetQuality (https://github.com/xykt/NetQuality) 的「国内测速」模块，
#        服务器清单同样取自其 ref/speedtest_cn.json，并遵循原项目 XYCS-1.0 许可。
#  依赖: bash 4+ / curl / jq / Ookla 官方 Speedtest CLI（缺失时会自动安装）
#
#  用法: bash cnspeed.sh [-l cn|en] [-p ct,cu,cm,ce] [-s N] [-g] [-f] [-j]
#                        [-o 文件] [-y] [-n] [-u JSON地址] [-h] [-V]
# =============================================================================

VERSION="1.1.0"
ESC=$'\033'

# ----------------------------- 参数默认值 ------------------------------------
LANG_OPT="cn"
AUTO_YES=0
NO_INSTALL=0
FULL_IP=0
MODE_JSON=0
DEBUG=0
OUT_FILE=""
SERVERS_PER=2
PROVIDERS="ct,cu,cm"
GBA_PRIORITY=0
LIST_URL=""

# ----------------------------- 输出工具 --------------------------------------
init_colors() {
  if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'
    C_RED=$'\033[31m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
    C_CYAN=$'\033[36m'
  else
    C_RESET=""; C_BOLD=""; C_DIM=""; C_RED=""; C_GREEN=""; C_YELLOW=""; C_CYAN=""
  fi
}

die()  { printf '%s%s%s\n' "$C_RED" "$*" "$C_RESET" >&2; exit 1; }
warn() { printf '%s%s%s\n' "$C_YELLOW" "$*" "$C_RESET" >&2; }
info() { printf '%s%s%s\n' "$C_DIM" "$*" "$C_RESET" >&2; }

# ----------------------------- 语言 ------------------------------------------
init_lang() {
  if [ "$LANG_OPT" = "en" ]; then
    L_BANNER_TITLE="Mainland China (incl. Greater Bay Area) 3-ISP Speed Test"
    L_SUBTITLE="SPEEDTEST.NET only · trimmed from xykt/NetQuality"
    L_IP_LABEL="IP:"; L_TIME_LABEL="Time:"; L_VER_LABEL="Version:"
    L_SECTION="1. China 3-ISP Speed Test (SPEEDTEST.NET)"
    L_H_SERVER="Server"; L_H_SEND="Send"; L_H_RECV="Receive"; L_H_DELAY="Delay"
    L_TESTING="Testing"
    L_FAILED="FAILED"
    L_SUMMARY="3-ISP Summary"
    L_AVG="Avg"
    L_UP="Up"; L_DOWN="Down"; L_SRV="server(s)"
    L_P_CT="CT"; L_P_CU="CU"; L_P_CM="CM"; L_P_CE="CE"
    L_MISSING="Missing required commands:"
    L_INSTALL_PROMPT="Install them automatically? [y/N] "
    L_INSTALL_ABORT="Aborted. Install dependencies manually, or use -n to skip installation."
    L_INSTALLING="Installing dependencies..."
    L_INSTALL_SPEEDTEST="Installing Ookla Speedtest CLI..."
    L_INSTALL_OK="Dependencies ready."
    L_INSTALL_FAIL="Dependency installation failed. Please install manually:"
    L_NO_RESULT="No usable server for this provider (blocked/timeout)."
    L_NONE="No speed test result at all."
    L_DONE="Done."
    L_BAD_ARG="Unknown option"
    L_HELP_TIP="Run with -h for help."
    L_NOT_OOKLA="Detected a non-Ookla speedtest; the official Speedtest CLI will be used instead."
    L_ALL_FAIL="All servers failed. Re-run with -d to see raw errors."
    L_MANUAL_DIAG="Manual check: speedtest --accept-gdpr --accept-license -f json -s 5396; echo exit=\$?"
  else
    L_BANNER_TITLE="中国大陆（含大湾区）三网测速"
    L_SUBTITLE="仅保留 SPEEDTEST.NET 测速模块 · 裁剪自 xykt/NetQuality"
    L_IP_LABEL="本机 IP:"; L_TIME_LABEL="时间:"; L_VER_LABEL="版本:"
    L_SECTION="一、国内测速（SPEEDTEST.NET）"
    L_H_SERVER="服务器"; L_H_SEND="发送"; L_H_RECV="接收"; L_H_DELAY="延迟"
    L_TESTING="正在测试"
    L_FAILED="测试失败"
    L_SUMMARY="三网均值"
    L_AVG="均值"
    L_UP="上行"; L_DOWN="下行"; L_SRV="台服务器"
    L_P_CT="电信"; L_P_CU="联通"; L_P_CM="移动"; L_P_CE="教育"
    L_MISSING="缺少必要命令:"
    L_INSTALL_PROMPT="是否自动安装? [y/N] "
    L_INSTALL_ABORT="已取消。请手动安装依赖后重试，或用 -n 跳过安装。"
    L_INSTALLING="正在安装依赖..."
    L_INSTALL_SPEEDTEST="正在安装 Ookla Speedtest CLI..."
    L_INSTALL_OK="依赖已就绪。"
    L_INSTALL_FAIL="依赖安装失败，请手动安装:"
    L_NO_RESULT="提示: 该运营商没有可用的测速服务器（可能被墙/超时）"
    L_NONE="未获取到任何测速结果。"
    L_DONE="测速完成。"
    L_BAD_ARG="未知参数"
    L_HELP_TIP="使用 -h 查看帮助。"
    L_NOT_OOKLA="检测到非 Ookla 版 speedtest，将改用官方 Speedtest CLI。"
    L_ALL_FAIL="全部服务器均失败。可加 -d 重新运行查看每次的原始报错。"
    L_MANUAL_DIAG="手动诊断: speedtest --accept-gdpr --accept-license -f json -s 5396; echo exit=\$?"
  fi
}

show_help() {
  if [ "$LANG_OPT" = "en" ]; then
    cat <<'EOF'
cnspeed.sh — Mainland China (incl. GBA) 3-ISP speed test, SPEEDTEST.NET only.

Usage: bash cnspeed.sh [options]

  -l, --lang <cn|en>       UI language (default: cn)
  -p, --providers <list>   ISPs to test: ct,cu,cm,ce (default: ct,cu,cm)
  -s, --servers <N>        Servers per ISP (default: 2)
  -g, --gba                Greater Bay Area first: HK(CU), Guangzhou/Shenzhen(CM) prioritized
  -f, --full-ip            Show full local IP (masked by default)
  -j, --json               Print JSON only
  -o, --output <file>      Also append plain-text result to file
  -y, --yes                Auto-confirm dependency installation
  -n, --no-install         Never install anything
  -d, --debug              Show raw speedtest command output for each attempt
  -u, --url <json-url>     Use custom server list (same format as xykt/NetQuality ref/speedtest_cn.json)
  --no-color               Disable colors
  -h, --help               Show this help
  -V, --version            Show version
EOF
  else
    cat <<'EOF'
cnspeed.sh — 中国大陆（含大湾区）三网测速，仅 SPEEDTEST.NET 模块。

用法: bash cnspeed.sh [选项]

  -l, --lang <cn|en>       界面语言（默认 cn）
  -p, --providers <列表>   要测的运营商，逗号分隔: ct,cu,cm,ce（默认 ct,cu,cm）
  -s, --servers <N>        每家运营商测试的服务器数量（默认 2）
  -g, --gba                大湾区优先: 香港(联通)、广州/深圳(移动) 排到候选最前
  -f, --full-ip            显示完整本机 IP（默认打码）
  -j, --json               只输出 JSON 结果
  -o, --output <文件>      同时把纯文本结果写入文件
  -y, --yes                自动确认安装依赖
  -n, --no-install         不安装任何依赖（缺依赖直接报错）
  -d, --debug              显示每次测速的原始命令与输出（排查失败原因）
  -u, --url <JSON地址>     自定义服务器清单（格式同 xykt/NetQuality 的 ref/speedtest_cn.json）
  --no-color               关闭颜色输出
  -h, --help               显示帮助
  -V, --version            显示版本
EOF
  fi
}

# ----------------------------- 参数解析 --------------------------------------
parse_args() {
  while [ $# -gt 0 ]; do
    case "$1" in
      -h|--help)       init_lang; show_help; exit 0 ;;
      -V|--version)    printf 'cnspeed.sh v%s\n' "$VERSION"; exit 0 ;;
      -l|--lang)       shift; LANG_OPT="${1:-}" ;;
      -p|--providers)  shift; PROVIDERS="${1:-}" ;;
      -s|--servers)    shift; SERVERS_PER="${1:-}" ;;
      -g|--gba)        GBA_PRIORITY=1 ;;
      -d|--debug)      DEBUG=1 ;;
      -f|--full-ip)    FULL_IP=1 ;;
      -j|--json)       MODE_JSON=1 ;;
      -o|--output)     shift; OUT_FILE="${1:-}" ;;
      -y|--yes)        AUTO_YES=1 ;;
      -n|--no-install) NO_INSTALL=1 ;;
      -u|--url)        shift; LIST_URL="${1:-}" ;;
      --no-color)      NO_COLOR=1 ;;
      *)               init_lang; die "$L_BAD_ARG: $1  ($L_HELP_TIP)" ;;
    esac
    shift
  done

  case "$LANG_OPT" in cn|en) ;; *) LANG_OPT="cn" ;; esac
  case "$SERVERS_PER" in ''|*[!0-9]*) SERVERS_PER=2 ;; esac
  [ "$SERVERS_PER" -lt 1 ] && SERVERS_PER=1
  [ "$SERVERS_PER" -gt 10 ] && SERVERS_PER=10
}

# ----------------------------- 宽度/排版 -------------------------------------
# 需要 UTF-8 locale 才能按字符处理；找不到也不影响（dwidth 已做到 locale 无关）
setup_locale() {
  local loc
  command -v locale >/dev/null 2>&1 || return 0
  for loc in C.UTF-8 C.utf8 en_US.UTF-8 en_US.utf8 zh_CN.UTF-8 zh_CN.utf8; do
    if [ "$(LC_ALL=$loc locale charmap 2>/dev/null)" = "UTF-8" ]; then
      export LC_ALL="$loc"
      return
    fi
  done
}

# 显示宽度：ASCII=1 列，多字节字符（UTF-8）=2 列；与 locale 无关
dwidth() {
  local s="$1" n=0 i ch v
  for ((i = 0; i < ${#s}; i++)); do
    ch="${s:i:1}"
    v=63
    printf -v v '%d' "'$ch" 2>/dev/null || v=63
    case "$v" in ''|*[!0-9]*) v=63 ;; esac
    if [ "$v" -lt 128 ]; then
      n=$((n + 1))
    elif [ "$v" -ge 192 ]; then
      n=$((n + 2))
    fi
  done
  printf '%s' "$n"
}

# pad <字符串> <宽度> <left|right>
pad() {
  local s="$1" w="$2" d diff
  d=$(dwidth "$s")
  diff=$((w - d))
  [ "$diff" -lt 0 ] && diff=0
  if [ "$3" = "right" ]; then
    printf '%*s%s' "$diff" '' "$s"
  else
    printf '%s%*s' "$s" "$diff" ''
  fi
}

# ----------------------------- 依赖安装 --------------------------------------
as_root() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    return 1
  fi
}

install_base_packages() {
  local packages="$*"
  if command -v apt-get >/dev/null 2>&1; then
    as_root apt-get update -qq >/dev/null 2>&1
    DEBIAN_FRONTEND=noninteractive as_root apt-get install -y -qq $packages
  elif command -v dnf >/dev/null 2>&1; then
    as_root dnf install -y -q $packages
  elif command -v yum >/dev/null 2>&1; then
    as_root yum install -y -q $packages
  elif command -v apk >/dev/null 2>&1; then
    as_root apk add --no-cache $packages
  elif command -v pacman >/dev/null 2>&1; then
    as_root pacman -Sy --noconfirm $packages
  elif command -v zypper >/dev/null 2>&1; then
    as_root zypper -n install $packages
  elif command -v xbps-install >/dev/null 2>&1; then
    as_root xbps-install -Sy $packages
  else
    return 1
  fi
}

install_speedtest_cli() {
  local arch ver tmp target
  case "$(uname -m)" in
    x86_64|amd64)  arch="x86_64" ;;
    aarch64|arm64) arch="aarch64" ;;
    i386|i686)     arch="i386" ;;
    *)
      warn "不支持的 CPU 架构: $(uname -m)"
      return 1
      ;;
  esac

  tmp=$(mktemp -d 2>/dev/null) || tmp=$(mktemp -d -t cnspeed)

  # 1) 优先 Ookla 官方安装包
  for ver in 1.3.0 1.2.0; do
    if curl -fsSL --connect-timeout 10 --max-time 180 \
         -o "$tmp/st.tgz" \
         "https://install.speedtest.net/app/cli/ookla-speedtest-$ver-linux-$arch.tgz" 2>/dev/null; then
      if tar -xzf "$tmp/st.tgz" -C "$tmp" speedtest 2>/dev/null && [ -s "$tmp/speedtest" ]; then
        break
      fi
    fi
  done

  # 2) 兜底：xykt/NetQuality 仓库里的静态二进制
  if [ ! -s "$tmp/speedtest" ]; then
    curl -fsSL --connect-timeout 10 --max-time 180 \
      -o "$tmp/speedtest" \
      "https://github.com/xykt/NetQuality/raw/main/ref/speedtest/speedtest-$arch" 2>/dev/null
  fi

  if [ ! -s "$tmp/speedtest" ]; then
    rm -rf "$tmp"
    return 1
  fi

  if [ "$(id -u)" -eq 0 ]; then
    as_root mkdir -p /usr/local/bin
    target="/usr/local/bin/speedtest"
    as_root cp "$tmp/speedtest" "$target" && as_root chmod +x "$target"
  elif [ -d /usr/local/bin ] && [ -w /usr/local/bin ]; then
    target="/usr/local/bin/speedtest"
    cp "$tmp/speedtest" "$target" && chmod +x "$target"
  else
    mkdir -p "$HOME/.local/bin"
    target="$HOME/.local/bin/speedtest"
    cp "$tmp/speedtest" "$target" && chmod +x "$target"
    case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac
  fi

  rm -rf "$tmp"

  # Alpine 需要 glibc 兼容层
  if command -v apk >/dev/null 2>&1 && [ ! -f /lib/ld-linux-x86-64.so.2 ] && [ ! -f /lib/ld-linux-aarch64.so.1 ]; then
    as_root apk add --no-cache gcompat libstdc++ >/dev/null 2>&1
  fi

  is_ookla_cli
}

# 是否为 Ookla 官方 CLI（排除 Debian 的 speedtest-cli / Python 版等同名命令）
is_ookla_cli() {
  command -v speedtest >/dev/null 2>&1 || return 1
  speedtest --version 2>&1 | head -n 2 | grep -qi 'ookla'
}

get_cli_version() {
  CLI_VER=""
  is_ookla_cli || return 0
  CLI_VER=$(speedtest --version 2>&1 | head -n 1 | awk '{ for (i = 1; i <= NF; i++) if ($i ~ /^[0-9]+(\.[0-9]+)+$/) { print $i; exit } }')
}

ensure_dependencies() {
  local missing="" pkg_missing="" non_ookla=0

  command -v curl >/dev/null 2>&1 || { missing="$missing curl"; pkg_missing="$pkg_missing curl"; }
  command -v jq   >/dev/null 2>&1 || { missing="$missing jq";   pkg_missing="$pkg_missing jq"; }
  if command -v speedtest >/dev/null 2>&1; then
    if ! is_ookla_cli; then
      non_ookla=1
      missing="$missing speedtest"
    fi
  else
    missing="$missing speedtest"
  fi

  [ -z "$missing" ] && return 0

  if [ "$non_ookla" -eq 1 ]; then
    info "$L_NOT_OOKLA"
    info "  $(command -v speedtest): $(speedtest --version 2>&1 | head -n 1)"
  fi

  if [ "$NO_INSTALL" -eq 1 ]; then
    die "$L_MISSING$missing  (-n / --no-install)"
  fi

  printf '%s%s%s: %s%s%s\n' "$C_YELLOW" "$L_MISSING" "$C_RESET" "$C_BOLD" "$missing" "$C_RESET" >&2

  if [ "$AUTO_YES" -eq 0 ] && [ -t 0 ]; then
    printf '%s' "$L_INSTALL_PROMPT" >&2
    read -r ans
    case "$ans" in
      y|Y|yes|YES) ;;
      *) warn "$L_INSTALL_ABORT"; exit 1 ;;
    esac
  fi

  info "$L_INSTALLING"

  if [ -n "$pkg_missing" ]; then
    install_base_packages $pkg_missing >/dev/null 2>&1 || true
  fi

  if ! is_ookla_cli; then
    info "$L_INSTALL_SPEEDTEST"
    install_speedtest_cli >/dev/null 2>&1 || true
  fi

  local still=""
  command -v curl >/dev/null 2>&1 || still="$still curl"
  command -v jq   >/dev/null 2>&1 || still="$still jq"
  is_ookla_cli || still="$still speedtest"

  if [ -n "$still" ]; then
    die "$L_INSTALL_FAIL$still"
  fi

  info "$L_INSTALL_OK"
}

# ----------------------------- 服务器清单 ------------------------------------
# 内嵌自 xykt/NetQuality ref/speedtest_cn.json
# 格式: code|id|city|cityzh|provider|providerzh
# 1x=电信(CT) 2x=联通(CU) 3x=移动(CM) 4x=教育(CE)
read -r -d '' EMBEDDED_SERVERS <<'EOF' || true
11|5396|Suzhou|苏州|CT|电信
12|59386|Hangzhou|杭州|CT|电信
13|36663|ZhenJ|镇江|CT|电信
14|59387|Ningbo|宁波|CT|电信
21|24447|Shanghai|上海|CU|联通
22|43752|Beijing|北京|CU|联通
23|37695|HongKong|香港|CU|联通
31|25858|Beijing|北京|CM|移动
32|4575|Chengdu|成都|CM|移动
33|60794|GuangZh|广州|CM|移动
34|17634|Fuzhou|福州|CM|移动
35|16204|Suzhou|苏州|CM|移动
36|54312|Hangzhou|杭州|CM|移动
37|60584|Shenzhen|深圳|CM|移动
41|30852|Kunshan|昆山|CE|教育
EOF

declare -A S_ID S_CITY S_CITYZH S_PV S_PVZH P_CODES

load_servers() {
  local data="$EMBEDDED_SERVERS"
  if [ -n "$LIST_URL" ]; then
    info "server list: $LIST_URL"
    data=$(curl -fsSL --connect-timeout 10 --max-time 60 "$LIST_URL" 2>/dev/null \
      | jq -r '.[] | "\(.code)|\(.id)|\(.city)|\(.cityzh)|\(.provider)|\(.providerzh)"' 2>/dev/null)
    if [ -z "$data" ]; then
      warn "自定义服务器清单无效，回退到内嵌清单。"
      data="$EMBEDDED_SERVERS"
    fi
  fi

  local code id city cityzh pv pvzh pkey
  while IFS='|' read -r code id city cityzh pv pvzh; do
    [ -z "$code" ] && continue
    S_ID[$code]="$id"
    S_CITY[$code]="$city"
    S_CITYZH[$code]="$cityzh"
    S_PV[$code]="$pv"
    S_PVZH[$code]="$pvzh"
    case "${code:0:1}" in
      1) pkey="ct" ;;
      2) pkey="cu" ;;
      3) pkey="cm" ;;
      4) pkey="ce" ;;
      *) continue ;;
    esac
    P_CODES[$pkey]="${P_CODES[$pkey]:-} $code"
  done <<< "$data"

  # 大湾区优先：把 香港(23 联通)、广州(33 移动)、深圳(37 移动) 排到候选最前
  if [ "$GBA_PRIORITY" -eq 1 ]; then
    local key ordered c
    for key in ct cu cm ce; do
      [ -z "${P_CODES[$key]:-}" ] && continue
      ordered=""
      for c in 23 33 37; do
        case " ${P_CODES[$key]} " in
          *" $c "*) ordered="$ordered $c" ;;
        esac
      done
      for c in ${P_CODES[$key]}; do
        case " $ordered " in
          *" $c "*) ;;
          *) ordered="$ordered $c" ;;
        esac
      done
      P_CODES[$key]="$ordered"
    done
  fi
}

prov_name() {
  case "$1" in
    ct) printf '%s' "$L_P_CT" ;;
    cu) printf '%s' "$L_P_CU" ;;
    cm) printf '%s' "$L_P_CM" ;;
    ce) printf '%s' "$L_P_CE" ;;
  esac
}

server_name() {
  local code="$1"
  if [ "$LANG_OPT" = "cn" ]; then
    printf '%s%s' "${S_CITYZH[$code]}" "${S_PVZH[$code]}"
  else
    printf '%s %s' "${S_CITY[$code]}" "${S_PV[$code]}"
  fi
}

# ----------------------------- 测速 ------------------------------------------
# GNU/busybox 风格的 timeout 可用时才启用（避免命中其它平台的同名命令）
HAVE_TIMEOUT=0
if command -v timeout >/dev/null 2>&1 && timeout 1 true </dev/null >/dev/null 2>&1; then
  HAVE_TIMEOUT=1
fi

# 结果写回全局 RESULT_JSON（成功返回 0），失败原因写 LAST_ERR
LAST_ERR=""
RESULT_JSON=""
run_speedtest() {
  local sid="$1" raw json
  local -a cmd
  LAST_ERR=""
  RESULT_JSON=""
  if [ "$HAVE_TIMEOUT" -eq 1 ]; then
    cmd=(timeout 150 speedtest --accept-gdpr --accept-license -f json -s "$sid")
  else
    cmd=(speedtest --accept-gdpr --accept-license -f json -s "$sid")
  fi
  if [ "$DEBUG" -eq 1 ]; then
    info "    cmd: ${cmd[*]}"
  fi
  raw=$("${cmd[@]}" 2>&1)
  if [ "$DEBUG" -eq 1 ]; then
    info "    raw: $(printf '%s' "$raw" | tr '\r\n' '  ' | cut -c1-400)"
  fi
  json=$(printf '%s\n' "$raw" | sed -n '/^{/,/^}/p')
  if [ -z "$json" ]; then
    LAST_ERR=$(printf '%s\n' "$raw" | tr -d '\r' | grep -m1 -E '\[error\]|rror' | head -n 1)
    [ -z "$LAST_ERR" ] && LAST_ERR=$(printf '%s\n' "$raw" | tr -d '\r' | grep -v '^[[:space:]]*$' | head -n 1)
    [ -z "$LAST_ERR" ] && LAST_ERR="no output (timeout?)"
    return 1
  fi
  if ! printf '%s\n' "$json" | jq -e '.download.bandwidth != null and .upload.bandwidth != null' >/dev/null 2>&1; then
    LAST_ERR=$(printf '%s\n' "$json" | jq -r '.error.message // .error // "invalid result"' 2>/dev/null | head -n 1)
    [ -z "$LAST_ERR" ] && LAST_ERR="invalid result"
    return 1
  fi
  RESULT_JSON="$json"
  return 0
}

# 字节/秒 -> Mbps（保留 1 位小数）
to_mbps() {
  awk -v b="$1" 'BEGIN { if (b == "") { print "-"; exit } printf "%.1f\n", b * 8 / 1000000 }'
}

# 毫秒取整
to_ms() {
  awk -v l="$1" 'BEGIN { if (l == "" || l == "null") { print "-"; exit } printf "%.0f\n", l }'
}

# cell <数值> <宽度> <speed|lat>
cell() {
  local v="$1" w="$2" kind="$3" int col
  if [ -z "$v" ] || [ "$v" = "-" ]; then
    printf '%s%s%s' "$C_DIM" "$(pad "-" "$w" right)" "$C_RESET"
    return
  fi
  int="${v%%.*}"
  case "$int" in ''|*[!0-9]*) int=0 ;; esac
  if [ "$kind" = "speed" ]; then
    if   [ "$int" -ge 200 ]; then col="$C_GREEN"
    elif [ "$int" -ge 50  ]; then col="$C_YELLOW"
    else                          col="$C_RED"
    fi
  else
    if   [ "$int" -le 150 ]; then col="$C_GREEN"
    elif [ "$int" -le 240 ]; then col="$C_YELLOW"
    else                          col="$C_RED"
    fi
  fi
  printf '%s%s%s' "$col" "$(pad "$v" "$w" right)" "$C_RESET"
}

# render_row <名称> <上行> <上行延迟> <下行> <下行延迟>
render_row() {
  local name="$1" up="$2" ulat="$3" down="$4" dlat="$5"
  printf '%s%s%s %s %s  %s %s' \
    "$C_CYAN" "$(pad "$name" 18 left)" "$C_RESET" \
    "$(cell "$up" 8 speed)" "$(cell "$ulat" 5 lat)" \
    "$(cell "$down" 8 speed)" "$(cell "$dlat" 5 lat)"
}

emit() {
  local line="$1"
  if [ "$MODE_JSON" -eq 0 ]; then
    printf '%s\n' "$line"
  fi
  if [ -n "$OUT_FILE" ]; then
    printf '%s\n' "$line" | sed -E "s/${ESC}\[[0-9;]*m//g" >> "$OUT_FILE"
  fi
}

# ----------------------------- IP / 环境信息 ---------------------------------
mask_ip() {
  local ip="$1"
  local parts a b
  if [[ "$ip" == *:* ]]; then
    local IFS=':'
    parts=($ip)
    a="${parts[0]:-0}"; b="${parts[1]:-0}"
    printf '%s:%s:*:*' "$a" "$b"
  else
    local IFS='.'
    parts=($ip)
    a="${parts[0]:-0}"; b="${parts[1]:-0}"
    printf '%s.%s.*.*' "$a" "$b"
  fi
}

get_ip() {
  local u
  IP=""
  for u in "https://api.ipify.org" "https://ip.sb" "https://icanhazip.com"; do
    IP=$(curl -s --max-time 6 "$u" 2>/dev/null | tr -d '[:space:]')
    if [[ "$IP" =~ ^[0-9a-fA-F:.]+$ ]]; then break; fi
    IP=""
  done
  if [ "$FULL_IP" -eq 1 ] || [ -z "$IP" ]; then
    IP_SHOW="$IP"
  else
    IP_SHOW=$(mask_ip "$IP")
  fi
  NOW=$(date '+%Y-%m-%d %H:%M:%S')
}

# ----------------------------- 渲染 ------------------------------------------
print_banner() {
  local line="********************************************************************************"
  emit "$line"
  emit "$(printf '%s%s%s' "$C_BOLD" "$(pad "$L_BANNER_TITLE" 80)" "$C_RESET")"
  emit "$(printf '%s%s%s' "$C_DIM" "$(pad "$L_SUBTITLE" 80)" "$C_RESET")"
  emit "$line"
  emit "$(printf '%s%s%s %s   %s%s%s %s   %s%s%s v%s%s' \
    "$C_DIM" "$L_IP_LABEL" "$C_RESET" "${IP_SHOW:-n/a}" \
    "$C_DIM" "$L_TIME_LABEL" "$C_RESET" "$NOW" \
    "$C_DIM" "$L_VER_LABEL" "$C_RESET" "$VERSION" "${CLI_VER:+ / CLI $CLI_VER}")"
  emit "$line"
}

print_table_header() {
  local h1 h2
  h1="$(pad "$L_H_SERVER" 18 left) $(pad "$L_H_SEND" 8 right) $(pad "$L_H_DELAY" 5 right)  $(pad "$L_H_RECV" 8 right) $(pad "$L_H_DELAY" 5 right)"
  h2="$(printf '%*s' 18 '') $(pad 'Mbps' 8 right) $(pad 'ms' 5 right)  $(pad 'Mbps' 8 right) $(pad 'ms' 5 right)"
  emit "$(printf '%s%s%s' "$C_BOLD" "$L_SECTION" "$C_RESET")"
  emit "$(printf '%s%s%s' "$C_BOLD" "$h1" "$C_RESET")"
  emit "$(printf '%s%s%s' "$C_DIM" "$h2" "$C_RESET")"
}

# ----------------------------- 主流程 ----------------------------------------
declare -A R_OK R_UP R_ULAT R_DOWN R_DLAT
JSON_RECORDS=()
PROV_LIST=()

run_tests() {
  local pkey pname codes code name sid json got total_ok
  local up_bw down_bw up down ulat dlat
  total_ok=0

  for pkey in "${PROV_LIST[@]}"; do
    pname=$(prov_name "$pkey")
    codes="${P_CODES[$pkey]:-}"
    [ -z "$codes" ] && continue
    got=0

    for code in $codes; do
      [ "$got" -ge "$SERVERS_PER" ] && break
      sid="${S_ID[$code]}"
      name=$(server_name "$code")

      info "  $L_TESTING: $pname $name (#$sid)"

      if run_speedtest "$sid"; then
        json="$RESULT_JSON"
        up_bw=$(printf '%s' "$json" | jq -r '.upload.bandwidth // empty')
        down_bw=$(printf '%s' "$json" | jq -r '.download.bandwidth // empty')
        up=$(to_mbps "$up_bw")
        down=$(to_mbps "$down_bw")
        ulat=$(to_ms "$(printf '%s' "$json" | jq -r '.upload.latency.iqm // "null"')")
        dlat=$(to_ms "$(printf '%s' "$json" | jq -r '.download.latency.iqm // "null"')")

        R_OK[$code]=1
        R_UP[$code]="$up"; R_ULAT[$code]="$ulat"
        R_DOWN[$code]="$down"; R_DLAT[$code]="$dlat"
        got=$((got + 1)); total_ok=$((total_ok + 1))

        emit "$(render_row "$name" "$up" "$ulat" "$down" "$dlat")"

        JSON_RECORDS+=("$(jq -n \
          --arg provider "${S_PV[$code]}" \
          --arg provider_zh "${S_PVZH[$code]}" \
          --arg city "${S_CITY[$code]}" \
          --arg city_zh "${S_CITYZH[$code]}" \
          --arg server_id "$sid" \
          --arg send_mbps "$up" \
          --arg send_latency_ms "$ulat" \
          --arg recv_mbps "$down" \
          --arg recv_latency_ms "$dlat" \
          '{provider:$provider, provider_zh:$provider_zh, city:$city, city_zh:$city_zh, server_id:$server_id, send_mbps:$send_mbps, send_latency_ms:$send_latency_ms, recv_mbps:$recv_mbps, recv_latency_ms:$recv_latency_ms}')")
      else
        if [ -n "$LAST_ERR" ]; then
          emit "$(printf '%s%s%s %s%s%s  %s%s%s' \
            "$C_CYAN" "$(pad "$name" 18 left)" "$C_RESET" \
            "$C_RED" "$L_FAILED" "$C_RESET" \
            "$C_DIM" "$(printf '%s' "$LAST_ERR" | tr -d '\r' | cut -c1-72)" "$C_RESET")"
        else
          emit "$(printf '%s%s%s %s%s%s' "$C_CYAN" "$(pad "$name" 18 left)" "$C_RESET" "$C_RED" "$L_FAILED" "$C_RESET")"
        fi
      fi
    done

    if [ "$got" -eq 0 ]; then
      emit "$(printf '%s  %s%s' "$C_YELLOW" "$L_NO_RESULT" "$C_RESET")"
    fi
  done

  if [ "$total_ok" -eq 0 ]; then
    warn "$L_NONE"
    if [ "$DEBUG" -eq 0 ]; then
      info "  $L_ALL_FAIL"
    fi
    info "  $L_MANUAL_DIAG"
  fi
}

print_summary() {
  local pkey pname code cnt s_up s_down s_ulat s_dlat
  local avg_up avg_down avg_ulat avg_dlat any=0

  emit ""
  emit "$(printf '%s%s%s' "$C_BOLD" "$L_SUMMARY" "$C_RESET")"

  for pkey in "${PROV_LIST[@]}"; do
    pname=$(prov_name "$pkey")
    cnt=0; s_up=0; s_down=0; s_ulat=0; s_dlat=0
    for code in ${P_CODES[$pkey]:-}; do
      [ "${R_OK[$code]:-0}" = "1" ] || continue
      cnt=$((cnt + 1))
      s_up=$(awk -v a="$s_up" -v b="${R_UP[$code]}" 'BEGIN { printf "%.3f", a + b }')
      s_down=$(awk -v a="$s_down" -v b="${R_DOWN[$code]}" 'BEGIN { printf "%.3f", a + b }')
      s_ulat=$(awk -v a="$s_ulat" -v b="${R_ULAT[$code]}" 'BEGIN { printf "%.3f", a + b }')
      s_dlat=$(awk -v a="$s_dlat" -v b="${R_DLAT[$code]}" 'BEGIN { printf "%.3f", a + b }')
    done
    [ "$cnt" -eq 0 ] && continue
    any=1
    avg_up=$(awk -v s="$s_up" -v c="$cnt" 'BEGIN { printf "%.1f", s / c }')
    avg_down=$(awk -v s="$s_down" -v c="$cnt" 'BEGIN { printf "%.1f", s / c }')
    avg_ulat=$(awk -v s="$s_ulat" -v c="$cnt" 'BEGIN { printf "%.0f", s / c }')
    avg_dlat=$(awk -v s="$s_dlat" -v c="$cnt" 'BEGIN { printf "%.0f", s / c }')

    emit "$(printf '  %s%s%s  %s  %s %s  %s %s  %s %s/%s ms  (%s%s %s%s)' \
      "$C_CYAN" "$(pad "$pname" 6 left)" "$C_RESET" \
      "$L_AVG" \
      "$L_UP" "$(cell "$avg_up" 8 speed)" \
      "$L_DOWN" "$(cell "$avg_down" 8 speed)" \
      "$L_H_DELAY" "$(cell "$avg_ulat" 4 lat)" "$(cell "$avg_dlat" 4 lat)" \
      "$C_DIM" "$cnt" "$L_SRV" "$C_RESET")"
  done

  if [ "$any" -eq 0 ]; then
    emit "  -"
  fi
}

emit_json() {
  if [ "${#JSON_RECORDS[@]}" -gt 0 ]; then
    printf '%s\n' "${JSON_RECORDS[@]}" | jq -s \
      --arg ip "$IP" --arg time "$NOW" --arg version "$VERSION" \
      '{ip:$ip, time:$time, version:$version, results:.}'
  else
    jq -n --arg ip "$IP" --arg time "$NOW" --arg version "$VERSION" \
      '{ip:$ip, time:$time, version:$version, results:[]}'
  fi
}

main() {
  parse_args "$@"
  init_colors
  setup_locale
  init_lang

  ensure_dependencies
  get_cli_version
  load_servers
  get_ip

  # 解析要测的运营商列表
  local item seen
  local IFS=','
  for item in $PROVIDERS; do
    item=$(printf '%s' "$item" | tr 'A-Z' 'a-z' | tr -d '[:space:]')
    case "$item" in
      1) item="ct" ;;
      2) item="cu" ;;
      3) item="cm" ;;
      4) item="ce" ;;
    esac
    case "$item" in
      ct|cu|cm|ce)
        seen=0
        for p in "${PROV_LIST[@]}"; do [ "$p" = "$item" ] && seen=1; done
        [ "$seen" -eq 0 ] && PROV_LIST+=("$item")
        ;;
    esac
  done
  unset IFS
  if [ "${#PROV_LIST[@]}" -eq 0 ]; then
    PROV_LIST=(ct cu cm)
  fi

  if [ -n "$OUT_FILE" ]; then
    : > "$OUT_FILE" 2>/dev/null || { warn "无法写入输出文件: $OUT_FILE"; OUT_FILE=""; }
  fi

  trap 'printf "\n"; exit 130' INT TERM

  print_banner
  print_table_header
  run_tests
  print_summary

  if [ "$MODE_JSON" -eq 1 ]; then
    emit_json
  fi

  printf '%s%s%s\n' "$C_DIM" "$L_DONE" "$C_RESET" >&2
}

main "$@"
