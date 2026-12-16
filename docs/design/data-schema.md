# 数据表设计：设备 / 事件 / 授权 / 回执

状态：**初稿**（M0 W2，2026-12-16）｜ 适用：云端后端（PostgreSQL 主库；隔离测试用同构的 SQLite 子集）｜ 口径来源：V3.2 计划 §4 / §8、`contracts/README.md`。M1 冻结接口时同步修订本表，字段名以契约为准。

## 0. 通用约定

- **主键**：服务端生成的文本 ID（ULID 或 UUIDv4），大小写敏感，长度 ≤ 40。
- **时间**：库内一律 UTC（`TIMESTAMPTZ`）；事件必须同时保存设备侧时间字段（`occurred_mono_ms`、`clock_offset_ms`、`time_source`），**不得用服务端接收时间替代事故时间**；`received_at` 只用于排障与排序。
- **版本与幂等**：`incidents.version` 每次变更 +1，客户端带 `expected_version` + `idempotency_key`；冲突返回最新状态；`idempotency_key` 唯一，重复请求返回已有结果、不产生重复副作用。
- **去重**：设备端为每次触发生成 `local_event_id`（离线队列原文保留），服务端以 `(device_id, local_event_id)` 唯一约束做补传幂等。
- **PII 最小化**：只存业务必需字段；联系方式脱敏/单独存放，日志不落原文。
- **状态变更留痕**：事件每次流转写一条 `incident_transitions`（时间线 / 审计 / 回放）。

## 1. `devices` 设备表

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| `device_id` | TEXT | PK | 设备唯一编号，用于 MQTT topic `sdh/v1/{id}/…` |
| `model` | TEXT | | 硬件型号 / 版本 |
| `firmware_version` | TEXT | | 最近上报的固件版本 |
| `owner_rider_id` | TEXT | NULL，索引 | 当前绑定的骑手（未绑定为空） |
| `status` | TEXT | NOT NULL，默认 `active` | `active` / `disabled` / `retired` |
| `last_seen_at` | TIMESTAMPTZ | NULL，索引 | 最近一次遥测 / 心跳 |
| `last_boot_id` | TEXT | NULL | 最近一次启动会话 ID |
| `created_at` | TIMESTAMPTZ | NOT NULL | |
| `updated_at` | TIMESTAMPTZ | NOT NULL | |

索引：`(owner_rider_id)`、`(status)`、`(last_seen_at)`。配对码不进本表（一次性、短 TTL，放 Redis 或 `pairing_codes`）。

## 2. `incidents` 事件表

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| `incident_id` | TEXT | PK | 服务端生成 |
| `device_id` | TEXT | NOT NULL → devices | |
| `local_event_id` | TEXT | NOT NULL | 设备端事件 ID（离线补传去重） |
| `type` | TEXT | NOT NULL | `sos` / `fall` / `collision` / `health` / `long_inactive` / `manual` 等 |
| `source` | TEXT | NOT NULL | `device_rule` / `rider_manual` / `cloud` |
| `severity` | TEXT | NOT NULL | `low` / `medium` / `high` / `critical` |
| `status` | TEXT | NOT NULL，默认 `active` | `active` / `confirmed` / `cancelled` / `resolved` |
| `version` | INTEGER | NOT NULL，默认 1 | 乐观锁 + 回执版本 |
| `occurred_at` | TIMESTAMPTZ | NOT NULL | 触发时刻（设备时间换算 UTC） |
| `occurred_mono_ms` | BIGINT | NOT NULL | 设备单调时钟 |
| `clock_offset_ms` | INTEGER | NULL | 估计时钟偏差 |
| `time_source` | TEXT | NULL | `esp_mono` / `gnss` / `ntp` 等 |
| `received_at` | TIMESTAMPTZ | NOT NULL | 服务端首次收到（排障用） |
| `lat` / `lng` | DOUBLE PRECISION | NULL | 触发位置 |
| `location_accuracy_m` | REAL | NULL | 精度估计 |
| `location_source` | TEXT | NULL | `gnss` / `last_known` / `none` |
| `location_at` | TIMESTAMPTZ | NULL | 该位置的取得时刻（时效判断） |
| `cancelled_reason` | TEXT | NULL | 仅倒计时内取消等 |
| `cancelled_by` | TEXT | NULL | `device_offline_key` / `rider_app` / `cloud` |
| `confirmed_at` / `resolved_at` | TIMESTAMPTZ | NULL | |
| `created_at` / `updated_at` | TIMESTAMPTZ | NOT NULL | |

约束：`UNIQUE(device_id, local_event_id)`；索引：`(device_id, occurred_at DESC)`、`(status)`、`(occurred_at DESC)`。

状态机（对应界面六态：无告警 / 本地倒计时 / 求助已发起 / 已取消 / 离线待补传 / 等待云端转发）：

