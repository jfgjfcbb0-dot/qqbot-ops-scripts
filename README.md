# QQ 机器人运维脚本集

## 这是什么

在 **Android 手机 + Root / Termux(proot)** 上守护 AstrBot + NapCat 的一组运维脚本，覆盖开机启动、进程存活、电量保护、内存清理、WiFi 保活和 AstrBot 面板代理。

这里的「协议端」指 NapCat（负责登录 QQ、把 QQ 消息转给 AstrBot）；「AstrBot」是机器人主程序。脚本不做模型配置，**OpenAI 兼容 API 的 Base URL / Key / 模型名在 AstrBot WebUI 里设置**。

## 文件和分组

### `01-launcher/`：机器人启动与守护

| 文件 | 作用 |
|---|---|
| `start_qqbot.sh` / `start_qqbot_v3.sh` | 拉起 NapCat 与 AstrBot；检测 Xvfb、崩溃重试、判断 6099 端口是否监听 |
| `batt_guard.sh` / `batt_guard_v2.sh` | 电池温度和充放电保护（V2 针对电量计失准电池，去掉按百分比断电） |
| `mem_guard.sh` / `mem_guard_v2.sh` | 给机器人进程设置 OOM 保护，内存紧张时清理闲置后台应用 |
| `wifi_nops.sh` / `wifi_nops_v2.sh` | 关闭 WiFi 省电模式，减少断网 |
| `qqbot_power.sh` | 一键启停或查询机器人相关进程 |
| `lock_probe.sh` | 检查 X11/Xvfb 锁和残留进程 |
| `dashboard_proxy.py` | 在 6186 端口反向代理 AstrBot 面板 6185，避免面板卡死时连接中断 |
| `deploy_batt_guard_v2.sh` / `enable_ref_image.py` | 部署电池守护/参考图的辅助脚本 |

### `07-scripts/`：Magisk `service.d` 开机脚本

这些脚本面向 `/data/adb/service.d/` 开机执行，包含 `qqbot_boot.sh`、`qqbot_power.sh`、`mem_guard.sh`、`hb_guard.sh`、`webshare_boot.sh` 等；具体作用看各文件前几行注释。

### `08-agent-config/`：proot 环境运行配置

- `run_android.sh`：在不打开终端 App 的情况下，用 proot 直接启动 WebShare
- `watchdog.sh`：进程看门狗
- `webshare.sh`：WebShare 的 start/stop/restart/status 控制脚本

## 使用前要改什么

这是**设备特定的参考模板**，不能原样照搬到任意手机：

| 占位 / 假设 | 说明 |
|---|---|
| `/data/data/com.example.agenthost/files/...` | Termux/Operit 等终端环境的私有目录，换成你的实际路径 |
| `ROOTFS=.../installed-rootfs/ubuntu` | proot 根文件系统路径，按实际安装位置修改 |
| `/sdcard/Download/qqbot/` | 日志文件目录；脚本会 `mkdir -p`，也可改成自己的路径 |
| `/sdcard/Download/panel` | 省电面板脚本目录（仅部分脚本用到） |
| `com.tencent.mobileqq`、`com.microsoft.emmx` | 内存保护脚本里清理/限制的包名，按需改 |
| `6099` / `6185` / `6186` | NapCat WebUI、AstrBot WebUI、面板代理端口 |
| `WEBUI_TOKEN`、OneBot Token、API Key、QQ 号 | 不在本仓库里；通过环境变量、AstrBot WebUI 或本机私有配置设置 |

## 部署建议

1. 先看对应脚本开头的注释和配置变量，确认路径、包名、端口与实际设备一致。
2. 需要开机启动的脚本复制到 Magisk/KernelSU 的 `/data/adb/service.d/`，赋 `0755`；不确定先手动运行查看日志 `/sdcard/Download/qqbot/*.log`。
3. 同一功能的多个版本（如 `v1`/`v2`、`v3`）是迭代记录，先选与你的 ROM/电池状态匹配的一版，不要全部同时装。
4. 电池保护脚本涉及充电行为，按自己的电池状态和温度阈值修改，别把坏电池的百分比保护直接套用到其他设备。

## 注意

- 凭证（API Key、OneBot token、WebUI 密码、JWT 密钥、QQ 号）一律从环境变量或本机私有配置读取，不入库。
- 这些是运维参考脚本，不是通用安装包；不同 Android 版本、ROM 和 proot 环境差异较大。
