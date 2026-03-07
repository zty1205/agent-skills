# yapi-fetch Changelog

## [2.0.0] 2026/02/12

### 主要变更（Breaking）

- **配置格式**：不再支持 1.x 的 `项目ID=token` 或 `*=default_token`。**须重新配置 `assets/.yapi`**，仅保留两行：
  - `_yapi_token=xxx`（登录后从浏览器 Cookie 获取）
  - `_yapi_uid=12329`
- **CLI 不再支持「直接传 URL」**：不再支持 `node index.js <url>` 或 `./index.sh "<url>"`。CLI 必须带子命令（如 `--get-interface`、`--get-project-token`、`--search` 等）。按 URL 获取接口仅通过模块 API：`fetchYApiInterfaceFromUrl(apiUrl)`。

### 使用方式

- 查询具体接口信息时，须**先** `getProjectToken(projectId)` 或 `--get-project-token` 获取项目 token，**再**用该 token 调用 `getInterface(apiId, token, projectId)` 或 `--get-interface`。
- 完整子命令见 `./scripts/sh/index.sh --help`，与 Node 模块能力一致。

## [1.0.0] 2026/02/09

### Feature

- 通过 `.yapi` 配置 `projec_id` 和 对应的 `token`
- 支持传入yapi接口地址获取接口信息
- 支持 `sh` 脚本和 `node` 脚本

