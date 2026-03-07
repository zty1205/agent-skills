#!/usr/bin/env bash
#
# yapi-fetch: 与 scripts/node/index.ts 能力一致，无需 Node 环境
# 从 ../../assets/.yapi 读取 _yapi_token、_yapi_uid
# 依赖: curl, python3
#
# 用法: 见 usage 输出

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
YAPI_FILE="$SCRIPT_DIR/../../assets/.yapi"
# YApi 根地址（写死，不作为配置项）
YAPI_BASE_URL="https://apidoc.xxx.com"
# Token 过期时打开的登录页（与 Node 端一致）
YAPI_LOGIN_URL="https://signin.xxx.com/login?service=https%3A%2F%2Fsignin.xxx.com%2Foauth2%2FcallbackAuthorize%3Fclient_id%3D100523%26redirect_uri%3Dhttps%253A%252F%252Fapidoc.xxx.com%252Fapi%252Fuser%252Flogin_by_token%26sso_region%3Dcn%26state%3Dpulseline"

usage() {
  cat <<'USAGE'
用法（须带子命令）:
  $0 --get-interface-url <projectId> <interfaceId>
  $0 --get-project-token <projectId>
  $0 --search <keyword>
  $0 --list-interfaces <projectId> [page] [limit]
  $0 --list-menu <projectId>
  $0 --get-cat-menu <projectId>
  $0 --list-cat <catid> <projectId> [page] [limit]
  $0 --get-env <projectId>
  $0 --get-interface <apiId> <projectId>
  $0 --fetch-from-url <apiUrl>              从 YApi 文档 URL 拉取并转为 ApiInterface
  $0 --get-project <projectId>            获取项目信息（按项目 token）
  $0 --list-projects <groupId>            获取项目列表（需 group_id，依赖 Cookie）
  $0 --get-member-list <projectId>        获取项目成员列表
  $0 --get-custom-field <customKey> <customValue> [projectId]  按自定义字段查询接口（projectId 可选，用于传 token）

base_url 已写死；配置从 assets/.yapi 读取: _yapi_token, _yapi_uid
USAGE
  exit 1
}

# 从 assets/.yapi 读取 _yapi_token、_yapi_uid（base_url 使用写死的 YAPI_BASE_URL）
get_config_from_yapi() {
  [[ ! -f "$YAPI_FILE" ]] && return 1
  local token="" uid=""
  while IFS='=' read -r key value || [[ -n "${key:-}" ]]; do
    key=$(echo "$key" | tr -d ' ')
    value=$(echo "$value" | tr -d ' ')
    [[ -z "$key" || "$key" =~ ^# ]] && continue
    case "$key" in
      _yapi_token) token="$value" ;;
      _yapi_uid) uid="$value" ;;
    esac
  done < "$YAPI_FILE"
  echo "${YAPI_BASE_URL}|${token}|${uid}"
}

# 获取项目 token（需 Cookie），仅输出 token 字符串
get_project_token() {
  local base_url="$1" project_id="$2" yapi_token="$3" yapi_uid="$4"
  local cookie="_yapi_token=${yapi_token}"
  [[ -n "$yapi_uid" ]] && cookie="${cookie}; _yapi_uid=${yapi_uid}"
  local url="${base_url}/api/project/token?project_id=${project_id}"
  local raw
  raw=$(curl -sS -H "Content-Type: application/json" -H "Cookie: ${cookie}" "$url" 2>/dev/null || true)
  [[ -z "$raw" ]] && return 1
  python3 -c "
import sys, json
try:
    r = json.loads(sys.argv[1])
    if r.get('errcode') != 0:
        sys.exit(1)
    d = r.get('data')
    if d is None:
        sys.exit(1)
    if isinstance(d, str):
        print(d)
    elif isinstance(d, dict):
        print((d.get('token') or '').strip() or '')
    else:
        print('')
except Exception:
    sys.exit(1)
" "$raw" 2>/dev/null
}

