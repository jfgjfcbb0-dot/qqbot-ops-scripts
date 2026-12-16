#!/system/bin/sh
# 部署 batt_guard v2：替换旧脚本并重启守护
set -x
OLD=/data/adb/service.d/batt_guard.sh
NEWSRC=/sdcard/Download/qqbot/batt_guard_v2.sh

cp -f "$OLD" "$OLD.bak_before_v2" 2>/dev/null
cp -f "$NEWSRC" "$OLD"
chmod 755 "$OLD"

# 杀掉旧守护
for p in $(pgrep -f batt_guard.sh); do kill -9 $p 2>/dev/null; done

# 启动新守护（setsid 脱离）
setsid nohup "$OLD" >/dev/null 2>&1 &

echo "deployed pid=$!"
pgrep -af batt_guard.sh
cat /sys/class/power_supply/battery/input_suspend
