# QQ 机器人运维脚本集

在 Root / Termux(proot) 环境下守护一个 AstrBot + NapCat QQ 机器人的一组 shell/Python 脚本：
存活判定、内存/电量/网络守卫、开机自启、面板反向代理等。

## 目录

- `01-launcher/` 启动与守卫脚本（NapCat 存活探测、内存/电量/网络守卫、开机视图）
- `07-scripts/` 设备侧自启与守护脚本（机器人开机钩子、webshare 自启等）
- `08-agent-config/` Agent 运行环境配置（proot 根文件系统路径、自启）
- `requirements.txt` / `pyproject.toml` Python 依赖（如存在）

## 注意

- 脚本里的主机路径（如 `/opt/astrbot`、`/sdcard/Download/panel`）、宿主包名均为占位示例，按实际环境改。
- 凭证（API Key、OneBot token、WebUI 密码、JWT 密钥、QQ 号）一律从环境变量或本机私有配置读取，**不入库**。
- 本集为运维参考模板；直接照搬前请先按自己的设备和协议端核对。
