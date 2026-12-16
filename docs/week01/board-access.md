# 第 1 周 · 板卡接入与只读体检

状态：**已接入；失联根因已定位并修复**（2026-12-16 20:03 CST）｜ 责任人：B ｜ 脚本：`bench/board_probe.sh`
证据目录：`evidence/v0.1-m0/board/`

## 1. 实机确认（2026-12-16 登录后读取）

| 项 | 实测 |
|---|---|
| 型号 | device-tree model `Embedfire LubanCat-5IO`；compatible `rockchip,rk3588-lubancat-5io`（RK3588）。与文档中的“5-BTB 底板”命名对应关系待对照底板丝印 |
| 主机名 | `lubancat` |
| 系统 / 内核 | Debian GNU/Linux 11 (bullseye)；`Linux 5.10.160 #10 SMP ... aarch64`（野火构建 2024-12-10） |
| CPU | 8 核在线；cpufreq 3 个 policy：policy0 最高 1.8 GHz、policy4 最高 2.304 GHz、policy6 最高 2.352 GHz（对应 RK3588 4×A55 + 4×A76）；governor=ondemand |
| 内存 | 3.8 GiB 总量（3995736 kB），空闲约 3.3 GiB，Swap 0 |
| 存储 | eMMC 29.3 GB（mmcblk0；p3 根分区 ext4 已用 4.0 GB，p2 `/boot` 128 MB 已用 60%）；**当前未插 TF 卡**（无 mmcblk1） |
| 网络 | `eth0` 静态 `192.168.1.10/24` + `fe80::af7c:bb17:e468:8127/64`；`wlan0`（RTL8822CE Wi-Fi+BT 组合模块）DOWN；`eth1`/`usb0` DOWN；无默认网关/DNS（与笔记本直连隔离） |
| USB 树 | 只有 1 个 Terminus 4 口 HUB + Realtek Bluetooth Radio（0bda:c822）；**未接 UVC 摄像头、4G 模块、ESP32** |
| 视频节点 | `/dev/video0..19` 均为 rkcif/rkisp 平台节点（MIPI CSI）；无 UVC 设备 |
| 音频 | ES8388（card 3，播放 + 采集）；另有 DP/HDMI 音频卡（card 0–1）；LED：`sys_led` |
| NPU / 媒体栈 | RKNPU 驱动 v0.9.8（debugfs 可读）；`/usr/lib/aarch64-linux-gnu/{librknnrt.so,librknn_api.so}` 已存在；无 rkllm 库。ffmpeg 4.3.8（有 libx264、h264_v4l2m2m、h264_omx，**无 h264_rkmpp**）；GStreamer rockchip1 + librockchip_mpp 1.5.0 已装；`v4l2-ctl`、`gst-launch-1.0` 可用 |
| 工具链 | python3 3.9.2、pip3、git、cmake、gcc、g++、make 均可用 |
| 时钟 | 开机时为 2024-08-26 03:05 CST（无 NTP，慢约 1 年 4 个月）→ 已用 `date -s` 校正为 2026-12-16 19:59 CST 并 `hwclock -w` 写入 RTC；时区 Asia/Shanghai |
| 登录 | 普通用户 `cat`（sudo 组）可本地密码登录；`root` 的 SSH 密码登录被拒。口令由操作者掌握，不写入仓库 |

## 2. 失联根因与修复（M0 通过条件：“能解释失联记录”）

**现象**（PC 侧每秒 ping + TCP 22 采样，见 `evidence/v0.1-m0/board/pc_outage_timeline.log`、`pc_watch_events.log`）：板子每次上线约 41–43 秒后失联，掉线时长 3 秒到 5 分钟不等；PC 网口始终 1 Gbps Link Up / Connected；板子 `uptime` 连续增长（**没有重启**），dmesg/journal 无 panic / watchdog / 过热记录。

**根因**（journal 摘录见 `evidence/v0.1-m0/board/nm_dhcp_loop_evidence.log`）：NetworkManager 的有线连接 `有线连接 1`（UUID `0d88b533-ba65-385f-a0ad-09f39964b609`）为 `ipv4.method=auto`，而链路对端（笔记本）是静态 IP、无 DHCP 服务器：

1. NM 启动 dhcp4 事务，45 秒后 `dhcp4 (eth0): request timed out`；
2. `Activation: failed` → eth0 进入 `disconnected`（网卡被拉低），IPv6 link-local 地址随之消失（avahi / charon / ntpd 同步撤销地址）→ ping / SSH 失联；
3. NM 立即重试，约 3 秒后重新激活上线；连续失败几次后退避 5 分钟（日志：03:25:18 failed → 03:30:18 才重新激活），对应观测到的“5 分钟长失联”。

**修复**（2026-12-16 19:58，经 SSH 执行；原配置备份在板子 `/home/cat/nm_backup_20261216`）：

```bash
sudo nmcli connection modify 0d88b533-ba65-385f-a0ad-09f39964b609 \
  ipv4.method manual ipv4.addresses 192.168.1.10/24 ipv4.gateway "" ipv4.dns ""
sudo nmcli connection up 0d88b533-ba65-385f-a0ad-09f39964b609
```

