# M0-C 外设接入核对与单项基准（单摄 / TF 卡 / 4G / ESP32）

| 项 | 内容 |
|---|---|
| 结论 | **实机通过（单项）**；M0 完整通过条件（双摄写卡 + 4G + 传感器并发 2 小时）**未完成**：当前只接 1 个摄像头；2 小时并发用户暂缓、功耗温升不测；ESP32 测试固件 v0.1 已烧录运行但 QMI8658C 未接（GPIO8/9 扫描 0 应答，无传感器数据流）；TF 卡已格式化就绪（32G，7 天清理） |
| 版本 | 分支 `m0/week1-foundation`（v0.1-m0） |
| 日期 / 执行 | 2026-12-16 20:43–20:58 CST；23:55–23:59 ESP32 串口复核；2026-12-17 00:16–00:43 ESP32 测试固件构建 / 烧录 / 串口验证。B（Claude 协助），经 `ssh cat@192.168.1.10` |
| 外设清单 | 单摄：Jieli 4c4a:4a55 "USB Composite Device / DV20 USB"（带 USB 音频接口）；TF：SD32G 29.7 GiB（mmcblk1）；4G：Quectel EC200A 2c7c:6005（cdc_ether + 3 个 option AT 口）；ESP32-S3 N16R8 经 USB 串口 1a86:55d3（QinHeng USB Single Serial，SN 5C85000805）→ ttyACM0 |

## 1. 接入拓扑与快照

快照：`../board/peripherals_snapshot_*.log`。

- 4 个外设（4G、摄像头、ESP32 串口、蓝牙）都挂在同一个 EHCI USB 2.0 控制器（Bus 2）经两级 4 口 HUB 之下，**共享 480 Mbps 上行**；双摄/高码率时需注意带宽。
- 摄像头节点：`/dev/video20`（采集，`/dev/v4l/by-id/usb-Jieli_Technology_USB_Composite_Device-video-index0`）；`/dev/video21` 为元数据节点（无格式）。
- TF 卡：`mmcblk1` 29.7 GiB（SD32G）；`mmcblk1p1` 512M vfat `bootfs`（自动挂载 `/media/cat/bootfs`，内容是 Raspberry Pi OS 的 boot 文件）；`mmcblk1p2` 29.2G ext4 `rootfs`。dmesg：`EXT4-fs (mmcblk1p2): couldn't mount RDWR because of unsupported optional features (10000)`（feature 0x10000 = 加密特性，当前内核不支持 RW 挂载）；`mount -o ro` 可挂载（内核先做 journal recovery，随后以 ro 挂载，已卸载）。**2026-12-16 21:25 经用户授权整卡格式化为单分区 ext4（标签 `sdh_tf`，UUID `6739b0fb-d548-4683-85e7-db1015815b8d`，挂在 `/mnt/tfcard`，fstab `defaults,noatime,nofail`）；以上为格式化前状态。**
- 4G：`usb1` 由 NetworkManager 自动连接（`有线连接 4`），`192.168.43.100/24`，默认路由 `via 192.168.43.1`；同时获得公网 IPv6 `2408:8469:adc0:690:.../64` 及 v6 默认路由。
- ESP32：`/dev/ttyACM0`（`usb-1a86_USB_Single_Serial_5C85000805-if00`，CDC ACM）。**2026-12-16 23:55 复核（见 `esp32_serial_verify_20261216T2355.log`）**：串口链路可用——打开 ttyACM0 后 cdc_acm 置 DTR=1/RTS=1，会把 ESP32 按在复位态（自动复位电路 DTR→IO0、RTS→EN），通信前须清 DTR/RTS；RTS 脉冲复位后 115200 读到 ROM 日志（`ESP-ROM:esp32s3-20210327` … `boot:0xb (SPI_FAST_FLASH_BOOT)` … `entry 0x403c88b8`）；DTR/RTS 时序可进下载模式（`boot:0x3 (DOWNLOAD(USB/UART0)) waiting for download`）；随后 UART0 静默（当时 flash 内不是我们的固件）。23:12–23:14 的反复掉线重连与现场插拔吻合（用户确认 4G 为其拔掉），判断为插拔/接触所致；早先“打开即重枚举”的说法作废。**2026-12-17 00:43（见 `esp32_imu_test_20261217T0043.log`）**：已烧录我方测试固件 `sdh_imu_test` v0.1（ESP-IDF v6.0.3）——115200 读到二级引导日志、应用横幅 `# sdh_imu_test v0.1 (Dec 17 2026 00:40:56) i2c sda=8 scl=9 100Hz`、`# i2c scan sda=8 scl=9 0x08..0x77: 0 device(s) acked` 与 `E imu_init err=ESP_ERR_NOT_FOUND` 重试行；用户确认 QMI8658C 目前未接，待按 SDA=GPIO8 / SCL=GPIO9 / 3V3 / GND 接线后复测采样。

