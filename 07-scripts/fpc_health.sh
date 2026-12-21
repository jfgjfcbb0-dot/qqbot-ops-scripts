#!/system/bin/sh
# FPC1020 开机自检快照（纯只读，不改变任何硬件状态）
# 判定依据只用 uinput-fpc 设备是否存在（实测有效，不受日志污染影响）
LOG=/data/local/tmp/fpc_health.log

snap() {
  TAG="$1"
  {
    echo "========== $TAG =========="
    echo "时间: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "uptime: $(cut -d' ' -f1 /proc/uptime) 秒"

    echo "--- GPIO ---"
    for n in 98 92; do
      G=/sys/class/gpio/gpio$n
      if [ -d "$G" ]; then
        echo "gpio$n dir=$(cat $G/direction 2>/dev/null) val=$(cat $G/value 2>/dev/null)"
      else
        echo "gpio$n 未导出"
      fi
    done

    echo "--- HAL 进程 ---"
    P=$(pgrep -f 'android.hardware.biometrics.fingerprint@2.1-service' 2>/dev/null | head -1)
    echo "pid=$P"

    if [ -n "$P" ]; then
      echo "线程数=$(ls /proc/$P/task/ 2>/dev/null | wc -l)"
      echo "--- 关键 fd(属于本进程) ---"
      for k in qseecom uinput ion; do
        R=$(ls -l /proc/$P/fd/ 2>/dev/null | grep -c "$k")
        echo "  $k: $R"
      done
      echo "  fpc1020: $(ls -l /proc/$P/fd/ 2>/dev/null | grep -c 'fpc1020')"
    fi

    echo "--- uinput-fpc 设备 ---"
    F=$(grep -l 'uinput-fpc' /sys/class/input/*/name 2>/dev/null | head -1)
    if [ -n "$F" ]; then echo "存在: $F"; else echo "**不存在（故障标志）**"; fi

    echo "--- 驱动关键行 ---"
    dmesg 2>/dev/null | grep -iE 'IRQ after reset|fpctzapp|uinput-fpc' | tail -4

    echo "--- 指纹服务 ---"
    dumpsys fingerprint 2>&1 | grep -oE '"count":[0-9]+|HAL deaths since last reboot: [0-9]+' | head -3

    echo "--- 判定 ---"
    if [ -n "$F" ]; then echo "结果: 正常"; else echo "结果: **故障**"; fi
    echo ""
  } >> "$LOG" 2>&1
}

sleep 30
snap "开机 30s"
sleep 60
snap "开机 90s"
