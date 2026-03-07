#!/usr/bin/env node
'use strict';

var fs = require('fs');
var path = require('path');
var https = require('https');
var http = require('http');
var child_process = require('child_process');

/** YApi 根地址（写死，不作为配置项） */
const YAPI_BASE_URL = 'https://apidoc.xxx.com';
/** .yapi 配置文件路径，供 token 过期时自动打开 */
const YAPI_CONFIG_PATH = path.resolve(__dirname, '../../assets/.yapi');
function parseYapiFile(filePath) {
    if (!fs.existsSync(filePath))
        return {};
    const content = fs.readFileSync(filePath, 'utf-8');
    const map = {};
    content.split('\n').forEach((line) => {
        const trimmed = line.trim();
        if (!trimmed || trimmed.startsWith('#'))
            return;
        const idx = trimmed.indexOf('=');
        if (idx <= 0)
            return;
        const key = trimmed.slice(0, idx).trim();
        const value = trimmed.slice(idx + 1).trim();
        if (key && value)
            map[key] = value;
    });
    return map;
}
/**
 * 从 assets/.yapi 加载配置
 * 仅支持：_yapi_token、_yapi_uid
 */
function loadYApiConfig() {
    const map = parseYapiFile(YAPI_CONFIG_PATH);
    const token = map['_yapi_token'] || '';
    const uid = map['_yapi_uid'] || undefined;
    return { baseUrl: YAPI_BASE_URL, token, uid };
}

const YAPI_LOGIN_URL = 'https://signin.xxx.com/login?service=https%3A%2F%2Fsignin.xxx.com%2Foauth2%2FcallbackAuthorize%3Fclient_id%3D100523%26redirect_uri%3Dhttps%253A%252F%252Fapidoc.xxx.com%252Fapi%252Fuser%252Flogin_by_token%26sso_region%3Dcn%26state%3Dpulseline';
/** 尝试用编辑器打开 .yapi 配置文件 */
function tryOpenYapiConfig() {
    const path = YAPI_CONFIG_PATH;
    if (!fs.existsSync(path))
        return;
    const openers = [
        { cmd: 'cursor', args: [path] },
        { cmd: 'code', args: [path] }
    ];
    if (process.platform === 'darwin') {
        openers.push({ cmd: 'open', args: [path] });
    }
    else if (process.platform === 'win32') {
        openers.push({ cmd: 'cmd', args: ['/c', 'start', '""', path] });
    }
    else {
        openers.push({ cmd: 'xdg-open', args: [path] });
    }
    for (const { cmd, args } of openers) {
        try {
            const child = child_process.spawn(cmd, args, { detached: true, stdio: 'ignore' });
            child.unref();
            return;
        }
        catch {
            continue;
        }
    }
}
/** 尝试用默认浏览器打开指定 URL；未传或为空时打开 YApi 登录页 */
function tryOpenLoginUrl(url) {
    const target = url != null && url !== '' ? url : YAPI_LOGIN_URL;
    const openers = [];
    if (process.platform === 'darwin') {
        openers.push({ cmd: 'open', args: [target] });
    }
    else if (process.platform === 'win32') {
        openers.push({ cmd: 'cmd', args: ['/c', 'start', '""', target] });
    }
    else {
        openers.push({ cmd: 'xdg-open', args: [target] });
    }
    for (const { cmd, args } of openers) {
        try {
            const child = child_process.spawn(cmd, args, { detached: true, stdio: 'ignore' });
            child.unref();
            return;
        }
        catch {
            continue;
        }
    }
}

// 40011: token 已过期； 406 无权限
const TOKEN_ERRCODES = new Set([40011]);
const PERMISSION_ERRCODES = new Set([406]);
function buildCookie(token, uid) {
    const parts = [`_yapi_token=${encodeURIComponent(token)}`];
    if (uid)
        parts.push(`_yapi_uid=${encodeURIComponent(uid)}`);
    return parts.join('; ');
}
function parseResponse(data) {
    try {
        return JSON.parse(data);
    }
    catch {
        throw new Error('YApi 返回非 JSON 格式');
    }
}
function request(url, opts) {
    return new Promise((resolve, reject) => {
        const u = new URL(url);
        const protocol = u.protocol === 'https:' ? https : http;
        const headers = {};
        if (opts.cookie)
            headers['Cookie'] = opts.cookie;
        if (opts.contentType)
            headers['Content-Type'] = opts.contentType;
        const req = protocol.request(url, {
            method: opts.method,
            headers: Object.keys(headers).length ? headers : undefined
        }, (res) => {
            let data = '';
            res.on('data', (chunk) => (data += chunk));
            res.on('end', () => resolve(data));
            res.on('error', reject);
        });
        req.on('error', reject);
        if (opts.body)
            req.write(opts.body);
        req.end();
    });
}
/**
 * GET 请求，支持 query 参数与 Cookie 认证
 */