```
active ── confirm（骑手/家属/管理员） ──▶ confirmed ── resolve ──▶ resolved
   │
   ├── cancel（仅倒计时内；设备离线确认键 / 绑定 App 经设备确认 / 云端接口）──▶ cancelled
   └── resolve（超时关闭 / 管理员关闭）──▶ resolved
```

- 离线时设备先把事件写入本地队列（`local_event_id` 已生成），联网后按 `(device_id, local_event_id)` 幂等补传；服务端时间线用 `occurred_at`，界面显示“离线补传”。
- 每次流转：`version += 1`，并写 `incident_transitions`。

## 3. `incident_transitions` 事件流转（时间线 / 审计）

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| `id` | BIGSERIAL | PK | |
| `incident_id` | TEXT | NOT NULL → incidents | |
| `seq` | INTEGER | NOT NULL | 事件内递增 |
| `action` | TEXT | NOT NULL | `create` / `confirm` / `cancel` / `resolve` / `forward` / `note` |
| `actor_type` | TEXT | NOT NULL | `device` / `rider` / `family` / `admin` / `system` |
| `actor_id` | TEXT | NULL | |
| `from_status` / `to_status` | TEXT | | |
| `at` | TIMESTAMPTZ | NOT NULL | 动作发生时刻 |
| `payload` | JSONB | NULL | 附加信息（如取消原因） |

约束：`UNIQUE(incident_id, seq)`。

## 4. `grants` 授权表

敏感字段逐项授权（`contracts/README.md`）；一行一个（被授权人 × 权限项）。

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| `grant_id` | TEXT | PK | |
| `rider_id` | TEXT | NOT NULL | 授权人（骑手） |
| `grantee_type` | TEXT | NOT NULL | `family` / `admin` / `rescue` |
| `grantee_id` | TEXT | NOT NULL | 被授权用户 ID |
| `scope` | TEXT | NOT NULL | `location` / `health` / `events` / `evidence` / `voice` |
| `status` | TEXT | NOT NULL，默认 `active` | `active` / `revoked` / `expired` |
| `granted_at` | TIMESTAMPTZ | NOT NULL | |
| `expires_at` | TIMESTAMPTZ | NULL | 到期自动失效 |
| `revoked_at` | TIMESTAMPTZ | NULL | |
| `revoked_by` | TEXT | NULL | |
| `updated_at` | TIMESTAMPTZ | NOT NULL | |

约束：`UNIQUE(rider_id, grantee_id, scope)`；索引：`(grantee_id, status)`、`(rider_id, status)`。
规则：撤销即时生效（鉴权读库 + 失效缓存 + 订阅关系同步撤销）；导出与撤销动作写审计日志。

## 5. `receipts` 回执表（通知送达 / 设备状态回执）

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| `receipt_id` | TEXT | PK | |
| `incident_id` | TEXT | NULL → incidents | 告警相关回执 |
| `channel` | TEXT | NOT NULL | `app_push` / `email` / `ws` / `device_ack` / `device_status` |
| `target_type` | TEXT | NOT NULL | `family` / `rider` / `admin` / `device` |
| `target_id` | TEXT | NOT NULL | 接收方 ID |
| `state` | TEXT | NOT NULL，默认 `queued` | `queued` / `sent` / `delivered` / `read` / `failed` / `expired` |
| `idempotency_key` | TEXT | NOT NULL，UNIQUE | 同一事件 × 通道 × 轮次只发一次 |
| `attempts` | INTEGER | NOT NULL，默认 0 | 重试次数 |
| `last_error` | TEXT | NULL | |
| `provider_msg_id` | TEXT | NULL | 通道侧消息号（如存在） |
| `created_at` | TIMESTAMPTZ | NOT NULL | |
| `sent_at` / `delivered_at` / `read_at` | TIMESTAMPTZ | NULL | 只在收到对应明确回执时填写 |
| `updated_at` | TIMESTAMPTZ | NOT NULL | |

索引：`(incident_id)`、`(state)`、`(target_type, target_id, created_at DESC)`。

状态机与界面口径（`docs/design/ui-light.md` §5）：

```
queued ─▶ sent ─▶ delivered ─▶ read
             └──▶ failed（可重试）/ expired（超时未回执）
```

- **只有收到明确回执才允许置 `delivered` / `read`**；邮件 / 推送若通道不提供回执能力，停在 `sent`，界面显示“已发送（无回执）”而不是“已送达/已读”。
- 设备回执（`device_ack` / `device_status`）走同表不同 `channel`，用于“云端转发 → 设备已收到（LED/语音反馈）”。
- 重试：退避 1/2/4/8 s + 抖动，上限 60 s；放弃前 `attempts` 上限可配，失败可见可恢复。

## 6. 后续里程碑（不在本次四表内）

- 遥测批次 `telemetry_batches`（按设备 + `boot_id` + `seq` 去重，按月分区）——M1 契约冻结后补。
- 证据上传 `evidence_uploads`（块续传、字节数 + SHA-256 校验）——M5 证据链前补。
- 审计日志 `audit_log`、账号 `users` / `riders`、AI 调用记录——M1 起按需补。
