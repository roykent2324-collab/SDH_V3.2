# clients/qt — Qt 6 C++ Widgets 桌面端

状态：**占位**（M1 冻结浅色规范并建 `common`；M2 起逐端出壳）。

三个可执行 + 一个共享库（CMake，Qt 6 Widgets，C++17）：

| 目标 | 定位 |
|---|---|
| `common` | 浅色主题 QSS、HTTP/WebSocket 客户端、JSON 模型、通用组件（状态卡、时间线、告警条、空态） |
| `sdh-admin` | 管理平台：总览 / 骑手·设备·家属·站点 / 事件中心 / 地图 / 报表导出 / 系统配置 |
| `sdh-family` | 家属平台：绑定与授权 / 状态卡 / 地图与轨迹 / 告警详情 / 关怀留言 / 设置 |
| `sdh-rider-desktop` | 骑手 Windows 工作台（驻站/回家后使用）：今日 / 记录 / 设备自检 / 提醒 / 我的；**不承担骑行中实时告警**（Android 端负责） |

规范：统一浅色主题，色板与组件见 `docs/design/ui-light.md`（禁用暗色主题）；每页 ≤ ~200 行、单文件 ≤ ~400 行（`docs/engineering-rules.md`）。
所有外部接口不可用或未联调时，界面必须标注“模拟”。
