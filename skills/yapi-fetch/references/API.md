# YApi 开放 API 文档

本文档以 [YApi 开放接口官方文档](https://hellosean1025.github.io/yapi/openapi-doc.html) 为基准校准，并补充 YMFE/yapi 服务端实现中的接口。采用表格化结构便于 Agent 解析。

## 文档页 URL 规则

已知**项目 ID** 和**接口 ID** 时，YApi 文档页地址为：

```
{base_url}/project/{项目id}/interface/api/{接口id}
```

示例：`https://apidoc.xxx.com/project/1374/interface/api/288244`

---

## 认证说明

- **Cookie 认证**（需登录时）：在 Cookies 中添加 `_yapi_token`（登录 token）和 `_yapi_uid`（用户 id）。

## 请求规范

- **POST 且 Body 为 JSON**：`Content-Type: application/json`（新增/更新接口等）
- **POST 且 Body 为 form**：`Content-Type: application/x-www-form-urlencoded`（如 add_cat、import_data）
- **部分 GET 接口**：官方文档要求 `Content-Type: application/json`，如 interface/get、interface/list、list_menu（部分部署会校验）

---

## 一、接口（Interface）查询

### 1. 获取接口详情

- **Path**: `/api/interface/get`
- **Method**: GET
- **接口描述**: 根据接口 ID 获取单条接口的完整信息（路径、方法、请求/响应体等）
- **请求参数**:
  - **Headers**: `Content-Type: application/json`（官方文档要求）
  - **Query**:
  | 参数名称   | 是否必须 | 示例 | 备注                             |
  | :--------- | :------- | :--- | :------------------------------- |
  | id         | 是       |      | 接口 ID                          |
  | token      | 是       |      | 项目 token（开放接口必填）       |
  | project_id | 否       |      | 可选，部分部署校验时会用         |
- **返回数据**:
  | 名称                    | 类型      | 是否必须 | 默认值 | 备注                                                                 |
  | :---------------------- | :-------- | :------- | :----- | :------------------------------------------------------------------- |
  | errcode                 | number    | 非必须   |        |                                                                     |
  | errmsg                  | string    | 非必须   |        |                                                                     |
  | data                    | object    | 非必须   |        |                                                                     |
  | data._id                | number    | 非必须   |        | 接口 id                                                              |
  | data.project_id         | number    | 非必须   |        | 项目 id                                                              |
  | data.catid              | number    | 非必须   |        | 分类 id                                                              |
  | data.title              | string    | 非必须   |        | 接口标题                                                            |
  | data.path               | string    | 非必须   |        | 请求路径                                                            |
  | data.method             | string    | 非必须   |        | 请求 method                                                         |
  | data.req_body_type      | string    | 非必须   |        | 枚举: `raw`，`form`，`json`                                         |
  | data.res_body           | string    | 非必须   |        | 返回数据                                                            |
  | data.res_body_type      | string    | 非必须   |        | 枚举: `json`，`raw`                                                 |
  | data.req_body_form       | object [] | 非必须   |        | 请求 form 参数                                                      |
  | data.req_params         | object [] | 非必须   |        | 路径参数                                                            |
  | data.req_headers        | object [] | 非必须   |        | 请求头                                                              |
  | data.req_query          | object [] | 非必须   |        | Query 参数                                                          |
  | data.res_body_is_json_schema | boolean | 必须     | false  | 返回数据是否为 json-schema                                          |

### 2. 接口列表（按项目）

- **Path**: `/api/interface/list`
- **Method**: GET
- **接口描述**: 分页获取项目下所有接口列表
- **请求参数**:
  - **Headers**: `Content-Type: application/json`（官方文档要求）
  - **Query**:
  | 参数名称   | 是否必须 | 示例 | 备注                                                                 |
  | :--------- | :------- | :--- | :------------------------------------------------------------------- |
  | project_id | 是       |      | 项目 ID                                                              |
  | token      | 是       |      | 项目 token                                                           |
  | page       | 是       | 1    | 当前页数                                                             |
  | limit      | 是       | 10   | 每页数量，可设较大数字如 1000 取消分页                               |
- **返回数据**: `{ errcode: 0, errmsg: "成功！", data: [ { _id, project_id, catid, title, path, method, uid, add_time, up_time, status, edit_uid }, ... ] }`（data 为接口对象数组）

### 3. 按分类获取接口列表

- **Path**: `/api/interface/list_cat`
- **Method**: GET
- **接口描述**: 按分类 ID 分页获取该分类下的接口列表
- **请求参数 (Query)**:
  | 参数名称 | 是否必须 | 示例 | 备注                                                                 |
  | :------- | :------- | :--- | :------------------------------------------------------------------- |
  | token    | 是       |      | 项目 token                                                           |
  | catid    | 是       |      | 分类 id                                                              |
  | page     | 否       | 1    | 当前页                                                               |
  | limit    | 否       | 10   | 每页数量，可设较大数字如 1000 取消分页                               |
- **返回数据**: `{ errcode: 0, data: { count?, total?, list: [...] } }`（结构视部署而定）

### 4. 获取分类树（含接口）

- **Path**: `/api/interface/list_menu`
- **Method**: GET
- **接口描述**: 获取项目下「分类 + 各分类下接口」的树形结构，用于侧栏菜单等
- **请求参数**:
  - **Headers**: `Content-Type: application/json`（官方文档要求）
  - **Query**:
  | 参数名称   | 是否必须 | 示例 | 备注       |
  | :--------- | :------- | :--- | :--------- |
  | project_id | 是       |      | 项目 ID    |
  | token      | 是       |      | 项目 token |
- **返回数据**: `{ errcode: 0, errmsg: "成功！", data: [ { _id, name, project_id, desc, list: [接口对象...] }, ... ] }`（data 为分类数组，每项含 list 子接口）

### 5. 获取分类列表

- **Path**: `/api/interface/getCatMenu`
- **Method**: GET
- **接口描述**: 仅获取项目下的接口分类列表，不含接口
- **请求参数 (Query)**:
  | 参数名称   | 是否必须 | 示例 | 备注       |
  | :--------- | :------- | :--- | :--------- |
  | project_id | 是       |      | 项目 ID    |
  | token      | 是       |      | 项目 token |
- **返回数据**: `{ errcode: 0, data: [ { _id, name, desc, ... }, ... ] }`

### 6. 按自定义字段查询接口

> 此接口来自 YMFE/yapi 服务端实现，非官方开放接口文档所载。

- **Path**: `/api/interface/get_custom_field`
- **Method**: GET
- **接口描述**: 按自定义接口字段（如 app_code）查询匹配的接口，仅支持一个 Query 参数
- **请求参数 (Query)**:
  | 参数名称 | 是否必须 | 示例 | 备注                     |
  | :------- | :------- | :--- | :----------------------- |
  | [自定义键] | 视场景   | 111  | 如 app_code=111          |
  | token    | 视部署   |      | 若为开放接口则必填        |
- **返回数据**: `{ errcode: 0, data: [ { project_name, project_id, list: [接口...] }, ... ] }`

---

## 二、接口（Interface）写操作

### 1. 新增接口分类

- **Path**: `/api/interface/add_cat`
- **Method**: POST
- **接口描述**: 新增接口分类
- **请求参数**:
  - **Headers**: `Content-Type: application/x-www-form-urlencoded`
  - **Body**:
    | 参数名称   | 参数类型 | 是否必须 | 示例 | 备注       |
    | :--------- | :------- | :------- | :--- | :--------- |
    | desc       | text     | 否       |      | 分类描述   |
    | name       | text     | 是       |      | 分类名称   |
    | project_id | text     | 是       |      | 项目 ID    |
    | token      | text     | 是       |      | 项目 token |

### 2. 新增接口

- **Path**: `/api/interface/add`
- **Method**: POST
- **接口描述**: 新增接口
- **请求参数**:
  - **Headers**: `Content-Type: application/json`
  - **Body**（JSON）:
  | 参数名称       | 类型     | 是否必须 | 备注                                        |
  | :------------- | :------- | :------- | :------------------------------------------ |
  | token          | string   | 是       | 项目 token                                  |
  | title          | string   | 是       | 接口标题                                    |
  | path           | string   | 是       | 请求路径                                    |
  | method         | string   | 是       | GET/POST 等                                 |
  | catid          | string   | 是       | 分类 id                                     |
  | desc           | string   | 否       | 接口描述                                    |
  | status         | string   | 否       | 如 undone                                   |
  | res_body_type  | string   | 否       | json / raw                                  |
  | res_body       | string   | 否       | 返回示例（JSON 字符串）                     |
  | req_query      | array    | 否       | Query 参数列表                              |
  | req_headers    | array    | 否       | 请求头列表                                  |
  | req_body_form  | array    | 否       | Form 参数列表                               |
  | req_params     | array    | 否       | 路径参数列表                                |
  | switch_notice  | boolean  | 否       |                                             |
  | message        | string   | 否       |                                             |
- **返回数据**: `{ errcode: 0, errmsg: "成功！", data: { ok, nModified, n } }`

### 3. 新增或更新接口

- **Path**: `/api/interface/save`
- **Method**: POST
- **接口描述**: 新增或更新接口，传 id 则为更新，否则为新增
- **请求参数**:
  - **Headers**: `Content-Type: application/json`
  - **Body**：与 add 相同，**更新时需传 id**（接口 id）
- **返回数据**: `{ errcode: 0, errmsg: "成功！", data: { ok, nModified, n } }`

### 4. 更新接口

- **Path**: `/api/interface/up`
- **Method**: POST
- **接口描述**: 更新已有接口
- **请求参数**:
  - **Headers**: `Content-Type: application/json`
  - **Body**：与 add 相同，**必须传 id**（接口 id）
- **返回数据**: `{ errcode: 0, errmsg: "成功！", data: { ok, nModified, n } }`

---

## 三、项目（Project）查询

> 仅「获取项目信息」在官方开放接口文档中；其余接口来自 YMFE/yapi 服务端实现。

### 1. 获取项目信息

- **Path**: `/api/project/get`
- **Method**: GET
- **接口描述**: 获取项目基本信息（含分类、环境等）
- **请求参数 (Query)**:
  | 参数名称 | 是否必须 | 示例      | 备注       |
  | :------- | :------- | :-------- | :--------- |
  | token    | 是       | 项目token | 开放接口必填 |
- **返回数据**: `{ errcode: 0, data: { _id, name, basepath, env, cat, ... } }`

### 2. 获取项目列表

- **Path**: `/api/project/list`
- **Method**: GET
- **接口描述**: 获取某分组下的项目列表（依赖登录或权限，通常不用于纯 token 开放场景）
- **请求参数 (Query)**:
  | 参数名称 | 是否必须 | 示例 | 备注     |
  | :------- | :------- | :--- | :------- |
  | group_id | 是       |      | 分组 ID  |
- **返回数据**: `{ errcode: 0, data: { list: [...] } }`

### 3. 获取项目成员列表

- **Path**: `/api/project/get_member_list`
- **Method**: GET
- **接口描述**: 获取项目成员列表
- **请求参数 (Query)**:
  | 参数名称 | 是否必须 | 示例 | 备注     |
  | :------- | :------- | :--- | :------- |
  | id       | 是       |      | 项目 ID  |
- **返回数据**: `{ errcode: 0, data: [成员列表] }`

### 4. 获取项目环境变量

- **Path**: `/api/project/get_env`
- **Method**: GET
- **接口描述**: 获取项目配置的环境（如 local、test、prod）及域名等
- **请求参数 (Query)**:
  | 参数名称   | 是否必须 | 示例 | 备注       |
  | :--------- | :------- | :--- | :--------- |
  | project_id | 是       |      | 项目 ID    |
  | token      | 是       |      | 项目 token |
- **返回数据**: `{ errcode: 0, data: [ { name, domain, header?, ... }, ... ] }`

### 5. 获取项目 Token

- **Path**: `/api/project/token`
- **Method**: GET
- **接口描述**: 获取项目访问 token（需项目权限，一般用于登录后生成/查看 token）
- **请求参数 (Query)**:
  | 参数名称   | 是否必须 | 示例 | 备注     |
  | :--------- | :------- | :--- | :------- |
  | project_id | 是       |      | 项目 ID  |
- **返回数据**: `{ errcode: 0, data: { token: "..." } }` 或 `data` 直接为 token 字符串（视部署而定）

### 6. 模糊搜索（项目 / 分组 / 接口）

- **Path**: `/api/project/search`
- **Method**: GET
- **接口描述**: 按关键词模糊搜索项目名、分组名、接口名
- **请求参数 (Query)**:
  | 参数名称 | 是否必须 | 示例 | 备注   |
  | :------- | :------- | :--- | :----- |
  | q        | 是       |      | 关键词 |
- **返回数据**: `{ errcode: 0, data: { project: [...], group: [...], interface: [...] } }`

---

## 四、数据导入

### 1. 服务端数据导入

- **Path**: `/api/open/import_data`
- **Method**: POST
- **接口描述**: 从 Swagger 等来源导入接口数据到 YApi
- **请求参数**:
  - **Headers**: `Content-Type: application/x-www-form-urlencoded`
  - **Body**:
    | 参数名称 | 参数类型 | 是否必须 | 示例       | 备注                                                                 |
    | :------- | :------- | :------- | :--------- | :------------------------------------------------------------------- |
    | type     | text     | 是       | swagger    | 导入方式                                                             |
    | json     | text     | 否       | `{"a": 1}` | json 数据，类型为序列化后的字符串，请勿传递 object                   |
    | merge    | text     | 是       | normal     | 数据同步方式：`normal` 普通，`good` 智能合并，`merge` 完全覆盖       |
    | token    | text     | 是       |            | 项目 token                                                           |
    | url      | text     | 否       |            | 导入数据 url，若存在该参数，则通过 url 方式获取数据                  |

---

## 通用响应格式

- **成功**: `{ errcode: 0, errmsg: "ok", data: ... }`（部分接口返回 errmsg: "成功！"）
- **失败**: `{ errcode: 非0, errmsg: "错误说明", data: null }`

常见错误码：`400` 参数错误，`406` 无权限，`407` 项目不存在等。

---

## 参考链接

- [YApi 开放接口 API 文档](https://hellosean1025.github.io/yapi/openapi-doc.html)
- [YMFE/yapi 仓库](https://github.com/YMFE/yapi)
