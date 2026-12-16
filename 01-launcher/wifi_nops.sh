#!/system/bin/sh
# 关闭 WiFi 省电模式，解决锁屏后访问延迟暴增/断连
# 延迟启动，等 boot 完成 + WiFi 就绪
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done
sleep 20

LOG=/sdcard/Download/qqbot/wifi_nops.log
echo "===== wifi_nops start $(date '+%m-%d %H:%M:%S') =====" >> $LOG

# 全局策略：永不休眠
settings put global wifi_sleep_policy 0 2>/dev/null
echo "[cfg] wifi_sleep_policy=$(settings get global wifi_sleep_policy)" >> $LOG

# 关掉扫描节流
settings put global wifi_scan_always_enabled 0 2>/dev/null

# 主循环：持续确保 power_save off（重启 WiFi 后会被重置，需反复设）
while true; do
  PS=$(iw dev wlan0 get power_save 2>/dev/null)
  case "$PS" in
    *on*)
      iw dev wlan0 set power_save off 2>>$LOG
      echo "[$(date '+%H:%M:%S')] power_save was on -> set off ($(iw dev wlan0 get power_save 2>/dev/null))" >> $LOG
      ;;
  esac
  sleep 30
done