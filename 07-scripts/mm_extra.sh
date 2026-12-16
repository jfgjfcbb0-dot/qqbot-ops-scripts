#!/system/bin/sh
# mm_extra.sh - 内存治理补充 (2026-10-18 修复版)
# 修复说明: 原版会 pm suspend + force-stop 手机QQ(NapCat 实际用 proot 内 Linux QQ, 不依赖它),
#           但挂起/强停是无效动作且可能侧影响其他依赖手机QQ 的组件, 已改为确保其可用。
#           现已移除对手机QQ的挂起/强停, 仅保留 Edge 后台限制。
LOG=/sdcard/Download/qqbot/mem_guard.log
log() { echo "[$(date '+%F %T')] $*" >> "$LOG"; }
for i in $(seq 1 60); do
  [ "$(getprop sys.boot_completed)" = "1" ] && break
  sleep 2
done
sleep 30

# [已移除] pm suspend com.tencent.mobileqq  -> 会砍断 NapCat 登录
# [已移除] am force-stop com.tencent.mobileqq -> 同上
# 确保手机QQ 处于可用状态
pm unsuspend com.tencent.mobileqq 2>/dev/null
pm enable com.tencent.mobileqq 2>/dev/null

# 限制 Edge 后台（无害，保留）
cmd appops set com.microsoft.emmx RUN_IN_BACKGROUND deny 2>/dev/null
cmd appops set com.microsoft.emmx RUN_ANY_IN_BACKGROUND deny 2>/dev/null
log "mm_extra(修复版): 手机QQ已放行(NapCat依赖), Edge后台已限制"
