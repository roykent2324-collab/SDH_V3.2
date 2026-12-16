# 骑安智盔 SDH V3.2 — 双摄定版

> 大模型驱动的配送员全时动态感知与主动守护可穿戴设备（外卖骑手 / 跑腿 / 快递员）
> 方案日期：2026-12-16 ｜ 4 人研发组：A 固件硬件 · B 边缘视觉 · C 云端数据 · D 用户端

## 文档依据

| 文档 | 位置 |
|---|---|
| 需求说明书（F01–F24，含功能 1 骑行姿态实时感知） | [docs/reference/说明书_大模型驱动的配送员全时动态感知与主动守护可穿戴设备.docx](docs/reference/说明书_大模型驱动的配送员全时动态感知与主动守护可穿戴设备.docx) |
| 详细开发计划 V3.2（双摄定版，13 章） | [docs/reference/开发计划_SDH_V3.2_双摄详细开发计划.docx](docs/reference/开发计划_SDH_V3.2_双摄详细开发计划.docx) |

## 当前阶段

**M0（第 1–2 周）：板卡接入与基准** — 任务清单、交付物与阻塞见 [docs/milestones/M0.md](docs/milestones/M0.md)。

## 定型方案（V3.2 双摄）

- **头盔端**：ESP32-S3 — IMU（QMI8658C）100 Hz 采样（50 Hz 可配）、SOS / PTT 语音（环形金属自复位带灯按键）/ 离线确认按键、音频（LU-ASR01 板集成功放 + 麦克风 → 8Ω 1W 骨传导，仅骨传导不用扬声器）、本地声光与本地确认计时。
- **边缘计算盒**：野火鲁班猫 5（RK3588，4 GB + 32 GB eMMC + 32 GB TF 卡，约 7 天清理）— 前后双摄 UVC、RKNN YOLO11n、H.264 分片录像、4G/GNSS、USB SDH3 网关。
- **云端**：FastAPI + PostgreSQL + MQTT + Redis + AI 网关（ASR / 对话 / VLM / TTS `zh-CN-XiaoyiNeural`）。
- **客户端**：Qt 6（C++ Widgets，浅色）管理端 / 家属端 / 骑手 Windows 工作台；Android 骑手端（Kotlin，浅色重绘 UI）。
- **关键约定**：独立按键 PTT——按住说话、松开提交，无唤醒词；双摄定版（前 + 后，不承诺 360° 全景拼接，左右为已知盲区）；全部界面浅色主题；24 项功能编号 F01–F24 分期交付，先做 F16 / F19 / F22 / F24 四项进阶。

## 仓库结构

| 目录 | 用途 | 阶段 |
|---|---|---|
| `docs/` | 里程碑、硬件与接线、依赖登记、设计规范、决策记录 | 持续 |
| `contracts/` | SDH3 帧 / MQTT / REST / WSS 契约与样本 | M1 冻结 |
| `bench/` | M0 基准脚本（板卡体检、双摄/写卡/4G/2 小时并发） | M0 |
| `firmware/` | ESP32-S3 固件（ESP-IDF；台架测试固件 v0.1 已烧录，见 [firmware/README.md](firmware/README.md)） | M0 起 |
| `edge/` | RK3588 网关、采集、RKNN 推理、录像 | M1+ |
| `backend/` | 云端 FastAPI + PostgreSQL + MQTT + AI 网关 | M1+ |
| `clients/qt/` | Qt 6 Widgets 三端（admin / family / rider-desktop） | M1+ |
| `clients/android/` | Android 骑手端（Kotlin，浅色重绘） | M1+ |
| `sim/` | 四台模拟设备 | M1 |
| `tests/` | 自动化测试、契约测试 | M1+ |
| `deploy/` | 部署、容器/服务单元、环境模板 | M1+ |
| `evidence/` | 验收证据（按版本 / 测试号 / 轮次） | 持续 |

## 开发规则（必须遵守）

见 [docs/engineering-rules.md](docs/engineering-rules.md)。要点：一功能一分支、一阶段一 PR；出错回滚到绿点重做，不在坏状态上叠补丁；凭据、私钥、生产地址、个人数据一律不入库；验收结论只用“未测 / 模拟通过 / 实机通过 / 真实联调通过 / 失败 / 受阻”。

## 快速开始

- 板子上电后接入与只读体检：[docs/week01/board-access.md](docs/week01/board-access.md)（脚本 `bench/board_probe.sh`）。
- M0 基准与通过条件：[bench/README.md](bench/README.md)。
