# 第 1 周 · 旧资产清单与凭据风险（只读盘点）

状态：**清单完成**（2026-12-16）｜ 本次为只读盘点：未改动旧仓库/旧压缩包，未读取或输出任何凭据值，未解压到新仓。
**2026-12-16 用户决定：不做旧资产抽取（“没啥好用的”）** —— 本清单仅留档，不再从旧包/旧仓复制资产。原则（计划 B12）：只读保全 → 扫描 → 白名单导入 → 轮换旧密钥；其中“白名单导入”按用户口径取消，凭据风险登记与轮换继续有效。旧凭据与旧压缩包不得进入公开仓库，不得外传。

## 1. 旧压缩包（哈希为 2026-12-16 计算）

| 文件（开发机） | 大小（字节） | SHA-256 | 说明 | 处置建议 |
|---|---:|---|---|---|
| `SmallDragn_smart-helmet-v2.zip` | 4,383,604,215 | `8460fc68ea8666d170381d3847bf3c587033a8e1309a1f3ea31251636c80cb20` | v2 最终工作区快照（2026-11-18）；136,025 文件 / 解压约 6.7 GB；≈95% 为 venv/node_modules/录像等可再生产物 | 保留原包；只抽取独有资产（见 §4）；**含凭据，不外传** |
| `SmallDragn_smart-helmet-v3.zip` | 185,377,491 | `5f5dfca753de8990ab9383795327dcd77854e670a58a89183aacc44ca44c5c9f` | v3 快照（2026-11-27），与当前 v3 目录同版本（HEAD `b407b5e`） | 与 v3 目录重复，可后续归档/删除；**含凭据** |
| `Smart Helmet1.zip` | 13,905,878 | `120184729435263312e2978d3cb1df2ed01e6ee195f9298ffacfb26d1de0761c` | 平行的另一条旧路线（NestJS/PostgreSQL/小程序/Expo/STM32 等，与本项目代码无血缘） | 仅作参考；默认不导入 |
| `SmallDragn_smart-helmet-v2 2026-10-30.zip` | 381,011,970 | `c2f98c4e9b45c8d50497d80bf1160bd6a88eb316790d2231c8837834141d94cd` | v2 早期（10-30）备份；大部分被 v2 最终包覆盖；独有：审计报告、batch23 PostgreSQL 备份（敏感） | 不导入；含凭据/数据库备份 |

说明：四个包均含敏感信息（根 `.env`、`config/local/*`、keystore、证书私钥、设备令牌、数据库备份等）——**未读取其内容值，仅登记文件名**；禁止上传、外传或作为公开资料。

## 2. 旧仓库（`SmallDragn_smart-helmet-v3`，只读核对，未改动）

| 项 | 值 |
|---|---|
| 分支 / HEAD | `main` / `b407b5e2b5c127197c6b360966323a29064ab07f`（2026-11-18 04:27） |
| 跟踪文件 | 401 |
| 工作树状态 | 370 删除（D）、27 修改（M）、22 未跟踪（??）——两代不兼容结构同处一树（HEAD 为 Web 演示版；工作树为 11-22~28 未提交原生版） |
| 测试 | 工作树无 `tests/`、`sim/`；`tools/` 空 |
| 凭据文件名（不读值） | `.env`；`config/local/{amap.env, cloud.env, cloud-v3.env, device.env, rdk.env, rider.env, rdk-device.json}`；`config/local/v3/{ca.pem, server.key, server.pem, device-token.txt, operator-login.txt, runtime.env, rdk-v3-profile.json}` |
| 处置 | 只读保全；不改旧仓（不在旧仓提交）；导入内容走白名单（见 §4）；旧凭据全部轮换 |

## 3. 凭据风险登记（全部只记文件名，不记值）

| 类别 | 位置（旧） | 动作 |
|---|---|---|
| SMTP / AI 网关配置 | v3 根 `.env` | **轮换全部口令/密钥**；新仓仅 `.env.example` |
| 高德 Key | v3 `config/local/amap.env` | 轮换 / 重新申请，配置到部署环境 |
| 云服务器、RDK SSH 口令 | v3 `config/local/*.env` | 改密 / 改密钥登录 |
| TLS 私钥与证书 | v3 `config/local/v3/{server.key, server.pem, ca.pem}` | 重签证书，弃用旧私钥 |
| 设备令牌 / 操作员登录 | v3 `config/local/v3/{device-token.txt, operator-login.txt, runtime.env, rdk-v3-profile.json}` | 全部失效重发 |
| 安卓 keystore、数据库备份 | v2 包内（及 10-30 包） | 不入库；旧签名/备份作废或离线保存 |
| SQLite/PostgreSQL 运行数据 | v3 `data/`、v2 包内 | 不导入；如需样本，走脱敏 |

## 4. 白名单导入候选（留档；已决定不做）

> 2026-12-16 用户决定：**不做旧资产抽取**。下表仅留档，不再复制/导入；旧包与旧仓保持原样，不要放进新仓。旧凭据轮换仍按 §3 执行。

| 候选 | 来源 | 用途 | 注意 |
|---|---|---|---|
| `docs/V3_FEATURES.md`、`docs/V3_OPERATIONS.md`、`docs/hardware/*.md`（HEAD） | v3 仓（git show） | 旧功能实测口径、接线/引脚参考 | 仅文档；核对与 V3.2 的差异 |
| `research/imu/real_data/stage05c|05d`（CSV） | v2 包 | 真实 IMU 样本（六面标定/原始 433 采样） | 数据文件；检查无个人信息 |
| `assets/models/yolo26n*.onnx`（2 个，各约 9.9 MB） | v2 包 | 旧视觉模型备份（V3.2 计划用 YOLO11n，非必需） | 不入库；仅备用 |
| `assets/media/{car,people,people_animals,street}.mp4`、`assets/routes.json`、`assets/pois.json` | v2 包 | 回放/演示素材、路线/POI | 不入库；放本地 `assets/` |
| `Sdh3Frame.h`（`sdh_common/`） | v3 固件 / v2 包 | SDH3 帧协议参考 | 需按 V3.2 重新冻结为契约 |
| 其他 v3 业务源码（sdh/、edge/） | v3 工作树/HEAD | M1 起按模块审查后决定是否移植 | 逐文件白名单，不整包导入 |

> ~~本地归档目标（不入库）：仓库外本地目录（建议与仓库同级的 `_archive/`，具体路径由操作者确定；抽取后登记文件数、大小、SHA-256）。~~ —— 已取消（不做抽取）。

## 5. 本轮完成 / 待做

- [x] 4 个旧压缩包 SHA-256 与大小登记
- [x] 旧仓 HEAD 与工作树状态只读核对
- [x] 凭据文件名与处置登记（未读值）
- [x] ~~从 v2 包抽取白名单资产到本地归档区~~ → **取消**（用户 2026-12-16：不做旧资产抽取）
- [ ] 旧凭据轮换清单执行（需负责人 C 落实）
- [x] ~~后续若删除旧包，须先确认白名单资产已抽取并校验~~ → 无抽取；旧包保持原样留存，删除与否由用户决定
