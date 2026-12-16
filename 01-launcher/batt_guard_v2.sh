#!/system/bin/sh
# 电池守护 v2 - 针对电量计失效坏电池的修正版
# 关键: 删除按百分比停充逻辑! 该电池 capacity 虚报(85%时实际已临界),
#       任何按百分比切断充电的行为都会导致突然关机.
# 策略: 永远允许充电 + 仅温度安全保护 + 放电告警

BAT=/sys/class/power_supply/battery
LOG=/sdcard/Download/qqbot/batt_guard.log

TEMP_HIGH=420000
TEMP_RESUME=380000

log(){ echo "[$(date '+%F %T')] $*" >> "$LOG"; }

echo 1 > $BAT/sw_jeita_enabled 2>/dev/null
echo 0 > $BAT/input_suspend 2>/dev/null
log "batt_guard v2 启动: 永久允许充电, 仅温度保护"

suspended=0
discharge_warned=0
while true; do
  temp=$(cat $BAT/temp 2>/dev/null)
  stat=$(cat $BAT/status 2>/dev/null)
  cap=$(cat $BAT/capacity 2>/dev/null)
  volt=$(cat $BAT/voltage_now 2>/dev/null)

  if [ -n "$temp" ]; then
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
  fi

  if [ "$suspended" -eq 0 ]; then
    cur=$(cat $BAT/input_suspend 2>/dev/null)
    if [ "$cur" != "0" ]; then
      echo 0 > $BAT/input_suspend 2>/dev/null
      log "兜底: 充电被意外关闭($cur), 已恢复"
    fi
  fi

  if [ "$stat" = "Discharging" ]; then
    if [ "$discharge_warned" -eq 0 ]; then
      log "告警: 检测到 Discharging! cap=${cap}% volt=${volt}"
      discharge_warned=1
    fi
  else
    discharge_warned=0
  fi

  sleep 60
done
