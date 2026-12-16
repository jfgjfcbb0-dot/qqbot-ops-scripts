#!/system/bin/sh
# hb_guard.sh - 心跳保活守护 v3
# v3 新增: 连通性探测。端口在 LISTEN 但 HTTP 无应答 -> 判定僵死并重启
#         可自愈 Errno 38 那类 "进程活着但服务已死" 的孤儿态
# 逻辑: 每 60s 检查 mem_guard / AstrBot / watchdog / 6185 真实应答
LOG=/sdcard/Download/qqbot/hb_guard.log
BOOT=/data/adb/service.d/qqbot_boot.sh
MEMG=/data/adb/service.d/mem_guard.sh
MISS=0
WDMISS=0
HFAIL=0
DEAD_LIMIT=3

log() { echo "[$(date '+%F %T')] $*" >> "$LOG"; }

# 端口是否 LISTEN: 0=是 1=否
port_listening() {
  netstat -tln 2>/dev/null | grep -q ":$1 .*LISTEN"
}

# AstrBot 健康: 0=正常 1=僵死(端口开但不应答) 2=未就绪(端口没开)
probe_astrbot() {
  _code=""
  if ! port_listening 6185; then
    return 2
  fi
  _code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 http://127.0.0.1:6185/ 2>/dev/null)
  case "$_code" in
    200|301|302|401|403) return 0 ;;
    *) return 1 ;;
  esac
}

# 递归杀进程树(先子后父), 避免只杀父导致子进程被 init 收养成孤儿
kill_tree() {
  for c in $(pgrep -P "$1" 2>/dev/null); do
    kill_tree "$c"
  done
  kill -9 "$1" 2>/dev/null
}

# 彻底重启: 先杀占端口的业务 -> 再杀整棵 watchdog 树 -> 最后重跑 boot
restart_all() {
  log "重启: 杀 main.py 与 proxy"
  for p in $(pgrep -f 'main.py' 2>/dev/null) $(pgrep -f 'qqbot/proxy' 2>/dev/null); do
    kill -9 "$p" 2>/dev/null && log "  killed $p"
  done
  sleep 2
  log "重启: 杀 start_qqbot 进程树"
  for p in $(pgrep -f 'start_qqbot\.sh' 2>/dev/null); do
    kill_tree "$p"
  done
  sleep 2
  rm -f /tmp/.X77-lock /tmp/.X11-unix/X77 2>/dev/null
  log "重启: 下发 qqbot_boot.sh"
  setsid sh "$BOOT" >> /sdcard/Download/qqbot/boot.log 2>&1 &
  HFAIL=0
  MISS=0
  WDMISS=0
  sleep 300
}

for i in $(seq 1 60); do
  [ "$(getprop sys.boot_completed)" = "1" ] && break
  sleep 2
done
sleep 60
log "hb_guard v3 启动(含连通性探测)"

while true; do
  # --- 保活 mem_guard ---
  if ! pgrep -f 'mem_guard.sh' >/dev/null 2>&1; then
    log "mem_guard 不在, 重新启动"
    setsid sh "$MEMG" >/dev/null 2>&1 &
  fi

  # --- 检测 AstrBot 进程 ---
  if pgrep -f 'main.py' >/dev/null 2>&1; then
    if [ "$MISS" -gt 0 ]; then log "AstrBot 回来了 (此前缺失 ${MISS} 次)"; fi
    MISS=0
  else
    MISS=$((MISS+1))
    log "AstrBot 缺失 (第 ${MISS} 次)"
    if [ "$MISS" -ge 3 ]; then
      if pgrep -f 'start_qqbot.sh' >/dev/null 2>&1; then
        log "start_qqbot.sh 仍在运行, 可能初始化中, 跳过"
      else
        log "watchdog 也已消失 -> 重跑 qqbot_boot.sh"
        setsid sh "$BOOT" >> /sdcard/Download/qqbot/boot.log 2>&1 &
        MISS=0
        sleep 120
      fi
    fi
  fi

  # --- 检测 watchdog ---
  if pgrep -f "start_qqbot.sh" >/dev/null 2>&1; then
    WDMISS=0
  else
    WDMISS=$((WDMISS+1))
    log "watchdog 缺失 (第 ${WDMISS} 次)"
    if [ "$WDMISS" -ge 2 ]; then
      log "watchdog 已消失 -> 重跑 qqbot_boot.sh"
      setsid sh "$BOOT" >> /sdcard/Download/qqbot/boot.log 2>&1 &
      WDMISS=0
      sleep 120
    fi
  fi

  # --- v3 新增: 连通性探测(进程活着不等于服务活着) ---
  if pgrep -f 'main.py' >/dev/null 2>&1; then
    probe_astrbot
    _st=$?
    if [ "$_st" -eq 1 ]; then
      HFAIL=$((HFAIL+1))
      log "6185 端口开但无应答 (第 ${HFAIL}/${DEAD_LIMIT} 次, HTTP=${_code})"
      if [ "$HFAIL" -ge "$DEAD_LIMIT" ]; then
        log "连续 ${HFAIL} 次无应答 -> 判定僵死, 开始重启"
        restart_all
      fi
    elif [ "$_st" -eq 0 ]; then
      if [ "$HFAIL" -gt 0 ]; then log "6185 恢复正常 (此前失败 ${HFAIL} 次)"; fi
      HFAIL=0
    else
      if [ "$HFAIL" -gt 0 ]; then log "6185 未监听, 疑似启动中 -> 重置计数"; fi
      HFAIL=0
    fi
  fi

  sleep 60
done