结果：eth0 `connected`（`有线连接 1`），IPv4 `192.168.1.10/24` 与 IPv6 link-local 同时在线；19:59:23 之后 3 分钟以上无掉线，IPv4 TCP 22 连续 50 秒 0 失败；20:11–20:12 单进程 ping IPv4 30 次 + IPv6 30 次均 0% 丢失（20:12 复测各 10 次仍 0%）。19:58:23 的短暂掉线是 `nmcli connection up` 重建连接本身造成的（预期内）。

> 说明：PC 侧 Python 监控每秒 spawn 一次 `ping.exe` 时，19:59:19 / 20:05:49 / 20:06:27 等时刻偶发 3–7 秒“ping 超时”，但同期 TCP 22 可达、板子 journal 无 eth0 / NetworkManager 事件；并发 ping 采样时 Windows 侧大量超时而 TCP 始终正常。按 PC 侧高频 ICMP 测量伪影处理（记录保留在 `evidence/v0.1-m0/board/pc_watch_events.log`），链路稳定性以单进程连续 ping 与 TCP 为准。

**恢复原状（接回有 DHCP 的网络时）**：`sudo nmcli connection modify 0d88b533-ba65-385f-a0ad-09f39964b609 ipv4.method auto ipv4.addresses ""` 后 `sudo nmcli connection up 0d88b533-...`；或从 `/home/cat/nm_backup_20261216/` 拷回。

## 3. 接入方法

- 现在：`ssh cat@192.168.1.10`（IPv4 直连，推荐）；或 `ssh cat@fe80::af7c:bb17:e468:8127%14`（Windows OpenSSH 对 `%14` 作用域支持不稳定，不行就用 IPv4）。
- 笔记本以太网需保留静态 IP 192.168.1.122/24（当前已配置）；换网络需重新配置。
- 不要把口令、私钥写进仓库或交付文档（口令只由操作者输入）。

## 4. 登录后只读体检清单（2026-12-16 已执行）

`bench/board_probe.sh` 经 SSH stdin 在板子上运行，输出见 `evidence/v0.1-m0/board/board_probe_*.log`；补充环境信息见 `board_env_extra_*.log`。

- [x] 型号：`Embedfire LubanCat-5IO`（compatible `rockchip,rk3588-lubancat-5io`）
- [x] `/etc/os-release`、`uname -a`：Debian 11，内核 5.10.160
- [x] `free -h`、`df -h`、`lsblk`：3.8 GiB 内存；eMMC 29.3 GB；无 TF 卡
- [x] `lsusb -t`、`/dev/video*`：仅 HUB + BT；MIPI 节点无传感器接入
- [x] 温度（25 °C 左右）、governor、dmesg 启动日志（无 panic / 欠压 / 过热）
- [x] ffmpeg encoders（无 h264_rkmpp）、NPU 驱动 v0.9.8、librknnrt 存在、python3
- [x] 失联根因：NetworkManager DHCP 超时循环（见 §2）
- [ ] TF 卡槽容量 / 写速（插测试卡后：`lsblk`、`bench/tfcard_bench.sh`）
- [ ] 外设接入确认（双 UVC 摄像头、4G、ESP32）—— 当前均未接入

## 5. 失联原因排查记录表

| 时间 | 现象 | 供电 | 温度 | 线索 | 结论 |
|---|---|---|---|---|---|
| 2026-12-16 白天 | 约 90 秒无响应后自行恢复 | 待测 | 待测 | 当时未登录 | 未复现；疑似同类问题（NM DHCP 循环），未直接证实 |
| 2026-12-16 19:18 | 邻居“停滞”，SSH 超时 | — | — | 未登录 | 板子未启动或 eth0 被 NM 断开（未证实） |
| 2026-12-16 19:35–19:59 | 上线 ~42 s / 失联 3 s–5 min 循环；uptime 连续（无重启） | — | thermal ~25 °C 稳定 | journal：`dhcp4 (eth0): request timed out` → `Activation: failed` → disconnected → 重试 / 5 分钟退避 | **已确认：NetworkManager 等 DHCP 超时后断开 eth0**；19:58 改静态 IPv4 后稳定 |
| 2026-12-16 19:59–20:12 | 修复后监控偶发 3–7 s ping 超时记录 | — | — | 同期 TCP 22 可达、journal 无 eth0/NM 事件；单进程 ping 30+30 次 0% 丢失，并发 ping 时 Windows 侧大量超时 | 判为 PC 侧高频 ICMP 采样伪影；链路正常（静态 IPv4 生效） |

## 6. 下一步（待硬件）

- 接 2 个 UVC 摄像头（前摄接 USB3.0 口）、TF 测试卡、4G 模块、ESP32 后运行 `bench/camera_probe.sh`、`bench/tfcard_bench.sh`、`bench/m0_soak.sh`。
- 当前状态：TF 卡槽为空；`lsusb` 无摄像头 / 4G / ESP32。
