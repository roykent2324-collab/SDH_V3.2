# 开发与隔离测试环境说明

状态：**初稿**（M0 W2，2026-12-16）｜ 依据用户口径：云服务器 = **用户笔记本自建服务器 + 樱花内网穿透（Sakura Frp）+ 樱花免费域名**（非公有云）。本文件定义“哪些东西跑在哪、怎么隔离、哪些外部依赖 mock”；环境本身随 M1 代码（backend 骨架 + docker-compose）落地。

## 1. 三层环境

| 环境 | 位置 | 数据 | 外部依赖 | 用途 |
|---|---|---|---|---|
| **隔离测试**（默认，CI / 本地随时跑） | 开发机进程内（pytest） | 临时 SQLite 文件 / 内存，用例结束即删 | **全部 mock，不访问外网** | 单测、契约测试、回归；不花钱、不依赖硬件与网络 |
| **开发联调**（dev） | 用户笔记本：FastAPI + PostgreSQL + Redis + MQTT（Docker）→ 樱花内网穿透 → 樱花免费域名 | 独立 `sdh_dev` 库 + 种子数据 | 可开真实云模型 key（限额），其余先 mock | 板子 / 模拟器 / 客户端联调 |
| **生产 / 演示** | 未定（M 后段再评估） | — | — | 暂不设；笔记本方案只承诺开发联调 |

## 2. 开发机现状（2026-12-16 检查）

- Windows 11 + Git Bash；Python **3.11.9**（pip 24.0，内置 sqlite 3.45.1）；Node 24.18.1。
- Docker CLI 已装（Docker Desktop），**检查时 daemon 未启动**（`failed to connect … dockerDesktopLinuxEngine`）→ 用 Docker 前先启动 Docker Desktop。
- 本机无 `psql`、无 `mosquitto` → PostgreSQL / MQTT broker 一律走 Docker 容器，不装本机服务。

## 3. 隔离测试环境（B04 隔离适配器）

- Python venv + `backend/pyproject.toml`（M1 落地）；`pytest` + `ruff` 为门禁。
- 数据库：SQLite 单文件（每用例独立、用完删），字段与 `docs/design/data-schema.md` 同构；不依赖 PostgreSQL 专有特性。
- 外部依赖全部假实现（可注入超时 / 失败）：
  - AI 网关（LLM / VLM / ASR / TTS）→ mock 响应 + 超时/失败注入；
  - MQTT → 内存队列；WS → 测试客户端；
  - QQ 邮箱 → 捕获型 outbox（只记录不真发）；
  - 高德 → 本地静态样本；饿了么等平台 → 模拟订单数据，界面标注“模拟”。
- 铁律：测试不连 dev/生产库、不调真实平台/模型 API、不发真实邮件、不拨任何电话（更不拨急救号码）；`SDH_ENV=test`，不读真实凭据。

## 4. 开发联调环境（dev，笔记本）

- 组成（M1 进 `deploy/docker-compose.dev.yml`）：PostgreSQL、Redis、MQTT broker（Eclipse Mosquitto）、FastAPI（uvicorn，本机或容器）。
- 端口规划（只在本机监听；仅必要端口经樱花穿透暴露）：

| 服务 | 本机端口 | 经樱花穿透 | 说明 |
|---|---|---|---|
| FastAPI HTTP / WSS | 8000 | 是 | 板子 / 模拟器 / 客户端入口（REST + `/v1/events`、`/v1/voice`） |
| MQTT | 1883（容器）/ 8883 TLS | 联调需要时 | 设备遥测与事件；口令在 `.env` |
| PostgreSQL | 5432 | **否** | 只本机 |
| Redis | 6379 | **否** | 只本机 |

- 樱花内网穿透（Sakura Frp）：
  - 免费套餐 + 免费二级域名；隧道本地目标 `127.0.0.1:8000`；
  - **笔记本休眠/合盖会断**：联调时电源计划设为不睡眠；免费隧道带宽/连接数有限，只做联调，不做压测；
  - 隧道地址/域名可能变化 → 地址只写本地 `.env`（如 `SDH_PUBLIC_BASE_URL`），**不硬编码进代码、不入库**；穿透 token 只存本机；
  - 本地先 `uvicorn` 跑通，再挂穿透；穿透不稳时回退“局域网/本机直连”。
- 环境隔离：`SDH_ENV=dev`；`SDH_DATABASE_URL=postgresql://…/sdh_dev`、`SDH_REDIS_URL`、`SDH_MQTT_URL` 只放本地 `.env`（已 gitignore），仓库只有 `.env.example` 占位。
- 数据隔离：dev 库独立，不混入任何真实用户数据；可随时清空重建（M1 提供 seed / reset 脚本）；测试永远不写 dev 库。
- 真实外部调用限额：AI 网关对真实 key 设每日/每分钟额度与超时；默认走 mock，需要真实调用时显式开开关（命令行参数或 `.env` 开关）。

## 5. 待 M1 落地（当前只有设计，没有代码）

- `backend/`：FastAPI 骨架 + `pyproject.toml` + 迁移/建表 + `pytest` 冒烟。
- `deploy/docker-compose.dev.yml` + `deploy/.env.example`。
- `sim/`：四台模拟设备（走与真设备相同的 MQTT / REST 接口）。
- 命令清单（届时写进 `README.md` / `backend/README.md`）：`pytest`、`ruff check`、`docker compose -f deploy/docker-compose.dev.yml up -d`、`uvicorn …`。
