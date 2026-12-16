#!/system/bin/sh
# mem_guard.sh - 内存保护守护 (A方案永久化)
# 作用:
#   1) 限制 Edge / 手机QQ 后台运行 (appops deny) - 防偷偷复活
#   2) 给 AstrBot / NapCat 设 oom_score_adj=-1000 - 防被 LMK 杀
#   3) 定期清理 Edge 闲置 sandbox 子进程 - 释放内存
# 部署: /data/adb/service.d/mem_guard.sh (755)

LOG=/sdcard/Download/qqbot/mem_guard.log

log() { echo "[$(date '+%F %T')] $*" >> "$LOG"; }

# 等开机完成
for i in $(seq 1 60); do
  [ "$(getprop sys.boot_completed)" = "1" ] && break
  sleep 2
done
sleep 20
log "mem_guard 启动"

# ① appops 限制 (开机后设置一次)
cmd appops set com.microsoft.emmx RUN_IN_BACKGROUND deny 2>/dev/null
cmd appops set com.microsoft.emmx RUN_ANY_IN_BACKGROUND deny 2>/dev/null
cmd appops set com.tencent.mobileqq RUN_IN_BACKGROUND deny 2>/dev/null
cmd appops set com.tencent.mobileqq RUN_ANY_IN_BACKGROUND deny 2>/dev/null
log "appops: Edge/手机QQ 后台已限制"

# 主循环
RESET_CNT=0
while true; do
  # ② 保护 AstrBot / NapCat / QQ
  for p in $(pgrep -f 'main.py' 2>/dev/null) $(pgrep -f 'opt/QQ/qq' 2>/dev/null); do
    echo -1000 > /proc/$p/oom_score_adj 2>/dev/null
  done

  # ③ 清理 Edge 闲置 sandbox (只杀 sandboxed_process0, 不影响主进程/标签页)
  for p in $(pgrep -f 'emmx:sandboxed_process0' 2>/dev/null); do
    kill -9 $p 2>/dev/null
    RESET_CNT=$((RESET_CNT+1))
  done

  # ④ 周期性重新确认 appops (防系统重置)
  cmd appops set com.microsoft.emmx RUN_IN_BACKGROUND deny 2>/dev/null
  cmd appops set com.tencent.mobileqq RUN_IN_BACKGROUND deny 2>/dev/null

  sleep 60
done
