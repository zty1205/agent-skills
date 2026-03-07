---
name: yapi-fetch
description: YApi 开放 API 查询。优先使用 Shell 脚本执行子命令；Node 可作为外部模块在代码中调用。配置文件为本 skill 同目录下 assets/.yapi；API 文档见 references/API.md。
---

# yapi-fetch

从 YApi 获取接口定义，**无需打开浏览器**。请在终端执行脚本，不要使用 browser 相关工具。

**使用约定**：
- **终端 / Agent 执行子命令时，优先使用 Shell 脚本**（`scripts/sh/index.sh`），仅需 curl、python3，无需 Node。
- **仅在需要在 Node/TS 工程内程序化调用时**，再使用 Node 模块（`scripts/node/index.js`）的 API。
- 同一操作只选一种方式（只跑 sh 或只调模块）。若已返回 406（无权限）、40011（token 过期）等错误，**勿用另一种方式重试**，应按提示更新 `assets/.yapi` 或申请权限后，用同一种方式重试。

**注意**：查具体接口时须**先获取项目 token**（`--get-project-token` 或 `getProjectToken(projectId)`），再**用该 token 查接口**（`--get-interface` 或 `getInterface(...)`）。

## When to Use

- 需要从 YApi 获取接口详情、列表、分类树、项目信息
- 需要根据项目 ID、接口 ID 推理文档页 URL
- 需要模糊搜索项目/分组/接口

## 根目录与路径

**yapi-fetch 根目录**：含 `assets/`、`scripts/`、`SKILL.md` 的 本 skill 所在目录（如 `～/.cursor/yapi-fetch` 或 `~/.codeium/winsurf/yapi-fetch` 等等）。以下路径均相对该根目录。

| 用途       | 路径                     |
|------------|--------------------------|
| 配置文件   | `assets/.yapi`           |
| Shell CLI（优先） | `scripts/sh/index.sh`   |
| Node 模块  | `scripts/node/index.js`  |

执行 Shell 前请先 `cd` 到 yapi-fetch 根目录。

## Shell 命令列表

在 yapi-fetch 根目录下执行：`bash ./scripts/sh/index.sh <子命令> ...`

| 子命令 | 参数 | 说明 |
|--------|------|------|
| `--get-interface-url` | `<projectId> <interfaceId>` | 根据项目 ID、接口 ID 拼出 YApi 文档页 URL（不发请求） |
| `--get-project-token` | `<projectId>` | 获取项目 token 字符串（后续查接口需用） |
| `--search` | `<keyword>` | 模糊搜索项目 / 分组 / 接口 |
| `--list-interfaces` | `<projectId> [page] [limit]` | 按项目分页拉取接口列表 |
| `--list-menu` | `<projectId>` | 获取项目分类树（含接口） |
| `--get-cat-menu` | `<projectId>` | 获取项目分类列表（不含接口） |
| `--list-cat` | `<catid> <projectId> [page] [limit]` | 按分类 ID 分页拉取该分类下接口列表 |
| `--get-env` | `<projectId>` | 获取项目环境变量列表 |
| `--get-interface` | `<apiId> <projectId>` | 获取单个接口详情（原始 YApi 格式） |
| `--fetch-from-url` | `<apiUrl>` | 从 YApi 文档 URL 拉取并转为 ApiInterface |
| `--get-project` | `<projectId>` | 获取项目信息（内部先取项目 token） |
| `--list-projects` | `<groupId>` | 获取项目列表（需 group_id，依赖 Cookie） |
| `--get-member-list` | `<projectId>` | 获取项目成员列表 |
| `--get-custom-field` | `<customKey> <customValue> [projectId]` | 按自定义字段查询接口（projectId 可选，用于传 token） |

查看帮助：`bash ./scripts/sh/index.sh --help`

## Shell 与 Node 能力对照

