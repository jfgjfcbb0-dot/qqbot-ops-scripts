#!/system/bin/sh
# 电池守护：充电阈值(80/75) + 温度保护 + JEITA 温控
# 由 service.d 开机拉起；也可手动执行

BAT=/sys/class/power_supply/battery
LOG=/sdcard/Download/qqbot/batt_guard.log
MAX_CAP=80
MIN_CAP=75
TEMP_HIGH=420000     # 42.0C (battery temp 单位 0.001C)
TEMP_RESUME=380000   # 38.0C

log(){ echo "[$(date '+%F %T')] $*" >> "$LOG"; }

# 启用 JEITA 芯片级温控
echo 1 > $BAT/sw_jeita_enabled 2>/dev/null
log "JEITA 已启用"

suspended=0
while true; do
  cap=$(cat $BAT/capacity 2>/dev/null)
  stat=$(cat $BAT/status 2>/dev/null)
  temp=$(cat $BAT/temp 2>/dev/null)
  [ -z "$cap" ] && { sleep 60; continue; }

  # 温度保护优先
  if [ "$temp" -ge "$TEMP_HIGH" ] 2>/dev/null; then
    if [ "$suspended" -eq 0 ]; then
      echo 1 > $BAT/input_suspend 2>/dev/null
      suspended=1
      log "温度过高 ${temp} -> 暂停充电"
    fi
  elif [ "$suspended" -eq 1 ] && [ "$temp" -le "$TEMP_RESUME" ] 2>/dev/null; then
    echo 0 > $BAT/input_suspend 2>/dev/null
    suspended=0
    log "温度回落 ${temp} -> 恢复充电"
  fi

  # 充电阈值（仅在未因温度暂停时生效）
  if [ "$suspended" -eq 0 ]; then
    if [ "$cap" -ge "$MAX_CAP" ] 2>/dev/null && [ "$stat" = "Charging" ]; then
      echo 1 > $BAT/input_suspend 2>/dev/null
      suspended=2
      log "容量 ${cap}% >= ${MAX_CAP}% -> 停止充电(护电池)"
    elif [ "$suspended" -eq 2 ] && [ "$cap" -le "$MIN_CAP" ] 2>/dev/null; then
      echo 0 > $BAT/input_suspend 2>/dev/null
      suspended=0
      log "容量 ${cap}% <= ${MIN_CAP}% -> 恢复充电"
    fi
  fi

  sleep 120
done