# 通用 YApi GET 请求，输出原始 JSON
# $1=base_url $2=path $3=query_string $4=是否需要 Cookie（空则不需要）
yapi_get() {
  local base="$1" path="$2" query="$3" use_cookie="${4:-}"
  local url="${base}${path}${query:+"?${query}"}"
  local cookie=""
  if [[ -n "$use_cookie" ]]; then
    local cfg
    cfg=$(get_config_from_yapi) || true
    [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; return 1; }
    local tok uid
    tok=$(echo "$cfg" | cut -d'|' -f2)
    uid=$(echo "$cfg" | cut -d'|' -f3)
    cookie="_yapi_token=${tok}"
    [[ -n "$uid" ]] && cookie="${cookie}; _yapi_uid=${uid}"
  fi
  if [[ -n "$cookie" ]]; then
    curl -sS -H "Content-Type: application/json" -H "Cookie: ${cookie}" "$url" 2>/dev/null || true
  else
    curl -sS -H "Content-Type: application/json" "$url" 2>/dev/null || true
  fi
}

# 40011: token 已过期时尝试打开 .yapi 配置，优雅降级 cursor -> code -> 系统默认
try_open_yapi_file() {
  [[ ! -f "$YAPI_FILE" ]] && return
  local os
  os=$(uname -s)
  # 优先用编辑器打开（与 Node 端一致）
  if command -v cursor >/dev/null 2>&1; then
    cursor "$YAPI_FILE" 2>/dev/null && return
  fi
  if command -v code >/dev/null 2>&1; then
    code "$YAPI_FILE" 2>/dev/null && return
  fi
  # 降级为系统默认打开方式
  case "$os" in
    Darwin) open "$YAPI_FILE" 2>/dev/null ;;
    MINGW*|MSYS*) start "$YAPI_FILE" 2>/dev/null ;;
    *) xdg-open "$YAPI_FILE" 2>/dev/null || true ;;
  esac
}

# 40011: 用默认浏览器打开指定 URL；未传则打开 YApi 登录页
try_open_login_url() {
  local url="${1:-$YAPI_LOGIN_URL}"
  case "$(uname -s)" in
    Darwin) open "$url" 2>/dev/null ;;
    MINGW*|MSYS*) start "$url" 2>/dev/null ;;
    *) xdg-open "$url" 2>/dev/null || true ;;
  esac
}

# 校验 YApi 响应 errcode，失败时退出；40011 打开配置与登录页，406 可打开传入的 url（无权限时）
# $1=原始响应 $2=可选，无权限(406)时打开的 URL
check_yapi_response() {
  local raw="$1" url_on_406="${2:-}"
  [[ -z "$raw" ]] && { echo "❌ 请求失败或返回为空" >&2; exit 1; }
  local tmp_out tmperr errcode
  tmp_out=$(mktemp) tmperr=$(mktemp)
  trap 'rm -f "$tmp_out" "$tmperr"' RETURN
  if ! python3 -c "
import sys, json
try:
    r = json.loads(sys.argv[1])
    ec = r.get('errcode', -1)
    if ec != 0:
        print(ec, flush=True)
        print('❌ YApi:', r.get('errmsg', '未知错误'), file=sys.stderr)
        sys.exit(1)
except json.JSONDecodeError as e:
    print('❌ 返回非 JSON:', e, file=sys.stderr)
    sys.exit(1)
" "$raw" 1>"$tmp_out" 2>"$tmperr"; then
    cat "$tmperr" >&2
    if [[ -s "$tmp_out" ]]; then
      errcode=$(head -1 "$tmp_out")
      if [[ "$errcode" == "40011" ]]; then
        try_open_yapi_file
        try_open_login_url
        echo "Token 已过期，已尝试打开配置文件和登录页。请登录后更新 assets/.yapi 中的 _yapi_token 和 _yapi_uid 后重试。" >&2
      elif [[ "$errcode" == "406" ]] && [[ -n "$url_on_406" ]]; then
        try_open_login_url "$url_on_406"
        echo "无权限访问，已尝试打开相关页面。请在 YApi 中开通项目/接口的相应权限后重试。" >&2
      fi
    fi
    exit 1
  fi
}

# --- get-interface-url: 无请求，仅生成 URL ---
cmd_get_interface_url() {
  local base_url="$1" project_id="$2" interface_id="$3"
  echo "${base_url%/}/project/${project_id}/interface/api/${interface_id}"
}