## 2. 单项测试结果

| 项 | 命令（板子上） | 结果 |
|---|---|---|
| 摄像头格式 | `v4l2-ctl -d /dev/video20 --list-formats-ext` | MJPG：1920×1080 / 1280×720 / 640×480 / 480×320 / 720×480 @30 fps；YUYV：640×480@22、320×240@30/25 |
| 摄像头采集 | `bench/camera_probe.sh --seconds 8 --fps 5 --size 640x480 /dev/video20` | ffmpeg 8 s 采到 189 帧（约 25.6 fps）；**`-framerate 5` 未被相机接受**（DV20 固定约 25–30 fps，需应用层限速）；`camera_probe_204549.log` |
| TF 写速（格式化前 bootfs） | `bench/tfcard_bench.sh /media/cat/bootfs 256` | 256 MiB 写入 10.97 s = **24.5 MB/s**（含 `conv=fsync`）；回读 3.5 GB/s 是 page cache（无意义）；测试文件已删除；`tfcard_bench_204647.log` |
| TF 格式化后 1 GiB 写速 | `bench/tfcard_bench.sh /mnt/tfcard 1024`（用户授权整卡格式化后） | 单分区 ext4 `sdh_tf`（29.7G）挂 `/mnt/tfcard`；写入 1024 MiB 用时 40.4 s = **26.6 MB/s**（含 fsync）；回读 6.4 GB/s 为 page cache；`tf_format_212547.log`、`tfcard_bench_formatted_212614.log` |
| 4G 连通 | `ping -I usb1 223.5.5.5`、`ping -6 2400:3200::1`（root） | IPv4 6/6（19–47 ms，平均 35 ms）；IPv6 4/4（19–28 ms，平均 24 ms）；默认路由 ping 4/4（20–40 ms）；`4g_probe_204751.log` |
| 4G 下载 | `curl -m 40 https://mirrors.aliyun.com/ubuntu/ls-lR.gz`；`curl -6 https://www.baidu.com` | 40 s 下 33.2 MB（**约 0.83 MB/s ≈ 6.6 Mbps**，`-m 40` 截断，单次采样）；IPv6 访问百度 200 / 0.58 s；`4g_probe_204751.log` |
| 4G（非 root ping） | `bench/network_probe.sh`（以 cat 运行） | `ping: socket: 不允许的操作` —— 普通用户无 raw socket 权限；带 ping 的基准需 root 或改用 TCP 探测；`network_probe_204711.log` |
| ESP32 | `lsusb`、`ls -l /dev/serial/by-id/`、读 `/dev/ttyACM0` | 1a86:55d3 "USB Single Serial"（SN 5C85000805）→ ttyACM0；20:49 打开串口触发 USB 断开重枚举，未读到输出（`esp32_serial_probe_204903.log`）；**23:55 复核已打通，见 `esp32_serial_verify_20261216T2355.log`** |
| 并发演练 | `bench/m0_soak.sh`（单摄 + 4G ping + 系统统计，输出写 TF bootfs） | ① 240 s：9 段（8×30 s + 尾段 0.2 s），每 30 s 约 3.1 MB（800 kbps 档），共 23.7 MB；ping 47/47 成功；温度 30→37 °C，MemAvailable 3.36→3.00 GiB，load 峰值约 2.5（libx264 软编）。发现 `-framerate 5` 不生效（输出 30 fps + "More than 1000 frames duplicated"），**已把脚本改为 `-vf fps=$FPS`**；② 40 s 复测：`avg_frame_rate=5/1`、30 s 段 150 帧、无告警、ping 8/8。两次产物均已清理，TF 恢复 430 MB 空闲。`m0_soak_rehearsal_205114.log`、`m0_soak_5fps_check.log` |

## 3. 未达成的 M0 项与阻塞

