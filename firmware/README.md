# firmware — ESP32-S3 头盔固件

状态：**台架测试固件 v0.1 已烧录运行**（2026-12-17 00:43，ESP-IDF v6.0.3，目标 ESP32-S3 N16R8）：COM 口（UART0 / CH343 → RK3588 `/dev/ttyACM0`，115200 8N1）输出启动横幅与 QMI8658C 采样程序。**IMU 采样验证待接线**——用户确认 QMI8658C 目前未接到本 ESP32-S3，GPIO8/9 扫 I²C 0x08–0x77 无设备应答；按 `SDA=GPIO8 / SCL=GPIO9 / 3V3 / GND` 接好后复位即出 100 Hz 数据流，无需重烧。M1 起草 SDH3 帧与 PTT 契约；M2 实机验收。

## 当前源码（台架测试固件 `sdh_imu_test` v0.1）

- `CMakeLists.txt`、`main/CMakeLists.txt`：ESP-IDF 最小工程（`project(sdh_imu_test)`，`SRCS main.c qmi8658.c`）。
- `sdkconfig.defaults`：`esp32s3`、16MB flash（N16R8 实物；缺省 2MB 会触发 boot 日志告警）、1000 Hz tick（10 ms 采样周期）、控制台 UART0 115200。
- `main/qmi8658.[ch]`：QMI8658C 最小驱动——探测 0x6B/0x6A → 复位 0x60=0xB0 并轮询 RST_RESULT(0x4D)==0x80 → CTRL1=0x40（地址自增 + 小端）、CTRL2=0x26（±8g / 125 Hz）、CTRL3=0x66（±1024 dps / 112.1 Hz）、CTRL7=0x03（六轴使能）→ 从 0x35 连读 12 字节小端 int16；设备 I²C 速率 100 kHz。
- `main/main.c`：建 I²C0 主机（SDA=GPIO8、SCL=GPIO9，内部上拉；沿用旧 v3 接线表）→ `qmi8658_init` → 成功打印 `# qmi8658 ...` 并每 10 ms 读一次打印 `I seq t_ms ax ay az gx gy gz`（g=raw×8/32768，dps=raw×1024/32768）；失败打印 `E imu_init err=...` 每 2 s 重试，首次失败先扫 0x08–0x77 打印应答地址（台架诊断）。

## 构建 / 烧录 / 运行（已实测）

1. **构建**（Windows PC，ESP-IDF v6.0.3；Git Bash 下调 `idf.py` 前须清 `MSYSTEM` 环境变量，否则报 MSys/Mingw 不支持）：`idf.py set-target esp32s3`（首建）→ `idf.py build` → 产物 `build/bootloader/bootloader.bin`（烧 0x0）、`build/partition_table/partition-table.bin`（0x8000）、`build/sdh_imu_test.bin`（0x10000）。
2. **烧录**（经 RK3588 `/dev/ttyACM0`，esptool 4.8.1 装在板子用户目录；用 `python3 -m esptool`，`~/.local/bin/esptool.py` 被同名目录遮蔽不可用）：三个 bin 传到板子 `/tmp/sdh_fw/` 后
   `python3 -m esptool --chip esp32s3 -p /dev/ttyACM0 -b 115200 --before default_reset --after hard_reset write_flash 0x0 bootloader.bin 0x8000 partition-table.bin 0x10000 sdh_imu_test.bin`
3. **看输出**：宿主机打开 `/dev/ttyACM0` 115200 8N1 后须清 DTR/RTS（否则被自动复位电路按在复位态），RTS 脉冲复位可从头看启动日志（要点见下）。

## 串口输出格式（台架用，非 SDH3 帧）

- `# sdh_imu_test v0.1 (<date> <time>) i2c sda=8 scl=9 100Hz`：启动横幅
- `# i2c scan sda=8 scl=9 0x08..0x77: N device(s) acked`：初始化失败时首扫结果（有应答则每行 `# i2c ack 0xXX`）
- `# qmi8658 addr=0x6B whoami=0x05 rev=0xXX (expect whoami=0x05)`：IMU 就绪
- `I <seq> <t_ms> <ax> <ay> <az> <gx> <gy> <gz>`：100 Hz 采样行（`t_ms` = esp_timer 毫秒，原始 int16）
- `E imu_init err=<err> (retry 2000 ms)`：初始化失败重试；`E <seq> <t_ms> <err>`：单次读取失败

验证记录：`evidence/v0.1-m0/peripherals/esp32_imu_test_20261217T0043.log`（构建 / 烧录 / 串口输出；当前停在“IMU 未接、扫描 0 应答”）。

## 后续职责（计划 §3、§4，未做）

- 100 Hz IMU 采样 → 200 ms 打包（20 或 10 个六轴样本，每样本 12 字节，缺样留空不补零）→ USB CDC SDH3 帧。
- 传感器：IMU、PPG/心率血氧、体温、温湿度/光照（TEMT6000）、INA226（HW-899 分流电阻 R100=0.1Ω，满量程 ±0.8192 A，注意旧固件 20 mΩ 默认值会差 5 倍）。
- SOS 键（长按 2 s，低电平有效 GPIO10）→ 本地声光 + 立即上报；确认/取消键（离线确认）；**独立 PTT 语音键**（去抖 50 ms → 打断播报 → 16 kHz/16 bit 单声道 PCM → 最长 15 s；松手 <300 ms 仅打断）。
- 音频：功放 + 麦克风集成在 LU-ASR01 板上（用户确认 2026-12-16）→ 骨传导 8Ω 1W（不用扬声器）；与 ESP32 接线待核（旧 GPIO 5/6/7、4/12/39 按 INMP441 + MAX98357A 直连的假设作废）。安全提示使用预存音频，不依赖网络。
- 断电/断网时安全事件写 NVS 队列；平台重试按 1/2/4/8 s 退避（上限 60 s）。
- 删除旧工程 esp-sr 唤醒词/命令词；不复用旧仓堆叠代码，只按模块移植并配套测试。

- 串口要点（COM 口 / CH343 → RK3588 `/dev/ttyACM0`，2026-12-16 23:55 实测，见 `evidence/v0.1-m0/peripherals/esp32_serial_verify_20261216T2355.log`）：115200 8N1 可读 ROM 启动日志；宿主机打开端口后须清 DTR/RTS（如 pyserial `dtr=False, rts=False`）再通信，否则自动复位电路把芯片按住复位；RTS 脉冲 = 复位（DTR=0，RTS 1→0）；下载模式时序 DTR 0→1→0、RTS 1→0（ROM 打印 `DOWNLOAD(USB/UART0)`）。数据链路口（原生 USB 口 CDC 或 COM 口）在 M1 契约冻结时定。

约束：
- 键位接线以 `docs/week01/wiring.md` 与 `docs/week01/hardware-inventory.md` 为准；PTT/离线确认键 GPIO 尚未确认（待定）。
- I²C 引脚沿用旧 v3 接线表（SDA=GPIO8、SCL=GPIO9）；2026-12-17 用户确认 QMI8658C 目前未接，接好后复测 WHOAMI 与 100 Hz 采样。旧 v3 固件用 100 kHz + 外部上拉；本固件同用 100 kHz（探测 100 kHz 由驱动固定），内部上拉开启。
- 当前 ESP32-S3 flash 内为本测试固件 v0.1；后续固件迭代沿用同一烧录链路。