| 能力 | Shell 子命令 | Node 模块 | 说明 |
|------|--------------|-----------|------|
| 拼文档页 URL | `--get-interface-url` | `getInterfaceUrl()` | 一致；Sh 输出纯 URL，Node CLI 输出 `{"url":"..."}` |
| 项目 token | `--get-project-token` | `getProjectToken()` | 一致；Sh 输出纯 token 字符串，Node CLI 输出 `{"token":"..."}` |
| 模糊搜索 | `--search` | `search()` | 一致，均输出 JSON |
| 接口列表/分类/环境/单接口/按 URL 拉取 | `--list-interfaces`、`--list-menu`、`--get-cat-menu`、`--list-cat`、`--get-env`、`--get-interface`、`--fetch-from-url` | 对应函数 | 子命令与模块一一对应，输出均为 JSON |
| 项目信息 | `--get-project` | `getProject()` | 一致；Sh 传 projectId 内部取 token |
| 项目列表 | `--list-projects` | `listProjects()` | 一致，均输出 JSON |
| 成员列表 | `--get-member-list` | `getMemberList()` | 一致，均输出 JSON |
| 自定义字段查询 | `--get-custom-field` | `getCustomField()` | 一致；Sh 可选 projectId 以传 token |

除两处输出格式差异（`--get-interface-url`、`--get-project-token`）外，同一子命令对应的数据内容一致。Node 模块支持可选 `cfg?: { baseUrl?, uid? }` 覆盖配置；Shell 的 base 写死为 `https://apidoc.xxx.com`。

## 模块导出列表

以下为 **Node 模块**导出，**仅当需要在工程内 import 时使用**；执行子命令请用 Shell。

从 `<yapi-fetch根>/scripts/node/index.js`（源码为 `scripts/node/index.ts`）导入。以下为各导出项的简要说明。

### 配置与工具

| 导出 | 说明 |
|------|------|
| `loadYApiConfig()` | 从 `assets/.yapi` 读取并返回 `{ baseUrl, token, uid }` |
| `createRequestOptions(config)` | 根据 baseUrl/token/uid 生成请求选项（含 Cookie） |
| `getInterfaceUrl(projectId, interfaceId, baseUrl?)` | 根据项目 ID、接口 ID 拼出文档页 URL，不请求接口 |

### 接口相关

| 导出 | 说明 |
|------|------|
| `getInterface(id, token, projectId?, cfg?)` | 获取单个接口详情（原始 YApi 格式） |
| `listInterfaces(projectId, token, page?, limit?, cfg?)` | 按项目分页获取接口列表（默认 page=1、limit=100） |
| `listInterfacesByCat(catid, token, page?, limit?, cfg?)` | 按分类分页获取接口列表（默认 page=1、limit=100） |
| `listMenu(projectId, token, cfg?)` | 获取项目分类树（含接口） |
| `getCatMenu(projectId, token, cfg?)` | 获取项目分类列表（不含接口） |
| `getCustomField(customKey, customValue, token?, cfg?)` | 按自定义字段查询接口 |

### 项目相关

| 导出 | 说明 |
|------|------|
| `getProject(token, cfg?)` | 获取项目信息 |
| `listProjects(groupId, cfg?)` | 获取项目列表（需 group_id） |
| `getMemberList(projectId, cfg?)` | 获取项目成员列表 |
| `getEnv(projectId, token, cfg?)` | 获取项目环境变量 |
| `getProjectToken(projectId, cfg?)` | 获取项目 token 字符串（Cookie 认证） |
| `search(q, cfg?)` | 模糊搜索项目 / 分组 / 接口 |

### 按 URL 获取（仅模块）

| 导出 | 说明 |
|------|------|
| `fetchYApiInterfaceFromUrl(apiUrl)` | 从 YApi 文档 URL 解析 projectId/apiId，拉取接口并转为统一 `ApiInterface` 结构 |

### 类型

`YApiResponse`、`YApiInterfaceDetail`、`YApiInterfaceListItem`、`YApiCategory`、`YApiProject`、`YApiEnv`、`YApiReqQueryItem`、`ApiInterface`、`SearchResult`、`YApiSkillsConfig`、`RequestOptions` 等，详见 `references/API.md`。

## 配置

在 **`assets/.yapi`** 中配置 `_yapi_token`、`_yapi_uid`。获取方式：登录 YApi → 开发者工具 → Application → Cookies。详见 README。

## URL 格式

`https://yapi.xxx.com/project/{projectId}/interface/api/{apiId}`

## 输出结构（fetchYApiInterfaceFromUrl / get-interface）

```json
{
  "apiUrl": "https://...",
  "title": "接口标题",
  "path": "/api/xxx",
  "method": "GET",
  "requestQuery": [...],
  "requestBody": {...},
  "responseBody": {...}
}
```

## 前置条件

- **Shell（推荐）**：curl、python3，无需 Node
- **Node 模块**：需 Node 环境，仅在代码中 import 时使用
