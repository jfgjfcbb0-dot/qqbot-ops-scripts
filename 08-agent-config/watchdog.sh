#!/system/bin/sh
# WebShare 看门狗：每 30 秒检查端口 5200，挂了自动拉起
# 由 Magisk 开机脚本拉起，独立于任何终端会话

APPDIR=/sdcard/Download/webshare
LOG=$APPDIR/watchdog.log
PORT_HEX=1450          # 5200 的十六进制
LAUNCH=$APPDIR/run_android.sh
INTERVAL=30

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> "$LOG"; }

# 检查 5200 是否处于 LISTEN(0A) 状态
port_ok() {
  awk -v p=":$PORT_HEX" '$2 ~ p && $4 == "0A" {found=1} END{exit found?0:1}' /proc/net/tcp /proc/net/tcp6 2>/dev/null
}

log "看门狗启动 (pid $$)"
while true; do
  if port_ok; then
    :
  else
    log "端口 5200 无监听，正在拉起服务..."
    sh "$LAUNCH"
    sleep 5
    if port_ok; then
      log "拉起成功"
    else
      log "拉起后仍未监听，等待下一轮重试"
    fi
  fi
  sleep "$INTERVAL"
done