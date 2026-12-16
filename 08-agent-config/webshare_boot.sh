#!/system/bin/sh
# Magisk 开机脚本：/data/adb/service.d/webshare_boot.sh
# Magisk 以 root 在系统启动完成后执行本脚本

export PATH=/system/bin:/system/xbin:/data/data/com.example.agenthost/files/usr/bin:$PATH

APPDIR=/sdcard/Download/webshare
LOG=$APPDIR/boot.log

# 等存储就绪
i=0
while [ $i -lt 60 ]; do
  [ -d "$APPDIR" ] && [ -d /storage/emulated/0 ] && break
  sleep 2
  i=$((i+1))
done

echo "[$(date '+%Y-%m-%d %H:%M:%S')] boot hook 执行 (wait ${i}x2s)" >> "$LOG"

# 1) 拉起服务
sh "$APPDIR/run_android.sh"

# 2) 拉起看门狗（setsid 完全脱离父进程；已在跑就不重复起）
if ! pgrep -f watchdog.sh >/dev/null 2>&1; then
  setsid sh "$APPDIR/watchdog.sh" >/dev/null 2>&1 &
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] watchdog 已拉起" >> "$LOG"
else
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] watchdog 已在运行" >> "$LOG"
fi

exit 0