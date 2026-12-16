#!/system/bin/sh
# ============================================================
#  充电提速：开机自启 + 按钮响应 守护进程
#  文件名：charge_boost_daemon.sh
# ------------------------------------------------------------
#  这一个脚本干两件事：
#    1. 开机后自动开启充电提速（等价于手动跑 charge_boost_on.sh）
#    2. 常驻监听 App 下发的命令，实现应用里的「开启/关闭提速」按钮
#
#  为什么需要常驻：
#    App 是普通用户权限，无权写 /sys/module/qpnp_smb2/parameters/，
#    也不能在 App 里调 su（Magisk 的 su 在非交互场景会挂起）。
#    所以由这个 root 守护进程代为执行：App 只写一个普通文件，
#    守护进程每秒检查一次，看到命令就去改内核参数。
#
#  文件约定（都在 App 私有目录，daemon 负责改属主）：
#    boost_cmd    App 写：on / off   → 请求切换
#    boost_state  daemon 写：on|off + 时间戳 → App 读来显示
#
#  日志：
#    /data/local/tmp/charge_boost_daemon.log
#
#  手动执行（排障用）：
#    su -c "sh /data/adb/service.d/charge_boost_daemon.sh"
# ============================================================

LOG=/data/local/tmp/charge_boost_daemon.log
PARAM=/sys/module/qpnp_smb2/parameters/weak_chg_icl_ua
RERUN=/sys/class/power_supply/battery/rerun_aicl
APP_DATA=/data/data/com.batfloat
DIR=$APP_DATA/files
CMD=$DIR/boost_cmd
STATE=$DIR/boost_state

log() { echo "$(date '+%m-%d %H:%M:%S') $*" >> "$LOG"; }

log "===== 守护进程启动 ====="

# ---- 1. 等系统启动完成（最多 180 秒）----
n=0
while [ "$(getprop sys.boot_completed)" != "1" ]; do
  sleep 3
  n=$((n + 3))
  [ $n -ge 180 ] && { log "[WARN] 等 boot_completed 超时 ${n}s，继续"; break; }
done

# ---- 2. 等充电驱动节点就绪（最多 60 秒）----
n=0
while [ ! -f "$PARAM" ]; do
  sleep 2
  n=$((n + 2))
  [ $n -ge 60 ] && { log "[FAIL] $PARAM 不存在，退出"; exit 1; }
done
sleep 4   # 给驱动 probe 留余量

# ---- 3. 确保 App 私有目录存在且属主正确 ----
mkdir -p "$DIR" 2>/dev/null
APP_UID=$(stat -c %u "$APP_DATA" 2>/dev/null)
if [ -n "$APP_UID" ]; then
  chown -R "$APP_UID:$APP_UID" "$DIR" 2>/dev/null
fi
chmod 755 "$DIR" 2>/dev/null

# ---- 4. 工具函数 ----

# 把真实参数值回写给 App
sync_state() {
  CUR=$(cat "$PARAM" 2>/dev/null)
  if [ "$CUR" = "0" ]; then W=on; else W=off; fi
  printf '%s\n%s\n' "$W" "$(date +%s)" > "$STATE" 2>/dev/null
  [ -n "$APP_UID" ] && chown "$APP_UID:$APP_UID" "$STATE" 2>/dev/null
  chmod 644 "$STATE" 2>/dev/null
  echo "$W"
}

# 应用目标值（0=提速 / 500000=默认），失败重试 3 次
apply_val() {
  TARGET=$1
  i=1
  while [ $i -le 3 ]; do
    echo "$TARGET" > "$PARAM" 2>/dev/null
    if [ "$(cat "$PARAM" 2>/dev/null)" = "$TARGET" ]; then
      # 触发 AICL 重测，否则限流不会立刻跟上
      for k in 1 2 3; do
        echo 1 > "$RERUN" 2>/dev/null
        sleep 2
      done
      return 0
    fi
    sleep 2
    i=$((i + 1))
  done
  return 1
}

# ---- 5. 开机即开启提速 ----
if apply_val 0; then
  sync_state > /dev/null
  log "[BOOT] 已自动开启提速 weak_chg_icl_ua=0"
else
  log "[BOOT] 自动开启提速失败"
fi

# ---- 6. 常驻监听 App 命令 ----
LAST=""
while true; do
  sleep 1

  # 优先处理 App 下发的命令（命令文件可能是 App 重写的，先读再清）
  C=$(cat "$CMD" 2>/dev/null | tr -d ' \r\n')
  if [ "$C" = "on" ] || [ "$C" = "off" ]; then
    if [ "$C" = "on" ]; then
      apply_val 0     && log "[CMD] on  → weak=0"     || log "[CMD] on  → 失败"
    else
      apply_val 500000 && log "[CMD] off → weak=500000" || log "[CMD] off → 失败"
    fi
    # 清空命令，避免重复执行
    : > "$CMD" 2>/dev/null
    [ -n "$APP_UID" ] && chown "$APP_UID:$APP_UID" "$CMD" 2>/dev/null
    sync_state > /dev/null
    LAST=""
    continue
  fi

  # 没有命令时，只在真实值变化时才回写状态（比如手动改了参数）
  CUR=$(cat "$PARAM" 2>/dev/null)
  if [ "$CUR" != "$LAST" ]; then
    sync_state > /dev/null
    LAST="$CUR"
  fi
done