#!/system/bin/sh
# Magisk service.d 开机自动NTP校时
sleep 25
# 重新写入阿里云NTP服务器（防止重启丢失设置）
settings put global ntp_server ntp1.aliyun.com
# 开启系统自动时间
settings put global auto_time 1

# 用busybox ntp同步阿里云时间，需要你的系统有busybox
busybox ntpd -p ntp1.aliyun.com -q

# 备选：没有busybox，用系统自带方式触发一次时间刷新
# settings put global auto_time 0
# sleep 2
# settings put global auto_time 1

echo "✅ NTP校时完成" >> /data/ntp_log.txt