1. **双摄**：目前只接 1 个 UVC 摄像头；前/后双摄同时 5 fps 写卡未测。
2. **2 小时并发**：2026-12-16 21:27 启动单摄 2 小时并发（单摄 + 4G ping + 系统统计，写格式化后的 `/mnt/tfcard`）；运行 21 分钟至 21:48 时**用户指示不做**，已停止并清理产物（运行期间：43 段录像、ping 253/253 成功、温度约 30–33 °C、可用内存约 3.0 GB、ffmpeg 日志出现 194 B 未细看的告警）。**2 小时并发未完成**；TF 容量问题已解决（格式化后 28 GB 可用）。
3. **传感器并发**：ESP32 测试固件 v0.1 已烧录运行（2026-12-17 00:43），但 QMI8658C 目前未接（用户确认；GPIO8/9 扫 0 应答）；按 SDA=GPIO8 / SCL=GPIO9 / 3V3 / GND 接好后复位即出 100 Hz 采样行（无需重烧），复测后再做并发。
4. 4G 吞吐只有一次 40 s 截断采样（约 6.6 Mbps），不代表峰值；套餐 / 信号强度未记录。
5. 摄像头自带的 USB 音频接口（snd-usb-audio）未测试。

## 4. 证据文件（SHA-256）

| 文件 | 说明 | SHA-256 |
|---|---|---|
| `../board/peripherals_snapshot_204507.log` | 外设接入快照：`lsusb` / `lsusb -t` / `lsblk` / v4l2 设备 / serial by-id / ip / nmcli / dmesg 尾部 | `5b5d4582283ec8640a6a3ec803784e54e9f05cdc5f8f1ee26f35fc2428df2ebb` |
| `camera_probe_204549.log` | `bench/camera_probe.sh` 对 /dev/video20、21 的格式与 8 s 采集 | `5a16bac237024ae2f391a5ab7fc4f9b5b8a0a78a3bb5e7cb3c108ffbaa303f91` |
| `tfcard_bench_204647.log` | TF bootfs 256 MiB 写/读测速（文件已删） | `552f2a5f56d60e8db2be2a8c46dc0fb7ad8e6f317bb3dff7c77e3ef626520d38` |
| `network_probe_204711.log` | `bench/network_probe.sh`（cat 用户，ping 因权限失败，curl 成功） | `becdb71a946d5d7d511ee5246938a6caa26c75f1b370df77c782dbb83103dc70` |
| `4g_probe_204751.log` | root 下 4G ping v4/v6、curl 测速、curl -6、usb1 统计、TF 残留检查 | `5e3560dfb33e3c0dc3fb7a57b1b60d3f36127d7f4cc0a2d36d18437f2a32dbad` |
| `esp32_serial_probe_204903.log` | ttyACM0 读取尝试（设备在打开时断开重枚举，无输出） | `775c686e11c27ff3962796af53297a1cc02d1d57792ad7393ad6ad17f5ccca8d` |
| `m0_soak_rehearsal_205114.log` | 240 s 单摄+4G 并发演练控制台输出（产物已清理） | `4f60510c82a9a31d8e15c54ebbd1bd1a6fb28da6233e7507ffb1aebffa1d2c8b` |
| `m0_soak_5fps_check.log` | 改 `-vf fps=$FPS` 后 40 s 复测控制台输出（产物已清理） | `a67ce92d39a3f9b6901c04e323af12a3f48e49595b38085f5e5d70b00aaa19e5` |
| `tf_format_212547.log` | TF 整卡格式化（wipefs + parted + mkfs.ext4，标签 sdh_tf，UUID 6739b0fb…） | `997a3247502c75183f00287fe5eb56ce9a19f00626320fbcf431060884b0ba26` |
| `tfcard_bench_formatted_212614.log` | 格式化后 /mnt/tfcard 1 GiB 写速 26.6 MB/s | `48bc3b4be39db4454a188ca25042b4124b18291c6bcf3c63d2c04d857b33fed7` |
| `esp32_serial_verify_20261216T2355.log` | ESP32-S3 串口链路复核：TIOCMGET、RTS 复位读 ROM 日志、进下载模式、复位回正常启动 | `7e2fb7ac812605ca739a0324601960283d4d7eb914f6090f9e9550a1f300a073` |
| `esp32_imu_test_20261217T0043.log` | ESP32-S3 测试固件 `sdh_imu_test` v0.1（ESP-IDF v6.0.3）：构建产物哈希、esptool 4.8.1 经 ttyACM0 烧录（0x0/0x8000/0x10000，16MB）、复位后 6 s 串口采集（引导日志 + 应用横幅 + GPIO8/9 扫 0 应答 + 重试行） | `58526dffef0faf2611f5d9c5e5261e7afb2f52cad49956e47597404f81af0fe0` |