async function get(pathname, params, opts) {
    const url = new URL(pathname, opts.baseUrl);
    const search = params instanceof URLSearchParams ? params : new URLSearchParams(params);
    search.forEach((v, k) => url.searchParams.set(k, v));
    const body = await request(url.toString(), {
        method: 'GET',
        contentType: opts.headers?.['Content-Type'] ?? 'application/json',
        cookie: opts.cookie
    });
    const res = parseResponse(body);
    if (res.errcode !== 0) {
        handleYApiError(res.errcode, res.errmsg, opts);
    }
    return res.data;
}
function handleYApiError(errcode, errmsg, opts) {
    const base = `YApi 请求失败 [errcode=${errcode}] ${errmsg || ''}`;
    if (TOKEN_ERRCODES.has(errcode)) {
        tryOpenYapiConfig();
        tryOpenLoginUrl(opts?.errorOpenUrl);
        throw new Error(`${base}\n\nToken 已过期，已尝试打开配置文件和相关页面。请登录后更新 assets/.yapi 中的 _yapi_token 和 _yapi_uid 后重试。`);
    }
    if (PERMISSION_ERRCODES.has(errcode)) {
        tryOpenLoginUrl(opts?.errorOpenUrl);
        throw new Error(`${base}\n\n无权限访问。请在 YApi 中开通项目/接口的相应权限后重试。`);
    }
    if (opts?.open) {
        tryOpenYapiConfig();
        tryOpenLoginUrl(opts?.errorOpenUrl);
        throw new Error(`${base}\n\n已尝试打开配置文件和相关页面。请检查 assets/.yapi 中的 _yapi_token 和 _yapi_uid 后重试。`);
    }
    throw new Error(base);
}
function createRequestOptions(config) {
    const cookie = config.token
        ? buildCookie(config.token, config.uid)
        : undefined;
    return {
        baseUrl: config.baseUrl,
        token: config.token,
        cookie
    };
}

/** 1. 获取接口详情 */
async function getInterface(id, token, projectId, cfg) {
    const c = loadYApiConfig();
    const o = createRequestOptions({
        baseUrl: cfg?.baseUrl ?? c.baseUrl,
        token: c.token,
        uid: cfg?.uid ?? c.uid
    });
    const params = { id, token };
    if (projectId)
        params['project_id'] = projectId;
    return get('/api/interface/get', params, o);
}
/** 2. 接口列表（按项目），默认 page=1、limit=100，与 Shell 子命令一致 */
async function listInterfaces(projectId, token, page = 1, limit = 100, cfg) {
    const c = loadYApiConfig();
    const o = createRequestOptions({
        baseUrl: cfg?.baseUrl ?? c.baseUrl,
        token: c.token,
        uid: cfg?.uid ?? c.uid
    });
    const data = await get('/api/interface/list', {
        project_id: projectId,
        token,
        page: String(page),
        limit: String(limit)
    }, o);
    return Array.isArray(data) ? data : [];
}
/** 3. 按分类获取接口列表，默认 page=1、limit=100，与 Shell 子命令一致 */
async function listInterfacesByCat(catid, token, page = 1, limit = 100, cfg) {
    const c = loadYApiConfig();
    const o = createRequestOptions({
        baseUrl: cfg?.baseUrl ?? c.baseUrl,
        token: c.token,
        uid: cfg?.uid ?? c.uid
    });
    const data = await get('/api/interface/list_cat', { token, catid, page: String(page), limit: String(limit) }, o);
    if (data && typeof data === 'object' && 'list' in data) {
        return data;
    }
    return { list: Array.isArray(data) ? data : [] };
}
/** 4. 获取分类树（含接口） */
async function listMenu(projectId, token, cfg) {
    const c = loadYApiConfig();
    const o = createRequestOptions({
        baseUrl: cfg?.baseUrl ?? c.baseUrl,
        token: c.token,
        uid: cfg?.uid ?? c.uid
    });
    const data = await get('/api/interface/list_menu', {
        project_id: projectId,
        token
    }, o);
    return Array.isArray(data) ? data : [];
}
/** 5. 获取分类列表（不含接口） */
async function getCatMenu(projectId, token, cfg) {
    const c = loadYApiConfig();
    const o = createRequestOptions({
        baseUrl: cfg?.baseUrl ?? c.baseUrl,
        token: c.token,
        uid: cfg?.uid ?? c.uid
    });
    const data = await get('/api/interface/getCatMenu', {
        project_id: projectId,
        token
    }, o);
    return Array.isArray(data) ? data : [];
}
/** 6. 按自定义字段查询接口 */
async function getCustomField(customKey, customValue, token, cfg) {
    const c = loadYApiConfig();
    const o = createRequestOptions({
        baseUrl: cfg?.baseUrl ?? c.baseUrl,
        token: c.token,
        uid: cfg?.uid ?? c.uid
    });
    const params = { [customKey]: customValue };
    if (token)
        params['token'] = token;
    const data = await get('/api/interface/get_custom_field', params, o);
    return Array.isArray(data) ? data : [];
}

