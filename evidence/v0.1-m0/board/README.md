# M0-B 板卡接入与只读体检 — 证据记录

| 项 | 内容 |
|---|---|
| 需求 / 测试 | M0 通过条件之“解释失联记录”；板卡接入与只读体检 |
| 结论 | **实机通过**（仅限板卡接入与失联根因定位；W2 双摄 / TF / 4G / 传感器并发基准尚未开始） |
| 版本 | 分支 `m0/week1-foundation`（v0.1-m0） |
| 硬件 | 野火 LubanCat-5IO（device-tree `Embedfire LubanCat-5IO`，compatible `rockchip,rk3588-lubancat-5io`），主机名 `lubancat` |
| 环境 | 笔记本 Windows 以太网 `192.168.1.122/24` 直连；板子 Debian 11、内核 5.10.160、4 GB RAM、eMMC 29.3 GB |
| 日期 / 执行 | 2026-12-16 19:35–20:05 CST，B（Claude 协助） |
| 登录方式 | 口令由操作者口头提供，未写入仓库或本目录；`cat` 用户登录后以 `sudo` 做配置变更 |

## 操作与结果

1. **连通性监控（修复前）**：PC 侧每秒 ping + TCP 22 采样，观测到“上线约 42 秒 → 失联 3 秒到 5 分钟”的循环（`pc_outage_timeline.log`、`pc_watch_events.log`）；PC 网口始终 1 Gbps Link Up；板子 uptime 连续增长（无重启）。
2. **登录与只读体检**：经 SSH stdin 运行 `bench/board_probe.sh`（`board_probe_20261216T195557.log`），并补充读取工具链、音频、tty / gpio、附件状态（`board_env_extra_20261216T200116.log`）。
   - 确认：LubanCat-5IO / RK3588 8 核 / 3.8 GiB / eMMC 29.3 GB / Debian 11 / 5.10.160；**无 TF 卡**（无 mmcblk1）、`lsusb` 仅 Terminus HUB + Realtek BT、**无 UVC 摄像头 / 4G / ESP32**；`/dev/video0..19` 仅 rkcif/rkisp 平台节点；ES8388（card 3）播放+采集；RKNPU 驱动 v0.9.8、librknnrt 存在；ffmpeg 4.3.8 **无 h264_rkmpp**；时钟原为 2024-08-26。
3. **失联根因**（`nm_dhcp_loop_evidence.log`）：NetworkManager `有线连接 1`（`ipv4.method=auto`）DHCP 45 秒超时 → `Activation: failed` → eth0 `disconnected`（IPv6 link-local 撤销）→ 立即重试或 5 分钟退避；即 eth0 被 NM 周期断开，并非重启或掉电。
4. **修复与验证**：改为静态 IPv4 `192.168.1.10/24`（gateway / dns 空，`ipv6.method=auto` 保持）；`postfix_state_20261216.log` 显示 eth0 connected、IPv4 + IPv6 在线；修复后 19:59:23 至 20:04:38 无掉线（≥ 5 分钟，对比修复前每 ~45 秒一次）；IPv4 TCP 22 连续 50 秒 0 失败。19:58:23 的 3 秒掉线为 `nmcli connection up` 重建连接所致（预期内）。
5. **校时**：`date -s` 设为 2026-12-16 19:59 CST，`hwclock -w` 写入 RTC；原 NM 配置备份在板子 `/home/cat/nm_backup_20261216`。

## 证据文件（SHA-256）

| 文件 | 说明 | SHA-256 |
|---|---|---|
| `board_probe_20261216T195557.log` | `bench/board_probe.sh` 只读体检输出（经 SSH 在板子上运行） | `c290501ab7c1886675a821275aa955b39b6f5e3cbb85a8a0ed3bd2c40255d563` |
| `board_env_extra_20261216T200116.log` | 补充环境：compatible、RKNN/MPP 库、工具链、音频、tty/gpio、wlan、时间、附件检查 | `d56b73b4afa0050f200b503c983717c924133738e7d5fe5026db44f77899a542` |
| `nm_dhcp_loop_evidence.log` | journal 中 NetworkManager dhcp4 超时 → failed → disconnected → 重试的证据摘录（板子当时时钟为 2024-08-26 03:23–03:33 CST） | `c672d329a0dd77ee85d3aaee39005997a7a6e76ab14101c53a257bced28cc7e6` |
| `postfix_state_20261216.log` | 修复后状态：时间、uptime、`ip -br a`、nmcli 连接状态、连接配置、journal 摘录 | `1ed4b6fec2b8f3a62a6ac2c919d9f0079f466e155ce9812868cf3247e4a2bb86` |
| `pc_outage_timeline.log` | PC 侧手工观测记录（19:35–19:42 的时间线与小时段说明） | `630d4a4a63159e000675c933993ff381e3d5ca7cd568ef79dd0215259e661fc4` |
| `pc_watch_events.log` | PC 侧自动监控（19:49:46 起，带掉线诊断；快照截至 20:04） | `e849a4a27476d13271a1843a74db1c66d7686c321aa6ad17c72279bbca15aa1d` |

## 未覆盖 / 待补

- 双摄写卡、TF 卡测速、4G、ESP32、传感器并发（W2 `bench/m0_soak.sh`）：**未测**（硬件未接入）。
- 功耗 / 温升 / IMU 型号 / 按键 GPIO / 电池：需现场核对与测量。
- 19:59:19 的一次 3.4 秒抖动（紧随 `date -s` 校时之后，journal 无 eth0 事件）未再复现，原因未定。
- 板载时钟原为 2024-08-26 导致 19:55–19:59 前的板子日志时间跳变，摘录时已注明。