# --- get-project-token ---
cmd_get_project_token() {
  local project_id="$1"
  local cfg base tok uid
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  tok=$(echo "$cfg" | cut -d'|' -f2)
  uid=$(echo "$cfg" | cut -d'|' -f3)
  local token
  token=$(get_project_token "$base" "$project_id" "$tok" "$uid") || true
  if [[ -z "$token" ]]; then
    try_open_yapi_file
    try_open_login_url
    echo "❌ 未获取到项目 token。" >&2
    echo "Token 已过期或无效，已尝试打开配置文件和登录页。请登录后更新 assets/.yapi 中的 _yapi_token 和 _yapi_uid 后重试。" >&2
    exit 1
  fi
  echo "$token"
}

# --- search（需 Cookie）---
# 关键词须 URL 编码，否则服务端可能返回空（与浏览器 q=%E5%8F%82%E6%95%B0%E9%9B%86 行为一致）
cmd_search() {
  local q="$1"
  [[ -z "$q" ]] && { echo "❌ 请提供搜索关键词" >&2; exit 1; }
  local encoded_q
  encoded_q=$(python3 -c "import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1]))" "$q")
  local cfg base
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  local raw
  raw=$(yapi_get "$base" "/api/project/search" "q=${encoded_q}" "cookie")
  check_yapi_response "$raw" || exit 1
  echo "$raw" | python3 -c "import sys,json; print(json.dumps(json.load(sys.stdin).get('data',{}), ensure_ascii=False, indent=2))"
}

# --- list-interfaces ---
cmd_list_interfaces() {
  local project_id="$1" page="${2:-1}" limit="${3:-100}"
  local cfg base tok uid token
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  tok=$(echo "$cfg" | cut -d'|' -f2)
  uid=$(echo "$cfg" | cut -d'|' -f3)
  token=$(get_project_token "$base" "$project_id" "$tok" "$uid") || true
  [[ -z "$token" ]] && { echo "❌ 未获取到项目 token" >&2; exit 1; }
  local raw
  raw=$(yapi_get "$base" "/api/interface/list" "project_id=${project_id}&token=${token}&page=${page}&limit=${limit}" "cookie")
  check_yapi_response "$raw" || exit 1
  echo "$raw" | python3 -c "import sys,json; print(json.dumps(json.load(sys.stdin).get('data',[]), ensure_ascii=False, indent=2))"
}

# --- list-menu ---
cmd_list_menu() {
  local project_id="$1"
  local cfg base tok uid token
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  tok=$(echo "$cfg" | cut -d'|' -f2)
  uid=$(echo "$cfg" | cut -d'|' -f3)
  token=$(get_project_token "$base" "$project_id" "$tok" "$uid") || true
  [[ -z "$token" ]] && { echo "❌ 未获取到项目 token" >&2; exit 1; }
  local raw
  raw=$(yapi_get "$base" "/api/interface/list_menu" "project_id=${project_id}&token=${token}" "cookie")
  check_yapi_response "$raw" || exit 1
  echo "$raw" | python3 -c "import sys,json; print(json.dumps(json.load(sys.stdin).get('data',[]), ensure_ascii=False, indent=2))"
}

# --- get-cat-menu ---
cmd_get_cat_menu() {
  local project_id="$1"
  local cfg base tok uid token
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  tok=$(echo "$cfg" | cut -d'|' -f2)
  uid=$(echo "$cfg" | cut -d'|' -f3)
  token=$(get_project_token "$base" "$project_id" "$tok" "$uid") || true
  [[ -z "$token" ]] && { echo "❌ 未获取到项目 token" >&2; exit 1; }
  local raw
  raw=$(yapi_get "$base" "/api/interface/getCatMenu" "project_id=${project_id}&token=${token}" "cookie")
  check_yapi_response "$raw" || exit 1
  echo "$raw" | python3 -c "import sys,json; print(json.dumps(json.load(sys.stdin).get('data',[]), ensure_ascii=False, indent=2))"
}

