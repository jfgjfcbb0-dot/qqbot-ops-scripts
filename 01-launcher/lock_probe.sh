#!/system/bin/sh
# 锁屏断访问排查：高频采样 WiFi/进程/端口/唤醒
LOG=/sdcard/Download/qqbot/lock_probe.log
echo "===== lock_probe start $(date '+%m-%d %H:%M:%S') =====" >> $LOG
for i in $(seq 1 90); do
  TS=$(date '+%H:%M:%S')
  WIFI=$(dumpsys wifi 2>/dev/null | grep -m1 -E 'Wi-Fi is|mNetworkInfo|mWifiInfo' | head -c 80)
  WSTATE=$(dumpsys wifi 2>/dev/null | grep -m1 'Supplicant state:' | head -c 60)
  IP=$(ip addr show wlan0 2>/dev/null | grep 'inet ' | awk '{print $2}')
  SCR=$(dumpsys power 2>/dev/null | grep -m1 'mWakefulness=')
  MAIN=$(pgrep -f 'main.py' | head -1)
  PROXY=$(pgrep -f 'dashboard_proxy.py' | head -1)
  P6185=$(netstat -tln 2>/dev/null | grep -c ':6185 ')
  P6186=$(netstat -tln 2>/dev/null | grep -c ':6186 ')
  C85=$(curl -s -m 3 -o /dev/null -w '%{http_code}' http://127.0.0.1:6185/ 2>/dev/null)
  echo "[$TS] scr=${SCR##*=} ip=${IP:-none} main=${MAIN:-x} proxy=${PROXY:-x} L85=$P6185 L86=$P6186 c85=$C85 | $WIFI" >> $LOG
  sleep 2
done
echo "===== lock_probe end $(date '+%m-%d %H:%M:%S') =====" >> $LOG
