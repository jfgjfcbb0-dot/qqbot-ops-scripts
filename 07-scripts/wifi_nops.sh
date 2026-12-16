#!/system/bin/sh
# wifi_nops v2：强力关闭 WiFi 省电模式（对抗系统每小时复位）
# 变更：轮询 30s -> 5s；新增 wifi_wakeup_enabled=0；记录复位频率

LOG=/sdcard/Download/qqbot/wifi_nops.log
echo "===== wifi_nops v2 start $(date '+%m-%d %H:%M:%S') =====" >> $LOG

# 等 boot 完成
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done
sleep 15

# 等 wlan0 就绪
i=0
while [ $i -lt 60 ]; do
  iw dev wlan0 get power_save >/dev/null 2>&1 && break
  sleep 2
  i=$((i+1))
done

# 全局策略：WiFi 永不休眠
settings put global wifi_sleep_policy 0 2>/dev/null
settings put global wifi_scan_always_enabled 0 2>/dev/null
settings put global wifi_wakeup_enabled 0 2>/dev/null
echo "[cfg] sleep_policy=$(settings get global wifi_sleep_policy) wakeup=$(settings get global wifi_wakeup_enabled)" >> $LOG

# 统计：本轮累计复位次数
CNT=0
while true; do
  PS=$(iw dev wlan0 get power_save 2>/dev/null)
  case "$PS" in
    *on*)
      iw dev wlan0 set power_save off 2>>$LOG
      CNT=$((CNT+1))
      echo "[$(date '+%m-%d %H:%M:%S')] #$CNT on->off ($(iw dev wlan0 get power_save 2>/dev/null))" >> $LOG
      # 顺带重启 ntpd 无必要；仅确保策略不回退
      settings put global wifi_sleep_policy 0 2>/dev/null
      ;;
  esac
  sleep 5
done