#!/bin/bash
# WebShare 控制脚本：start / stop / restart / status
# 智能适配：
#   - 系统跑的是 systemd 且已安装 webshare.service -> 自动用 systemctl
#   - 否则（如 MX Linux 默认 sysvinit）            -> 自动用 nohup 后台跑
# 你只跑同一条命令，环境自动选。
#
# 用法：
#   ./webshare.sh start    启动
#   ./webshare.sh stop     停止
#   ./webshare.sh restart  重启
#   ./webshare.sh status   查看状态 + 访问地址

set -e
cd "$(dirname "$(readlink -f "$0")")"

PYFILE="$(pwd)/webshare.py"
PIDFILE="$(pwd)/webshare.pid"
PORT=$(grep -E '^port\s*=' webshare.conf 2>/dev/null | head -1 | awk '{print $3}')
UNAME=$(whoami)
HERE="$(pwd)"

usage() { echo "用法: $0 {start|stop|restart|status}"; exit 1; }

# ---- 环境检测：能否走 systemd ----
systemd_ready() {
    command -v systemctl >/dev/null 2>&1 || return 1
    [ "$(ps -p 1 -o comm= 2>/dev/null)" = "systemd" ] || return 1
    # 服务已安装？
    systemctl list-unit-files 2>/dev/null | grep -q '^webshare.service' || return 1
    return 0
}

# ---- nohup 模式的状态 ----
get_pid() { [ -f "$PIDFILE" ] && cat "$PIDFILE" 2>/dev/null || echo ""; }
is_running() { local p; p=$(get_pid); [ -n "$p" ] && kill -0 "$p" 2>/dev/null; }

show_addr() {
    local ip; ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    echo "本机IP: $ip"
    echo "访问地址: http://$ip:$PORT  (用户名任意, 密码见 webshare.conf)"
}

# ====================== systemd 分支 ======================
sd_start() {
    mkdir -p share tmp
    sudo systemctl start webshare
    echo "✅ WebShare 已通过 systemd 启动（开机自启 + 崩溃自动重启）"
    show_addr
}
sd_stop()    { sudo systemctl stop webshare; echo "已停止"; }
sd_restart() { sudo systemctl restart webshare; echo "已重启"; show_addr; }
sd_status()  {
    if systemctl is-active --quiet webshare; then
        echo "状态: systemd 运行中 (enabled=$(systemctl is-enabled webshare 2>/dev/null))"
        show_addr
    else
        echo "状态: systemd 未运行"
    fi
}

# ====================== nohup 分支 ======================
nh_start() {
    command -v python3 >/dev/null 2>&1 || { echo "错误: 未找到 python3"; exit 1; }
    mkdir -p share tmp
    if is_running; then echo "WebShare 已在运行 (PID $(get_pid))"; nh_status; exit 0; fi
    if command -v ss >/dev/null 2>&1; then
        ss -tulpn 2>/dev/null | grep ":$PORT" | awk '{print $6}' | cut -d/ -f1 | xargs -r kill 2>/dev/null || true
    fi
    nohup python3 "$PYFILE" >/dev/null 2>&1 &
    echo $! > "$PIDFILE"
    sleep 1
    if is_running; then
        echo "✅ WebShare 已在后台启动（nohup 模式）"
        nh_status
    else
        echo "❌ 启动失败，手动排查：python3 \"$PYFILE\""
        rm -f "$PIDFILE"; exit 1
    fi
}
nh_stop() {
    if is_running; then kill "$(get_pid)" && echo "已停止 (PID $(get_pid))"; else echo "WebShare 未在运行"; fi
    rm -f "$PIDFILE"
}
nh_restart() { nh_stop; nh_start; }
nh_status() {
    if is_running; then
        echo "状态: 运行中 (PID $(get_pid), 端口 $PORT)"
        show_addr
    else
        echo "状态: 未运行"
    fi
}

# ====================== 路由 ======================
case "${1:-}" in
    start)
        if systemd_ready; then sd_start; else nh_start; fi ;;
    stop)
        if systemd_ready; then sd_stop; else nh_stop; fi ;;
    restart)
        if systemd_ready; then sd_restart; else nh_restart; fi ;;
    status)
        if systemd_ready; then sd_status; else nh_status; fi ;;
    *) usage ;;
esac