/**
 * 根据项目 ID 和接口 ID 推理 YApi 文档页 URL
 * 规则：{baseUrl}/project/{projectId}/interface/api/{interfaceId}
 */
function getInterfaceUrl(projectId, interfaceId, baseUrl) {
    const base = baseUrl ?? loadYApiConfig().baseUrl;
    const url = `${base.replace(/\/$/, '')}/project/${projectId}/interface/api/${interfaceId}`;
    return url;
}
/** 1. 获取项目信息 */
async function getProject(token, cfg) {
    const c = loadYApiConfig();
    const o = createRequestOptions({
        baseUrl: cfg?.baseUrl ?? c.baseUrl,
        token: c.token,
        uid: cfg?.uid ?? c.uid
    });
    return get('/api/project/get', { token }, o);
}
/** 2. 获取项目列表（需 group_id，依赖登录） */
async function listProjects(groupId, cfg) {
    const c = loadYApiConfig();
    const o = createRequestOptions({
        baseUrl: cfg?.baseUrl ?? c.baseUrl,
        token: c.token,
        uid: cfg?.uid ?? c.uid
    });
    const data = await get('/api/project/list', { group_id: groupId }, o);
    return data ?? { list: [] };
}
/** 3. 获取项目成员列表 */
async function getMemberList(projectId, cfg) {
    const c = loadYApiConfig();
    const o = createRequestOptions({
        baseUrl: cfg?.baseUrl ?? c.baseUrl,
        token: c.token,
        uid: cfg?.uid ?? c.uid
    });
    const data = await get('/api/project/get_member_list', { id: projectId }, o);
    return Array.isArray(data) ? data : [];
}
/** 4. 获取项目环境变量 */
async function getEnv(projectId, token, cfg) {
    const c = loadYApiConfig();
    const o = createRequestOptions({
        baseUrl: cfg?.baseUrl ?? c.baseUrl,
        token: c.token,
        uid: cfg?.uid ?? c.uid
    });
    const data = await get('/api/project/get_env', {
        project_id: projectId,
        token
    }, o);
    return Array.isArray(data) ? data : [];
}
/** 5. 获取项目 Token（需项目权限，依赖 Cookie 认证），直接返回 token 字符串 */
async function getProjectToken(projectId, cfg) {
    const c = loadYApiConfig();
    const o = createRequestOptions({
        baseUrl: cfg?.baseUrl ?? c.baseUrl,
        token: c.token,
        uid: cfg?.uid ?? c.uid
    });
    o.open = true;
    if (cfg?.errorOpenUrl) {
        o.errorOpenUrl = cfg.errorOpenUrl;
    }
    const data = await get('/api/project/token', { project_id: projectId }, o);
    if (typeof data === 'string')
        return data;
    if (data &&
        typeof data === 'object' &&
        typeof data.token === 'string') {
        return data.token;
    }
    return '';
}
/** 6. 模糊搜索（项目/分组/接口） */
async function search(q, cfg) {
    const c = loadYApiConfig();
    const o = createRequestOptions({
        baseUrl: cfg?.baseUrl ?? c.baseUrl,
        token: c.token,
        uid: cfg?.uid ?? c.uid
    });
    const data = await get('/api/project/search', { q }, o);
    return data ?? { project: [], group: [], interface: [] };
}

