# yapi-fetch

从 YApi 获取接口定义并输出结构化 JSON，支持 Node 与 Shell 两种运行方式，并提供完整 YApi 开放 API 查询能力。在使用时，prompt中包含 yapi ，更容易让 Agent 调用到该 skill。

## 使用须知

使用前先修改代码里的 

- `YAPI_BASE_URL`: yapi域名
- `YAPI_LOGIN_URL`: yapi登录链接


## 功能

- **CLI（推荐 Shell）**：通过子命令查询（get-interface、list-menu、search 等），**优先使用** `scripts/sh/index.sh`，仅需 curl、python3
- **Node 模块**：在工程内需要程序化调用时，从 `scripts/node/index.js` 导入（接口详情、项目 token、列表、分类、搜索等）。

## 配置

### 2.0 配置格式（必读）

**本次为较大改动**，`.yapi` 已改为「根地址 + Cookie 认证」，请重新配置 `assets/.yapi`：

| 旧格式（1.x） | 新格式（2.0） |
|:---|:---|
| `项目ID=token` 或 `*=default_token` | `_yapi_token`、`_yapi_uid` |
| 需预配置每个项目 token | 通过 Cookie 动态获取项目 token |

在 **`assets/.yapi`** 中配置：

```ini
_yapi_token=xxx
_yapi_uid=12329
```

| 配置项 | 必须 | 说明 |
|:---|:---|:---|
| _yapi_token | 是 | 登录 token，用于 Cookie 认证（getProjectToken 等需登录） |
| _yapi_uid | 是 | 用户 id，与 _yapi_token 配合使用 |

**获取 _yapi_token / _yapi_uid**：登录 YApi → 开发者工具 → Application → Cookies，复制 `_yapi_token`、`_yapi_uid` 的 Value。

## 使用方式

### 1. Shell CLI（推荐：无 Node，仅需 curl + python3）

终端或 Agent 执行子命令时**优先使用** Shell。须带子命令：

```bash
./scripts/sh/index.sh --help
./scripts/sh/index.sh --get-interface-url <projectId> <interfaceId>
./scripts/sh/index.sh --get-project-token <projectId>
./scripts/sh/index.sh --search <keyword>
./scripts/sh/index.sh --list-interfaces <projectId> [page] [limit]
./scripts/sh/index.sh --list-menu <projectId>
./scripts/sh/index.sh --get-cat-menu <projectId>
./scripts/sh/index.sh --list-cat <catid> <projectId> [page] [limit]
./scripts/sh/index.sh --get-env <projectId>
./scripts/sh/index.sh --get-interface <apiId> <projectId>
./scripts/sh/index.sh --fetch-from-url <apiUrl>
./scripts/sh/index.sh --get-project <projectId>
./scripts/sh/index.sh --list-projects <groupId>
./scripts/sh/index.sh --get-member-list <projectId>
./scripts/sh/index.sh --get-custom-field <customKey> <customValue> [projectId]
```

### 2. Node 模块（仅在工程内 import 时使用）

**按子命令等价能力**（getInterface、getProjectToken、listMenu 等）：

```js
import {
  getInterface,
  getProjectToken,
  listMenu,
  search,
  getInterfaceUrl
} from './scripts/node/index.js'

const token = await getProjectToken('1374')
const detail = await getInterface('288244', token, '1374')
const menu = await listMenu('1374', token)
const docUrl = getInterfaceUrl('1374', '288244')
const result = await search('shield')
```

**按 URL 获取接口**（Shell 用 `--fetch-from-url`，模块用 `fetchYApiInterfaceFromUrl`）：

```js
import { fetchYApiInterfaceFromUrl } from './scripts/node/index.js'
const api = await fetchYApiInterfaceFromUrl('https://apidoc.xxx.com/project/123/interface/api/456')
```

部分接口支持可选 `cfg?: { baseUrl?, uid? }`，用于覆盖默认 base_url（默认已写死为 `https://apidoc.xxx.com`）。

## URL 格式

`https://apidoc.xxx.com/project/{projectId}/interface/api/{apiId}`

## 输出结构（fetchYApiInterfaceFromUrl / get-interface 等）

```json
{
  "apiUrl": "https://...",
  "title": "接口标题",
  "path": "/api/xxx",
  "method": "GET",
  "requestQuery": [...],
  "requestBody": { "type": "object", "properties": {...} },
  "responseBody": { "type": "object", "properties": {...} }
}
```

`requestBody` / `responseBody` 为 JSON Schema 或 `null`。

## 导出 API（scripts/node/index.js）

| 分类 | 函数 | 说明 |
|:---|:---|:---|
| 配置 | `loadYApiConfig()` | 加载 assets/.yapi |
| | `YAPI_CONFIG_PATH` | 配置文件路径 |
| 请求 | `createRequestOptions(opts)` | 创建请求选项（baseUrl, token, uid） |
| 工具 | `getInterfaceUrl(projectId, interfaceId, baseUrl?)` | 推理文档页 URL |
| 接口 | `getInterface(id, token, projectId?, cfg?)` | 获取接口详情 |
| | `listInterfaces` / `listInterfacesByCat` / `listMenu` / `getCatMenu` / `getCustomField` | 列表与分类 |
| 项目 | `getProject` / `listProjects` / `getMemberList` / `getEnv` | 项目与环境 |
| | `getProjectToken(projectId, cfg?)` / `search(q, cfg?)` | 项目 token、模糊搜索 |
| URL→JSON（仅模块） | `fetchYApiInterfaceFromUrl(apiUrl)` | 从 YApi URL 获取并转为 ApiInterface |

更多 YApi 开放 API 说明见 `references/API.md`。

## 目录结构

```
yapi-fetch/
├── README.md
├── SKILL.md
├── references/
│   └── API.md           # YApi 开放 API 文档
├── assets/
│   └── .yapi            # 配置文件
└── scripts/
    ├── node/            # Node/TS 模块（构建产物为 index.js、cmd.js）
    │   ├── index.ts     # 模块入口（仅导出 API）
    │   ├── cmd.ts       # CLI 入口（子命令，依赖 index，仅用于测试模块）
    │   ├── fetch.ts     # URL→JSON
    │   ├── config.ts    # 配置加载
    │   ├── client.ts    # HTTP 客户端
    │   ├── interface.ts # 接口 API
    │   ├── project.ts   # 项目 API
    │   └── types.ts     # 类型定义
    └── sh/
        └── index.sh     # Shell CLI，子命令与 node 能力一致
```

## 前置条件

| 方式 | 依赖 |
|:---|:---|
| scripts/sh/index.sh（推荐） | curl、python3（macOS 自带，无需 Node） |
| scripts/node/index.js | Node.js（仅模块调用时需要） |
