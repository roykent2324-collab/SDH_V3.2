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
4. **修复与验证**：改为静态 IPv4 `192.168.1.10/24`（gateway / dns 空，`ipv6.method=auto` 保持）；`postfix_state_20261216.log` 显示 eth0 connected、IPv4 + IPv6 在线。
   - 修复后 19:59:23 至 20:04:38 无掉线（≥ 5 分钟，对比修复前每 ~45 秒一次）；IPv4 TCP 22 连续 50 秒 0 失败。
   - 单进程 ping 测试：20:11:17–20:12:16 连续 IPv4 30 次 + IPv6 30 次，**0% 丢失**；20:12:39 复测各 10 次仍 0% 丢失（`postfix_ping_20261216.log`）。
   - 19:58:23 的 3 秒掉线为 `nmcli connection up` 重建连接所致（预期内）。
   - 注意：PC 侧 Python 监控（每秒 spawn 一次 `ping.exe`）偶发记录到 3–7 秒“掉线”，但同期 `tcp22` 仍为 UP、板子 journal 无任何 eth0 / NetworkManager 事件；在并发 ping 采样时 Windows 侧重现大量 ping 超时而 TCP 始终可达。以单进程连续 ping 与 TCP 为准，判定链路稳定，这类记录按测量侧伪影处理（原始记录保留在 `pc_watch_events.log` 供参考）。
5. **校时**：`date -s` 设为 2026-12-16 19:59 CST，`hwclock -w` 写入 RTC；原 NM 配置备份在板子 `/home/cat/nm_backup_20261216`。

## 证据文件（SHA-256）

| 文件 | 说明 | SHA-256 |
|---|---|---|
| `board_probe_20261216T195557.log` | `bench/board_probe.sh` 只读体检输出（经 SSH 在板子上运行） | `c290501ab7c1886675a821275aa955b39b6f5e3cbb85a8a0ed3bd2c40255d563` |
| `board_env_extra_20261216T200116.log` | 补充环境：compatible、RKNN/MPP 库、工具链、音频、tty/gpio、wlan、时间、附件检查 | `d56b73b4afa0050f200b503c983717c924133738e7d5fe5026db44f77899a542` |
| `nm_dhcp_loop_evidence.log` | journal 中 NetworkManager dhcp4 超时 → failed → disconnected → 重试的证据摘录（板子当时时钟为 2024-08-26 03:23–03:33 CST） | `c672d329a0dd77ee85d3aaee39005997a7a6e76ab14101c53a257bced28cc7e6` |
| `postfix_state_20261216.log` | 修复后状态：时间、uptime、`ip -br a`、nmcli 连接状态、连接配置、journal 摘录 | `1ed4b6fec2b8f3a62a6ac2c919d9f0079f466e155ce9812868cf3247e4a2bb86` |
| `pc_outage_timeline.log` | PC 侧手工观测记录（19:35–19:42 的时间线与小时段说明） | `630d4a4a63159e000675c933993ff381e3d5ca7cd568ef79dd0215259e661fc4` |
| `pc_watch_events.log` | PC 侧自动监控记录（19:49:46–20:10:36，带掉线诊断；快照含修复后偶发 ping 伪影记录） | `21f20b7dc265bf81de172fd529858d84880daf324a0edc12a0ce35d7b19a863e` |
| `postfix_ping_20261216.log` | 修复后单进程 ping 对照：IPv4 / IPv6 各 10 次 0% 丢失（并注明 30+30 次结果） | `7aabb90e9bb4c5d41d18748889f25e58004a90809d937929e806a80e4421c736` |

## 未覆盖 / 待补

- 双摄写卡、TF 卡测速、4G、ESP32、传感器并发（W2 `bench/m0_soak.sh`）：**未测**（硬件未接入）。
- 功耗 / 温升 / IMU 型号 / 按键 GPIO / 电池：需现场核对与测量。
- 修复后 Python 监控（每秒 spawn `ping.exe`）偶发“掉线 3–7 秒”记录（19:59:19、20:05:49、20:06:27 等，同期 `tcp22` UP、journal 无 eth0/NM 事件）；单进程连续 ping 30+30 次 0% 丢失，判断为 PC 侧高频 ICMP 采样的测量伪影，未再深究。后续建议用单进程 ping 或 TCP 探针做稳定性判断。
- 板载时钟原为 2024-08-26 导致 19:55–19:59 前的板子日志时间跳变，摘录时已注明。
