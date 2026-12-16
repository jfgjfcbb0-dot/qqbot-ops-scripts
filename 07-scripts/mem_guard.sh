#!/system/bin/sh
# mem_guard.sh - 内存保护守护 v3
# 作用:
#   1) 限制 Edge 后台运行 (appops deny) - 防偷偷复活; 手机QQ 已移除(2026-12-03)
#   2) 给 AstrBot / NapCat 设 oom_score_adj=-1000 - 防被 LMK 杀
#   3) 仅当 MemFree 低于阈值时, 才清理 Edge 闲置 sandbox - 避免误伤
# 部署: /data/adb/service.d/mem_guard.sh (755)
# 版本: v3  2026-10-19 (v3: 自身与 hb_guard 也纳入 oom 保护, 重启后持久生效)

LOG=/sdcard/Download/qqbot/mem_guard.log
THRESHOLD_MB=50          # MemFree 低于此值(MB)才触发清理
CHECK_INTERVAL=30        # 主循环间隔(秒)

log() { echo "[$(date '+%F %T')] $*" >> "$LOG"; }

# 等开机完成
for i in $(seq 1 60); do
  [ "$(getprop sys.boot_completed)" = "1" ] && break
  sleep 2
done
sleep 20
log "mem_guard v3 启动(含守护自身) (温和模式, 阈值 ${THRESHOLD_MB}MB)"

# ① appops 限制 (开机后设置一次)
cmd appops set com.microsoft.emmx RUN_IN_BACKGROUND deny 2>/dev/null
cmd appops set com.microsoft.emmx RUN_ANY_IN_BACKGROUND deny 2>/dev/null
log "appops: Edge 后台已限制"

# 主循环
KILL_CNT=0
while true; do
  # ② 保护 AstrBot / NapCat / QQ + 守护自身(mem_guard/hb_guard)
  for p in $(pgrep -f 'main.py' 2>/dev/null) $(pgrep -f 'opt/QQ/qq' 2>/dev/null) $(pgrep -f 'mem_guard.sh' 2>/dev/null) $(pgrep -f 'hb_guard.sh' 2>/dev/null); do
    echo -1000 > /proc/$p/oom_score_adj 2>/dev/null
  done

  # ③ 读 MemFree (KB -> MB)
  FREE_KB=$(awk '/MemFree/ {print $2}' /proc/meminfo 2>/dev/null)
  FREE_MB=$(( ${FREE_KB:-0} / 1024 ))

  # 只在内存告急时才清理 Edge sandbox
  if [ "$FREE_MB" -lt "$THRESHOLD_MB" ]; then
    N=0
    for p in $(pgrep -f 'emmx:sandboxed_process0' 2>/dev/null); do
      kill -9 $p 2>/dev/null && N=$((N+1))
    done
    if [ "$N" -gt 0 ]; then
      KILL_CNT=$((KILL_CNT+1))
      FREE_AFTER=$(( $(awk '/MemFree/ {print $2}' /proc/meminfo 2>/dev/null) / 1024 ))
      log "内存告急(${FREE_MB}MB) -> 清理 ${N} 个 Edge sandbox, 后 ${FREE_AFTER}MB (累计${KILL_CNT}次)"
    fi
  fi

  # ④ 周期性重新确认 appops (防系统重置)
  cmd appops set com.microsoft.emmx RUN_IN_BACKGROUND deny 2>/dev/null

  sleep $CHECK_INTERVAL
done