/**
 * 解析 YApi URL，提取 baseUrl、projectId、apiId
 * 支持格式：https://yapi.xxx.com/project/123/interface/api/456
 */
function parseYApiUrl(url) {
    let cleanUrl = url.trim();
    if (!cleanUrl.startsWith('http')) {
        cleanUrl = 'https://' + cleanUrl;
    }
    const regProject = /\/project\/(\d+)/;
    const regApi = /\/interface\/api\/(\d+)/;
    const m1 = cleanUrl.match(regProject);
    const m2 = cleanUrl.match(regApi);
    const projectId = m1 ? m1[1] : '';
    const apiId = m2 ? m2[1] : '';
    const urlObj = new URL(cleanUrl);
    const baseUrl = `${urlObj.protocol}//${urlObj.host}`;
    return { baseUrl, projectId, apiId, fullUrl: cleanUrl };
}
function jsonParse(str, fallback) {
    if (str == null || str === '')
        return fallback;
    if (typeof str !== 'string')
        return str;
    try {
        return JSON.parse(str);
    }
    catch {
        return fallback;
    }
}
/**
 * 将 YApi 原始接口详情转换为 ApiInterface 格式。
 * responseBody 优先取 res_body 中 properties.data（常见包装格式）；否则为 null。
 */
function transformToApiInterface(apiUrl, detail) {
    const resBodyRaw = detail.res_body;
    let responseBody = null;
    if (resBodyRaw != null) {
        const parsed = jsonParse(resBodyRaw, null);
        if (parsed?.properties?.data) {
            responseBody = parsed.properties.data;
        }
    }
    return {
        apiUrl,
        title: detail.title || '',
        path: detail.path || '',
        method: detail.method || 'GET',
        requestQuery: detail.req_query || [],
        requestBody: jsonParse(detail.req_body_other, null),
        responseBody
    };
}
/**
 * 从 YApi URL 获取接口并转换为 ApiInterface 格式
 * @param apiUrl YApi 接口地址，如 https://yapi.xxx.com/project/123/interface/api/456
 */
async function fetchYApiInterfaceFromUrl(apiUrl) {
    const { baseUrl, projectId, apiId, fullUrl } = parseYApiUrl(apiUrl);
    if (!apiId || !projectId) {
        throw new Error('请输入正确的 YApi 地址，格式示例：\n  https://yapi.xxx.com/project/123/interface/api/456');
    }
    const token = await getProjectToken(projectId, {
        baseUrl,
        errorOpenUrl: fullUrl
    });
    if (!token) {
        tryOpenYapiConfig();
        tryOpenLoginUrl(fullUrl);
        throw new Error('未获取到项目 token。请在 assets/.yapi 中配置 _yapi_token、_yapi_uid 后重试。');
    }
    const detail = await getInterface(apiId, token, projectId, { baseUrl });
    return transformToApiInterface(apiUrl, detail);
}

exports.YAPI_BASE_URL = YAPI_BASE_URL;
exports.YAPI_CONFIG_PATH = YAPI_CONFIG_PATH;
exports.createRequestOptions = createRequestOptions;
exports.fetchYApiInterfaceFromUrl = fetchYApiInterfaceFromUrl;
exports.getCatMenu = getCatMenu;
exports.getCustomField = getCustomField;
exports.getEnv = getEnv;
exports.getInterface = getInterface;
exports.getInterfaceUrl = getInterfaceUrl;
exports.getMemberList = getMemberList;
exports.getProject = getProject;
exports.getProjectToken = getProjectToken;
exports.listInterfaces = listInterfaces;
exports.listInterfacesByCat = listInterfacesByCat;
exports.listMenu = listMenu;
exports.listProjects = listProjects;
exports.loadYApiConfig = loadYApiConfig;
exports.search = search;
