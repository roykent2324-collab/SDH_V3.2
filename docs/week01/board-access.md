# 第 1 周 · 板卡接入与只读体检

状态：**待上电**（2026-12-16）｜ 责任人：B ｜ 脚本：`bench/board_probe.sh`

## 1. 已知信息（2026-12-16 探测记录）

| 项 | 观测 |
|---|---|
| mDNS 名 | `lubancat.local`（解析到 IPv6 link-local） |
| 地址 | `fe80::af7c:bb17:e468:8127%14`（%14 = 笔记本物理以太网接口，Realtek GbE，1 Gbps Up） |
| MAC | `06-05-28-cd-79-69`（本地管理随机地址） |
| SSH | 22 端口开放，banner `SSH-2.0-OpenSSH_8.4p1 Debian-5+deb11u3` → **Debian 11** |
| 其他端口 | 80/443/8080/2222/1883 主动拒绝 |
| IPv4 | **无**：笔记本以太网为静态 IP（192.168.1.122 / 2.122 / 4.122）、该链路无 DHCP；ARP 表无动态邻居 |
| 异常 | 白天探测期间板子约 90 秒完全失联后自行恢复（PHY 始终保持 1 Gbps Up），疑似重启/首次初始化/供电或散热 |
| 型号 | hostname=lubancat 只能证明鲁班猫系列；**具体是否 LubanCat 5-BTB 待登录后用 `/proc/device-tree/model` 与底板丝印确认** |
| 19:18 复测 | IPv6 邻居状态“停滞”，TCP 22 超时 → **板子当前不在线**，需检查电源/网线 |

## 2. 接入方法（二选一）

**方案 A（不改配置，最快）**：板子接在笔记本同一以太网段（网线直连或同一交换机）；从 Windows 用主机名或 link-local 地址 SSH：

```powershell
# 用户名/密码按野火官方文档，密码由操作者本人输入，不要写进命令或仓库
ssh <用户名>@fe80::af7c:bb17:e468:8127%14
```

- Windows 上 `%14` 的接口索引可能变化，用 `netsh interface ipv6 show interfaces` 查看当前以太网索引；mDNS 名称偶发解析失败时直接用 link-local 地址。
- 若 IPv6 链路不稳定，优先方案 B。

**方案 B（推荐长期使用）**：接 HDMI + 键鼠或 USB-TTL 串口登录板子，给 eth0 配静态 IPv4（与笔记本同网段，例如 192.168.1.10/24）：

```bash
# 在板子上（示例；以实际网卡名为准，可能是 end0/eth0）
ip -br a
sudo ip addr add 192.168.1.10/24 dev <eth0>
# 或持久化到 NetworkManager / systemd-networkd
```

然后在 Windows 上 `ping 192.168.1.10` 并 `ssh <用户名>@192.168.1.10`。

> 不要把口令、私钥写进仓库或交付文档；板子的默认口令登录只用于本机直连调试，远程接入前改密或改用密钥。

## 3. 登录后要做的只读体检（M0-B）

在板子上运行并把输出存回 `evidence/v0.1-m0/board/boot-and-probe-<日期>.log`：

```bash
bash bench/board_probe.sh evidence/v0.1-m0/board
```

至少确认：

- [ ] `/proc/device-tree/model`、底板丝印 → 是否 LubanCat 5-BTB
- [ ] `/etc/os-release`、`uname -a`、内核版本
- [ ] `free -h`（4 GB 实际可用）、`df -h`（32 GB eMMC 根分区）、`lsblk`
- [ ] `lsusb -t`（USB 树：1×USB3.0 + 3×USB2.0/HUB 的实际拓扑）、`/dev/video*` 与 by-path
- [ ] 温度传感器、cpufreq governor、`dmesg` 启动日志（查重启/欠压记录）
- [ ] 检查 `ffmpeg -encoders | grep -i rkmpp`、NPU 设备（`/dev/rknpu*`、`/dev/dri`）、python3
- [ ] 查 90 秒失联：`journalctl -b --no-pager | tail -100`、`dmesg -T | grep -iE 'reset|panic|wdt|thermal|under'`
- [ ] TF 卡槽存在性与卷标（插测试卡后 `lsblk -o NAME,SIZE,TRAN,MODEL,LABEL,MOUNTPOINT`）

## 4. 失联原因排查记录表（M0 通过条件之一：“能解释失联记录”）

| 时间 | 现象 | 供电（V/A） | 温度 | 串口/内核线索 | 结论 |
|---|---|---|---|---|---|
| 2026-12-16（白天） | 约 90 秒无响应后恢复 | 待测 | 待测 | 待取 dmesg | 待查 |
| 2026-12-16 19:18 | 邻居“停滞”，SSH 超时 | 待测 | — | 待取 | 待查（是否断电/网线） |
