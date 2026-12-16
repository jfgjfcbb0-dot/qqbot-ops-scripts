#!/system/bin/sh
# WebShare 启动器（Android root + proot 直跑，不依赖 Operit 终端会话）
# 由 Magisk service.d 或看门狗调用

export PATH=/system/bin:/system/xbin:/data/data/com.example.agenthost/files/usr/bin:$PATH

BIN=/data/data/com.example.agenthost/files/usr/bin
ROOTFS=/data/data/com.example.agenthost/files/usr/var/lib/proot-distro/installed-rootfs/ubuntu
APPDIR=/sdcard/Download/webshare
PTMP=/data/local/tmp/proot_ws
LOG=$APPDIR/run.log

mkdir -p "$PTMP" "$APPDIR/tmp"
chmod 777 "$PTMP" 2>/dev/null

# 杀掉旧实例
# 2026-12-06 修复: 原实现用 tr 逐个读 /proc/*/cmdline,
# 遍历途中进程死亡时 tr 会卡死(实测占满一个核心 1031s CPU),
# 改用 pgrep 直接匹配, 避开读 procfs 的边界情况
for wp in $(pgrep -f webshare.py 2>/dev/null); do
  [ "$wp" = "$$" ] && continue
  kill -9 "$wp" 2>/dev/null
done
sleep 1

cd "$APPDIR" || exit 1

PROOT_LOADER=$BIN/loader \
PROOT_TMP_DIR=$PTMP \
PROOT_NO_SECCOMP=1 \
nohup "$BIN/proot" -0 -r "$ROOTFS" \
  -b /dev -b /proc -b /sys \
  -b /storage/emulated/0:/sdcard \
  -b /storage/emulated/0 \
  -b "$PTMP" \
  -w /root \
  /usr/bin/python3 "$APPDIR/webshare.py" >> "$LOG" 2>&1 &

echo $! > "$APPDIR/webshare.pid"
exit 0