# --- list-cat ---
cmd_list_cat() {
  local catid="$1" project_id="$2" page="${3:-1}" limit="${4:-100}"
  local cfg base tok uid token
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  tok=$(echo "$cfg" | cut -d'|' -f2)
  uid=$(echo "$cfg" | cut -d'|' -f3)
  token=$(get_project_token "$base" "$project_id" "$tok" "$uid") || true
  [[ -z "$token" ]] && { echo "❌ 未获取到项目 token" >&2; exit 1; }
  local raw
  raw=$(yapi_get "$base" "/api/interface/list_cat" "token=${token}&catid=${catid}&page=${page}&limit=${limit}" "cookie")
  check_yapi_response "$raw" || exit 1
  echo "$raw" | python3 -c "
import sys,json
d=json.load(sys.stdin).get('data',{})
lst=d.get('list',d) if isinstance(d,dict) else d
print(json.dumps(lst if isinstance(lst,list) else d, ensure_ascii=False, indent=2))
"
}

# --- get-env ---
cmd_get_env() {
  local project_id="$1"
  local cfg base tok uid token
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  tok=$(echo "$cfg" | cut -d'|' -f2)
  uid=$(echo "$cfg" | cut -d'|' -f3)
  token=$(get_project_token "$base" "$project_id" "$tok" "$uid") || true
  [[ -z "$token" ]] && { echo "❌ 未获取到项目 token" >&2; exit 1; }
  local raw
  raw=$(yapi_get "$base" "/api/project/get_env" "project_id=${project_id}&token=${token}" "cookie")
  check_yapi_response "$raw" || exit 1
  echo "$raw" | python3 -c "import sys,json; print(json.dumps(json.load(sys.stdin).get('data',[]), ensure_ascii=False, indent=2))"
}

# --- get-project：获取项目信息（需项目 token，内部先取 token）---
cmd_get_project() {
  local project_id="$1"
  local cfg base tok uid token
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  tok=$(echo "$cfg" | cut -d'|' -f2)
  uid=$(echo "$cfg" | cut -d'|' -f3)
  token=$(get_project_token "$base" "$project_id" "$tok" "$uid") || true
  [[ -z "$token" ]] && { echo "❌ 未获取到项目 token" >&2; exit 1; }
  local raw
  raw=$(yapi_get "$base" "/api/project/get" "token=${token}" "cookie")
  check_yapi_response "$raw" || exit 1
  echo "$raw" | python3 -c "import sys,json; print(json.dumps(json.load(sys.stdin).get('data',{}), ensure_ascii=False, indent=2))"
}

# --- list-projects：获取项目列表（需 group_id，依赖 Cookie）---
cmd_list_projects() {
  local group_id="$1"
  [[ -z "$group_id" ]] && { echo "❌ 请提供 group_id" >&2; exit 1; }
  local cfg base
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  local raw
  raw=$(yapi_get "$base" "/api/project/list" "group_id=${group_id}" "cookie")
  check_yapi_response "$raw" || exit 1
  echo "$raw" | python3 -c "
import sys,json
r=json.load(sys.stdin)
d=r.get('data')
lst=d.get('list', d) if isinstance(d, dict) else (d if isinstance(d, list) else [])
print(json.dumps(lst, ensure_ascii=False, indent=2))
"
}

# --- get-member-list：获取项目成员列表 ---
cmd_get_member_list() {
  local project_id="$1"
  [[ -z "$project_id" ]] && { echo "❌ 请提供 projectId" >&2; exit 1; }
  local cfg base
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  local raw
  raw=$(yapi_get "$base" "/api/project/get_member_list" "id=${project_id}" "cookie")
  check_yapi_response "$raw" || exit 1
  echo "$raw" | python3 -c "
import sys,json
d=json.load(sys.stdin).get('data',[])
print(json.dumps(d if isinstance(d, list) else [], ensure_ascii=False, indent=2))
"
}

# --- get-custom-field：按自定义字段查询接口，可选 projectId 以传 token ---
cmd_get_custom_field() {
  local custom_key="$1" custom_value="$2" project_id="${3:-}"
  [[ -z "$custom_key" || -z "$custom_value" ]] && { echo "❌ 用法: $0 --get-custom-field <customKey> <customValue> [projectId]" >&2; exit 1; }
  local cfg base tok uid token query
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  query=$(python3 -c "import sys, urllib.parse; print(urllib.parse.urlencode({sys.argv[1]: sys.argv[2]}))" "$custom_key" "$custom_value" 2>/dev/null) || query="${custom_key}=${custom_value}"
  if [[ -n "$project_id" ]]; then
    tok=$(echo "$cfg" | cut -d'|' -f2)
    uid=$(echo "$cfg" | cut -d'|' -f3)
    token=$(get_project_token "$base" "$project_id" "$tok" "$uid") || true
    [[ -n "$token" ]] && query="${query}&token=${token}"
  fi
  local raw
  raw=$(yapi_get "$base" "/api/interface/get_custom_field" "$query" "cookie")
  check_yapi_response "$raw" || exit 1
  echo "$raw" | python3 -c "
import sys,json
d=json.load(sys.stdin).get('data',[])
print(json.dumps(d if isinstance(d, list) else [], ensure_ascii=False, indent=2))
"
}

