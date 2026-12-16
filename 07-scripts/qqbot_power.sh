#!/system/bin/sh
# Magisk 开机自启：QQ机器人功耗优化（先于 proot 启动执行）
# 位置: /data/adb/service.d/qqbot_power.sh
LOG=/sdcard/Download/qqbot/power.log
echo "[$(date '+%F %T')] power hook start" >> "$LOG"

# 等系统起来
sleep 30

# 1) 强制停止高耗电应用（充满电也不停，避免反复重启消耗）
for pkg in info.muge.appshare com.microsoft.emmx com.huawei.hwid com.huawei.appmarket; do
  am force-stop "$pkg" 2>/dev/null
  echo "  stopped $pkg" >> "$LOG"
done

# 2) 限制 CPU 上限频率（降功耗降温）
for c in 0 1 2 3; do echo 1401600 > /sys/devices/system/cpu/cpu$c/cpufreq/scaling_max_freq 2>/dev/null; done
for c in 4 5 6 7; do echo 1747200 > /sys/devices/system/cpu/cpu$c/cpufreq/scaling_max_freq 2>/dev/null; done
echo "  cpu max freq limited" >> "$LOG"

# 3) 降低 KSM/LMK 激进程度(可选，轻量)
# 以上两步为主

echo "[$(date '+%F %T')] power hook done" >> "$LOG"
