#!/bin/bash
# v4: napcat 存活判定改为 进程+6099端口 双重验证(修 zygote 僵尸误判)
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export HOME=/root

LOG=/sdcard/Download/qqbot/start.log
mkdir -p /sdcard/Download/qqbot 2>/dev/null
echo "========== $(date '+%F %T') start_qqbot v4 ==========" >> "$LOG"

set_oom_guard() {
  pid=$1
  [ -n "$pid" ] && echo -1000 > "/proc/$pid/oom_score_adj" 2>/dev/null
}

protect_tree() {
  root=$1
  [ -z "$root" ] && return
  set_oom_guard "$root"
  for c in $(pgrep -P "$root" 2>/dev/null); do
    protect_tree "$c"
  done
}

# 真正的 napcat 存活判定: 进程存在 且 6099 端口在监听
# 修复: zygote 子进程 (:zygote) 会命中 pgrep, 导致误判"已在运行"
napcat_alive() {
  local ok=0
  for pid in $(pgrep -f 'opt/QQ/qq' 2>/dev/null); do
    # 2026-12-06 修复: 原用 tr 读 /proc/$pid/cmdline,
    # 若该 pid 恰好消失, tr 会卡死在永不返回的读上(与 webshare 同源 bug,
    # 实测空转占满一个 CPU 核)。改为先确认进程存在 + timeout 兜底。
    [ -d "/proc/$pid" ] || continue
    local cmd
    cmd=$(timeout 2 tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null)
    case "$cmd" in
      *--type=zygote*|*--type=renderer*|*--type=gpu-process*) continue ;;
      *opt/QQ/qq*) ok=1; break ;;
    esac
  done
  [ "$ok" -eq 1 ] || return 1
  # 端口必须真的在监听
  (echo > /dev/tcp/127.0.0.1/6099) 2>/dev/null || return 2
  return 0
}

cleanup_xvfb() {
  for pid in $(pgrep -f 'Xvfb' 2>/dev/null); do kill -9 "$pid" 2>/dev/null; done
  for pid in $(pgrep -f 'opt/QQ/qq' 2>/dev/null); do kill -9 "$pid" 2>/dev/null; done
  for pid in $(pgrep -x qq 2>/dev/null); do kill -9 "$pid" 2>/dev/null; done
  # 2026-12-06 修复: proot 的 link2symlink 会把 .X77-lock 变成
  # .X77-lock -> .l2s..tX77-lock0001 -> .l2s..tX77-lock0001.0001 的链式符号链接,
  # 只删 .X*-lock 会留下 .l2s..* 真实文件, 导致 Xvfb 报
  # "Can't read lock file /tmp/.X77-lock" 而无法启动.
  rm -f /tmp/.X*-lock 2>/dev/null
  rm -f /tmp/.l2s..tX*-lock* 2>/dev/null
  rm -f /tmp/.X11-unix/X* 2>/dev/null
  sleep 1
}

start_xvfb_try() {
  local disp=$1
  Xvfb ":$disp" -screen 0 1280x1024x24 -nolisten tcp >/dev/null 2>&1 &
  local xpid=$!
  local i=0
  while [ $i -lt 20 ]; do
    if ! kill -0 "$xpid" 2>/dev/null; then
      echo "  [xvfb] :$disp 进程已退出" >> "$LOG"
      return 1
    fi
    if DISPLAY=":$disp" xdpyinfo >/dev/null 2>&1; then
      echo "  [xvfb] :$disp 存活 pid=$xpid" >> "$LOG"
      echo "$disp"
      return 0
    fi
    sleep 0.5
    i=$((i+1))
  done
  echo "  [xvfb] :$disp 10秒内无响应" >> "$LOG"
  kill -9 "$xpid" 2>/dev/null
  return 1
}

start_napcat() {
  cleanup_xvfb
  cd /opt/napcat || return 1
  local disp=""
  for cand in 77 78 79 80 81; do
    if disp=$(start_xvfb_try "$cand"); then
      break
    fi
    disp=""
  done
  if [ -z "$disp" ]; then
    echo "  [xvfb] 所有候选显示号均失败" >> "$LOG"
    return 2
  fi
  NAPCAT_QUICK_PASSWORD="$(cat ${NAPCAT_PW_FILE:-/opt/napcat/.pw} 2>/dev/null)" \
    DISPLAY=":$disp" setsid nohup ./opt/QQ/qq --no-sandbox --disable-gpu \
      --disable-software-rasterizer --disable-dev-shm-usage -q 000000000 \
      > /sdcard/Download/qqbot/napcat.log 2>&1 &
  echo "  [napcat] 在 :$disp 上启动 QQ" >> "$LOG"
  return 0
}

