# backend — 云端服务

状态：**占位**（M1 起草接口与样本；M2 起实现）。

职责（计划 §4、§4.1）：
- FastAPI REST：设备、事件状态机（`/v1/incidents/{id}` 的 confirm / cancel / ack / resolve，携带预期版本与幂等键）、证据上传（`/v1/evidence/uploads`）、授权 `/v1/grants`、报告 `/v1/reports`、日报、热力图（模拟数据需标注）。
- MQTT QoS 1：`sdh/v1/{id}/telemetry` 与 `sdh/v1/{id}/events` + `/ack`；按设备 + 启动会话 + 序列去重；先落库再回执。
- PostgreSQL 分区表：遥测（含 100/50 Hz 姿态流批次）、事件、回执；Redis 做缓存/会话；不使用以云端接收时间替代事故时间。
- AI 网关：ASR / 对话 LLM / VLM / TTS（`zh-CN-XiaoyiNeural`），超时、预算、审计、P50/P95；安全提示预生成；LLM 不改统计数字、不定责、不自动拨 120。
- 风险总线与日报：确定性统计 + LLM 文案（F13/F14 等）；外部接口不可用时明确标注“模拟”。

约束：
- 凭据只来自环境变量 / `.env`（不入库，模板见根目录 `.env.example`）。
- 密码/令牌使用可配置哈希与过期；接口鉴权与审计留痕；禁止把旧仓库里的地址与密钥带入。