# --- get-interface（原始 YApi 格式）---
cmd_get_interface() {
  local api_id="$1" project_id="$2"
  local cfg base tok uid token
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  tok=$(echo "$cfg" | cut -d'|' -f2)
  uid=$(echo "$cfg" | cut -d'|' -f3)
  token=$(get_project_token "$base" "$project_id" "$tok" "$uid") || true
  if [[ -z "$token" ]]; then
    try_open_yapi_file
    try_open_login_url "${base%/}/project/${project_id}/interface/api/${api_id}"
    echo "❌ 未获取到项目 token。" >&2
    echo "Token 已过期或无效，已尝试打开配置文件和登录页。请登录后更新 assets/.yapi 中的 _yapi_token 和 _yapi_uid 后重试。" >&2
    exit 1
  fi
  local raw doc_url
  doc_url="${base%/}/project/${project_id}/interface/api/${api_id}"
  raw=$(yapi_get "$base" "/api/interface/get" "id=${api_id}&token=${token}&project_id=${project_id}" "cookie")
  check_yapi_response "$raw" "$doc_url" || exit 1
  echo "$raw" | python3 -c "import sys,json; print(json.dumps(json.load(sys.stdin).get('data',{}), ensure_ascii=False, indent=2))"
}

# --- fetch-from-url: 从 YApi 文档 URL 拉取并转为 ApiInterface ---
# 解析 URL 得到 projectId、apiId；格式：https://yapi.xxx.com/project/123/interface/api/456
cmd_fetch_from_url() {
  local url="$1"
  [[ -z "$url" ]] && { echo "❌ 用法: $0 --fetch-from-url <apiUrl>" >&2; exit 1; }
  url="${url#"${url%%[![:space:]]*}"}"
  url="${url%"${url##*[![:space:]]}"}"
  [[ "$url" =~ ^https?:// ]] || url="https://${url}"
  local project_id="" api_id=""
  [[ "$url" =~ /project/([0-9]+) ]] && project_id="${BASH_REMATCH[1]}"
  [[ "$url" =~ /interface/api/([0-9]+) ]] && api_id="${BASH_REMATCH[1]}"
  if [[ -z "$project_id" || -z "$api_id" ]]; then
    echo "❌ 请输入正确的 YApi 地址，格式示例：" >&2
    echo "  https://yapi.xxx.com/project/123/interface/api/456" >&2
    exit 1
  fi
  local cfg base tok uid token raw
  cfg=$(get_config_from_yapi) || true
  [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
  base=$(echo "$cfg" | cut -d'|' -f1)
  tok=$(echo "$cfg" | cut -d'|' -f2)
  uid=$(echo "$cfg" | cut -d'|' -f3)
  token=$(get_project_token "$base" "$project_id" "$tok" "$uid") || true
  if [[ -z "$token" ]]; then
    try_open_yapi_file
    try_open_login_url "$url"
    echo "❌ 未获取到项目 token。请在 assets/.yapi 中配置 _yapi_token、_yapi_uid 后重试。" >&2
    exit 1
  fi
  raw=$(yapi_get "$base" "/api/interface/get" "id=${api_id}&token=${token}&project_id=${project_id}" "cookie")
  check_yapi_response "$raw" "$url" || exit 1
  echo "$raw" | python3 -c "
import sys, json
try:
    r = json.load(sys.stdin)
    d = r.get('data') or {}
    api_url = sys.argv[1]
    title = d.get('title') or ''
    path = d.get('path') or ''
    method = (d.get('method') or 'GET').upper()
    request_query = d.get('req_query') if isinstance(d.get('req_query'), list) else []
    req_body = d.get('req_body_other')
    try:
        request_body = json.loads(req_body) if isinstance(req_body, str) and req_body.strip() else None
    except Exception:
        request_body = None
    res_body_raw = d.get('res_body')
    response_body = None
    if res_body_raw and isinstance(res_body_raw, str):
        try:
            parsed = json.loads(res_body_raw)
            if isinstance(parsed, dict) and 'properties' in parsed and 'data' in parsed['properties']:
                response_body = parsed['properties']['data']
        except Exception:
            pass
    out = {
        'apiUrl': api_url,
        'title': title,
        'path': path,
        'method': method,
        'requestQuery': request_query,
        'requestBody': request_body,
        'responseBody': response_body
    }
    print(json.dumps(out, ensure_ascii=False, indent=2))
except Exception as e:
    print('转换 ApiInterface 失败:', str(e), file=sys.stderr)
    sys.exit(1)
" "$url"
}

# --- 入口 ---
[[ $# -lt 1 ]] && usage

case "$1" in
  --help|-h) usage ;;
  --get-interface-url)
    [[ $# -lt 3 ]] && { echo "用法: $0 --get-interface-url <projectId> <interfaceId>" >&2; exit 1; }
    cfg=$(get_config_from_yapi) || true
    [[ -z "$cfg" ]] && { echo "❌ 未找到配置" >&2; exit 1; }
    cmd_get_interface_url "$(echo "$cfg"|cut -d'|' -f1)" "$2" "$3"
    ;;
  --get-project-token)
    [[ $# -lt 2 ]] && { echo "用法: $0 --get-project-token <projectId>" >&2; exit 1; }
    cmd_get_project_token "$2"
    ;;
  --search)
    [[ $# -lt 2 ]] && { echo "用法: $0 --search <keyword>" >&2; exit 1; }
    cmd_search "$2"
    ;;
  --list-interfaces)
    [[ $# -lt 2 ]] && { echo "用法: $0 --list-interfaces <projectId> [page] [limit]" >&2; exit 1; }
    cmd_list_interfaces "$2" "${3:-1}" "${4:-100}"
    ;;
  --list-menu)
    [[ $# -lt 2 ]] && { echo "用法: $0 --list-menu <projectId>" >&2; exit 1; }
    cmd_list_menu "$2"
    ;;
  --get-cat-menu)
    [[ $# -lt 2 ]] && { echo "用法: $0 --get-cat-menu <projectId>" >&2; exit 1; }
    cmd_get_cat_menu "$2"
    ;;
  --list-cat)
    [[ $# -lt 3 ]] && { echo "用法: $0 --list-cat <catid> <projectId> [page] [limit]" >&2; exit 1; }
    cmd_list_cat "$2" "$3" "${4:-1}" "${5:-100}"
    ;;
  --get-env)
    [[ $# -lt 2 ]] && { echo "用法: $0 --get-env <projectId>" >&2; exit 1; }
    cmd_get_env "$2"
    ;;
  --get-interface)
    [[ $# -lt 3 ]] && { echo "用法: $0 --get-interface <apiId> <projectId>" >&2; exit 1; }
    cmd_get_interface "$2" "$3"
    ;;
  --fetch-from-url)
    [[ $# -lt 2 ]] && { echo "用法: $0 --fetch-from-url <apiUrl>" >&2; exit 1; }
    cmd_fetch_from_url "$2"
    ;;
  --get-project)
    [[ $# -lt 2 ]] && { echo "用法: $0 --get-project <projectId>" >&2; exit 1; }
    cmd_get_project "$2"
    ;;
  --list-projects)
    [[ $# -lt 2 ]] && { echo "用法: $0 --list-projects <groupId>" >&2; exit 1; }
    cmd_list_projects "$2"
    ;;
  --get-member-list)
    [[ $# -lt 2 ]] && { echo "用法: $0 --get-member-list <projectId>" >&2; exit 1; }
    cmd_get_member_list "$2"
    ;;
  --get-custom-field)
    [[ $# -lt 3 ]] && { echo "用法: $0 --get-custom-field <customKey> <customValue> [projectId]" >&2; exit 1; }
    cmd_get_custom_field "$2" "$3" "${4:-}"
    ;;
  *)
    echo "❌ 未知子命令: $1" >&2
    usage
    ;;
esac
