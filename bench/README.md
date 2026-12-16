# bench — M0 基准脚本

用途：M0（第 1–2 周）“板卡接入与基准”。**通过条件**：双摄写卡、4G 和传感器并发运行，能解释失联记录。
所有脚本在 **RK3588 板子（LubanCat 5）上** 运行；结果写到 `bench/results/…`（已被 `.gitignore` 忽略），需要留档的摘要复制到 `evidence/<版本>/…`（如 `evidence/v0.1-m0/board/`，目录规则见 `docs/engineering-rules.md` §7）。

## 脚本一览

| 脚本 | 作用 | 读/写 | 依赖 |
|---|---|---|---|
| `board_probe.sh [OUT_DIR]` | 只读体检：板型/系统/内存/存储/USB/视频/温度/频率/网络/NPU/媒体栈/dmesg | 只读，写日志到 OUT_DIR | bash、常用 coreutils；可选 v4l2-ctl、ffmpeg |
| `camera_probe.sh [--seconds N] [--fps F] [--size WxH] /dev/videoX …` | 列 UVC 格式、短测每路 MJPEG 采集帧数 | 只读设备，日志到 results | **ffmpeg**、可选 v4l-utils |
| `tfcard_bench.sh <挂载点> [SIZE_MB]` | 在**测试卡**上写/读文件测速；拒绝根文件系统和非 mmc 设备 | 写测试文件到指定挂载点后删除 | coreutils、util-linux（findmnt） |
| `network_probe.sh [--iface IFACE] [--host H] [--url U] [--seconds N]` | 查网卡/路由/4G、ping、可选 curl 下载测速 | 只读网络（少量流量） | ip、ping、curl |
| `m0_soak.sh --cam <前> --cam <后> --out <TF卡目录> [--seconds 7200] …` | **2 小时并发**：双摄分段录像写 TF + ping 循环 + 可选 ESP32 串口日志 + 每 5 s 系统统计 | 只写 `--out` 目录（放测试 TF 卡） | ffmpeg（编码器见下）、ping、可选 stty |

## 准备（板子上）

```bash
# 以系统自带包为例（Debian/Ubuntu）
sudo apt-get update
sudo apt-get install -y v4l-utils ffmpeg iputils-ping curl util-linux coreutils
# 确认 RKMPP 硬编码可用（不可用就用 --enc libx264 作 M0 基线）
ffmpeg -hide_banner -encoders | grep -i rkmpp
ffmpeg -hide_banner -encoders | grep -E 'libx264'
```

摄像头与卡建议：

- 前摄接 USB 3.0 口、后摄接独立 USB 2.0 口；用 `/dev/v4l/by-path/` 固定位置，避免 `/dev/videoX` 漂移。
- **只把 `--out` 指到测试 TF 卡挂载点**（如 `/mnt/tfcard`），不要写 eMMC/根分区。

## 一键顺序（M0 证据）

```bash
# 0) 只读体检 + 启动日志
mkdir -p evidence/v0.1-m0/board
bash bench/board_probe.sh evidence/v0.1-m0/board

# 1) 摄像头识别（先看 by-path 与格式）
bash bench/camera_probe.sh --seconds 10 --fps 5 --size 640x480 /dev/video0 /dev/video2
ls -l /dev/v4l/by-path/

# 2) TF 测试卡（示例挂载点 /mnt/tfcard）
bash bench/tfcard_bench.sh /mnt/tfcard 1024

# 3) 4G / 网络
bash bench/network_probe.sh --iface wwan0 --seconds 10 --url https://www.baidu.com

# 4) 2 小时并发（示例：前后摄 + TF + 4G + ESP32 串口日志 + 系统统计）
mkdir -p /mnt/tfcard/sdh_m0
bash bench/m0_soak.sh \
  --cam /dev/v4l/by-path/<前摄> --cam /dev/v4l/by-path/<后摄> \
  --out /mnt/tfcard/sdh_m0/soak-$(date +%H%M) \
  --seconds 7200 --fps 5 --size 640x480 --enc h264_rkmpp \
  --iface wwan0 --serial /dev/ttyACM0
```

## M0 通过条件（判读）

| 项 | 目标 / 证据 |
|---|---|
| 双摄写卡并发 | 2 路 640×480@5 fps 持续 ≥ 2 h；`soak.log` 无 ffmpeg 退出；每路 `seg_*.mp4` 可 `ffprobe` 解码；记录丢帧/温度/内存曲线 |
| 4G | ping 循环持续有回包（或如实记录断线时刻）；`net/ping.log` |
| 传感器 | ESP32 串口日志（`serial/serial.log`）或台架读数有记录；缺固件时标注“未就绪” |
| 失联解释 | 记录板子复位/断线时刻并与 `dmesg`/`journalctl`/温度/功耗对比，给出结论或“未复现，保留监控” |
| 资源余量 | 满载 2 h 的 `MemAvailable`、温度、降频：记录原始值，不做不实达标宣称 |

> 判读口径来自计划 §12：结论只用“未测 / 模拟通过 / 实机通过 / 真实联调通过 / 失败 / 受阻”；留档按 `evidence/v0.1-m0/<序号>/<轮次>/` 汇总（原始日志留 `bench/results/` 或 TF 卡）。
