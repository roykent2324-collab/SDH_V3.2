# firmware — ESP32-S3 头盔固件

状态：**占位**（M0 只做台架准备；M1 起草 SDH3 帧与 PTT 契约；M2 实机验收）。

职责（计划 §3、§4）：
- 100 Hz IMU 采样 → 200 ms 打包（20 或 10 个六轴样本，每样本 12 字节，缺样留空不补零）→ USB CDC SDH3 帧。
- 传感器：IMU、PPG/心率血氧、体温、温湿度/光照（TEMT6000）、INA226（HW-899 分流电阻 R100=0.1Ω，满量程 ±0.8192 A，注意旧固件 20 mΩ 默认值会差 5 倍）。
- SOS 键（长按 2 s，低电平有效 GPIO10）→ 本地声光 + 立即上报；确认/取消键（离线确认）；**独立 PTT 语音键**（去抖 50 ms → 打断播报 → 16 kHz/16 bit 单声道 PCM → 最长 15 s；松手 <300 ms 仅打断）。
- 音频：功放 + 麦克风集成在 LU-ASR01 板上（用户确认 2026-12-16）→ 骨传导 8Ω 1W（不用扬声器）；与 ESP32 接线待核（旧 GPIO 5/6/7、4/12/39 按 INMP441 + MAX98357A 直连的假设作废）。安全提示使用预存音频，不依赖网络。
- 断电/断网时安全事件写 NVS 队列；平台重试按 1/2/4/8 s 退避（上限 60 s）。
- 删除旧工程 esp-sr 唤醒词/命令词；不复用旧仓堆叠代码，只按模块移植并配套测试。

- 串口要点（COM 口 / CH343 → RK3588 `/dev/ttyACM0`，2026-12-16 23:55 实测，见 `evidence/v0.1-m0/peripherals/esp32_serial_verify_20261216T2355.log`）：115200 8N1 可读 ROM 启动日志；宿主机打开端口后须清 DTR/RTS（如 pyserial `dtr=False, rts=False`）再通信，否则自动复位电路把芯片按住复位；RTS 脉冲 = 复位（DTR=0，RTS 1→0）；下载模式时序 DTR 0→1→0、RTS 1→0（ROM 打印 `DOWNLOAD(USB/UART0)`）。数据链路口（原生 USB 口 CDC 或 COM 口）在 M1 契约冻结时定。

约束：
- 键位接线以 `docs/week01/wiring.md` 与 `docs/week01/hardware-inventory.md` 为准；PTT/离线确认键 GPIO 尚未确认（待定）。
- 当前无源码；进场时间见 `docs/milestones/M0.md` 与 `docs/engineering-rules.md`。