napcat_alive
NAP_RC=$?
if [ "$NAP_RC" -eq 0 ]; then
  echo "[napcat] 已在运行(进程+6099均正常)" >> "$LOG"
else
  [ "$NAP_RC" -eq 1 ] && echo "[napcat] 进程缺失, 启动" >> "$LOG"
  [ "$NAP_RC" -eq 2 ] && echo "[napcat] 进程在但6099未监听(僵尸态), 清理重建" >> "$LOG"
  start_napcat
  sleep 20
fi

if pgrep -f 'main.py' >/dev/null 2>&1; then
  echo "[astrbot] 已在运行" >> "$LOG"
else
  cd /opt/astrbot || { echo "[astrbot] cd 失败" >> "$LOG"; exit 1; }
  setsid nohup .venv/bin/python main.py > /sdcard/Download/qqbot/astrbot.log 2>&1 &
  echo "[astrbot] 已启动 pid=$!" >> "$LOG"
fi

# --- Dashboard 反向代理(6186->6185)，抗事件循环卡死 ---
start_proxy() {
  setsid nohup python3 /opt/astrbot/dashboard_proxy.py >> /sdcard/Download/qqbot/proxy.log 2>&1 &
  echo "[proxy] 已启动 pid=$! $(date '+%F %T')" >> "$LOG"
}
if pgrep -f 'dashboard_proxy.py' >/dev/null 2>&1; then
  echo "[proxy] 已在运行" >> "$LOG"
else
  start_proxy
fi

sleep 3
for pat in 'opt/QQ' 'main.py'; do
  for pid in $(pgrep -f "$pat" 2>/dev/null); do protect_tree "$pid"; done
done
for pid in $(pgrep -x qq 2>/dev/null); do protect_tree "$pid"; done

for p in 6099 6185 6199; do
  if (echo > /dev/tcp/127.0.0.1/$p) 2>/dev/null; then
    echo "[port] $p OPEN" >> "$LOG"
  else
    echo "[port] $p closed" >> "$LOG"
  fi
done
echo "---------- $(date '+%F %T') done ----------" >> "$LOG"

NAP_FAIL=0
NAP_BACKOFF=30
NAP_BACKOFF_MAX=900
LAST_NAP_START=0

TICK=0
while true; do
  sleep 60
  TICK=$((TICK+1))
  if ! napcat_alive; then
    now=$(date +%s)
    if [ $((now - LAST_NAP_START)) -ge "$NAP_BACKOFF" ]; then
      echo "[watchdog] napcat 掉线(第${NAP_FAIL}次) 退避=${NAP_BACKOFF}s $(date '+%F %T')" >> "$LOG"
      LAST_NAP_START=$now
      start_napcat
      NAP_FAIL=$((NAP_FAIL+1))
      NAP_BACKOFF=$((NAP_BACKOFF*2))
      [ "$NAP_BACKOFF" -gt "$NAP_BACKOFF_MAX" ] && NAP_BACKOFF=$NAP_BACKOFF_MAX
    fi
  else
    NAP_FAIL=0
    NAP_BACKOFF=30
  fi

  if ! pgrep -f 'main.py' >/dev/null 2>&1; then
    echo "[watchdog] astrbot 掉线 $(date '+%F %T')" >> "$LOG"
    ( cd /opt/astrbot && setsid nohup .venv/bin/python main.py >> /sdcard/Download/qqbot/astrbot.log 2>&1 & )
    sleep 30
  fi

  if ! pgrep -f 'dashboard_proxy.py' >/dev/null 2>&1; then
    echo "[watchdog] proxy 掉线，重启 $(date '+%F %T')" >> "$LOG"
    start_proxy
  fi

  # 2026-12-06: oom_score_adj 设置一次即保持, 改为每 6 轮(约3分钟)一次
  if [ $((TICK % 10)) -eq 0 ]; then
    for pat in 'opt/QQ' 'main.py'; do
      for pid in $(pgrep -f "$pat" 2>/dev/null); do protect_tree "$pid"; done
    done
    for pid in $(pgrep -x qq 2>/dev/null); do protect_tree "$pid"; done
  fi
done
