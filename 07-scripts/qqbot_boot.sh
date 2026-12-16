#!/system/bin/sh
# Magisk 开机自启：QQ机器人（NapCat + AstrBot）
# 位置: /data/adb/service.d/qqbot_boot.sh

export PATH=/system/bin:/system/xbin:/data/data/com.example.agenthost/files/usr/bin:$PATH

OP=/data/user/0/com.example.agenthost/files
ROOTFS=$OP/usr/var/lib/proot-distro/installed-rootfs/ubuntu
PROOT=$OP/usr/bin/proot
SHM=/data/local/tmp/shm
LOG=/sdcard/Download/qqbot/boot.log
SCRIPT=/sdcard/Download/qqbot/start_qqbot.sh

export PROOT_TMP_DIR=/data/local/tmp/proot_tmp
mkdir -p "$PROOT_TMP_DIR" 2>/dev/null
chmod 777 "$PROOT_TMP_DIR" 2>/dev/null
mkdir -p "$SHM" 2>/dev/null
chmod 1777 "$SHM" 2>/dev/null
mkdir -p /sdcard/Download/qqbot 2>/dev/null

# SELinux: 允许 magisk 域访问 Operit 应用数据（重启后 --live 会丢，需重新打）
/data/adb/magisk/magiskpolicy --live \
  "allow magisk app_data_file file *" \
  "allow magisk app_data_file dir *" \
  "allow magisk app_data_file lnk_file *" \
  "allow magisk app_data_file fifo_file *" \
  "allow magisk app_data_file sock_file *" 2>/dev/null

# 等存储/rootfs 就绪
i=0
while [ $i -lt 60 ]; do
  [ -d "$ROOTFS" ] && [ -d /storage/emulated/0 ] && [ -f "$SCRIPT" ] && break
  sleep 2
  i=$((i+1))
done

# 修复 uv 包权限（避免 proot 内命名空间包问题）
V=$ROOTFS/opt/astrbot/.venv
chmod -R a+rX "$V" 2>/dev/null
chmod -R a+rX "$ROOTFS/root/.cache/uv" 2>/dev/null

echo "[$(date '+%F %T')] boot hook (wait ${i}x2s) shm=$SHM" >> "$LOG"

# setsid 调 proot。关键绑定：
#  -b $SHM:/dev/shm   Chromium/QQ 必需（用 /data/local/tmp/shm 避开 SELinux app_data_file）
#  -b /data/data/...   uv 的 .l2s 符号链接目标是 Android 绝对路径，必须绑定
setsid "$PROOT" -0 -r "$ROOTFS" --link2symlink \
  -b /dev -b /proc -b /sys -b /dev/pts \
  -b "$SHM:/dev/shm" \
  -b /proc/self/fd:/dev/fd \
  -b /storage/emulated/0:/sdcard -b /storage/emulated/0 \
  -b /data/local/tmp \
  -b /data/user/0/com.example.agenthost \
  -b /data/user/0/com.example.agenthost:/data/data/com.example.agenthost \
  -w /root \
  /usr/bin/env -i HOME=/root TERM=xterm-256color LANG=en_US.UTF-8 \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  /bin/bash "$SCRIPT" \
  >> "$LOG" 2>&1 &

BGPID=$!
echo "[$(date '+%F %T')] 已下发启动 pid=$BGPID (SHM=$SHM)" >> "$LOG"
exit 0
