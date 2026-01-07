# API Design Review Guidelines

REST API 设计审查规范。

## URL 设计

### 资源命名
```
# GOOD: 名词复数
GET  /users
GET  /users/{id}
GET  /users/{id}/orders

# BAD: 动词在 URL
GET  /getUsers
POST /createUser
GET  /getUserOrders
```

### 层级关系
```
# GOOD: 清晰的层级
GET /organizations/{org_id}/projects/{project_id}/tasks

# BAD: 过深的层级（超过 3 层考虑扁平化）
GET /organizations/{org_id}/departments/{dept_id}/teams/{team_id}/members/{member_id}/tasks

# 可以扁平化为
GET /tasks?member_id={member_id}
```

### 查询参数
```
# 分页
GET /users?page=1&limit=20
GET /users?offset=0&limit=20
GET /users?cursor=abc123&limit=20  # 游标分页

# 过滤
GET /users?status=active&role=admin

# 排序
GET /users?sort=created_at&order=desc
GET /users?sort=-created_at  # 简写，负号表示降序

# 字段选择
GET /users?fields=id,name,email
```

## HTTP 方法

| 方法 | 用途 | 幂等 | 安全 |
|------|------|------|------|
| GET | 读取资源 | 是 | 是 |
| POST | 创建资源 | 否 | 否 |
| PUT | 完整更新 | 是 | 否 |
| PATCH | 部分更新 | 否 | 否 |
| DELETE | 删除资源 | 是 | 否 |

### 正确使用方法
```
# GOOD
GET    /users/{id}      # 获取用户
POST   /users           # 创建用户
PUT    /users/{id}      # 完整更新用户
PATCH  /users/{id}      # 部分更新用户
DELETE /users/{id}      # 删除用户

# BAD: GET 用于修改
GET /users/{id}/delete
GET /users/{id}/activate
```

## 状态码

### 成功响应
| 状态码 | 用途 |
|--------|------|
| 200 OK | 请求成功 |
| 201 Created | 资源创建成功 |
| 204 No Content | 成功但无返回内容（DELETE） |

### 客户端错误
| 状态码 | 用途 |
|--------|------|
| 400 Bad Request | 请求格式错误 |
| 401 Unauthorized | 未认证 |
| 403 Forbidden | 无权限 |
| 404 Not Found | 资源不存在 |
| 409 Conflict | 资源冲突 |
| 422 Unprocessable Entity | 验证失败 |
| 429 Too Many Requests | 请求过于频繁 |

### 服务端错误
| 状态码 | 用途 |
|--------|------|
| 500 Internal Server Error | 服务器内部错误 |
| 502 Bad Gateway | 上游服务错误 |
| 503 Service Unavailable | 服务不可用 |

## 响应格式

### 成功响应
```json
// 单个资源
{
  "id": 1,
  "name": "John",
  "email": "john@example.com",
  "created_at": "2024-01-15T10:30:00Z"
}

// 资源列表（带分页）
{
  "data": [
    {"id": 1, "name": "John"},
    {"id": 2, "name": "Jane"}
  ],
  "pagination": {
    "total": 100,
    "page": 1,
    "limit": 20,
    "has_next": true
  }
}
```

### 错误响应
```json
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Validation failed",
    "details": [
      {
        "field": "email",
        "message": "Invalid email format"
      }
    ]
  }
}
```

## 版本控制

```
# 方式 1: URL 路径（推荐）
GET /api/v1/users
GET /api/v2/users

# 方式 2: Header
GET /api/users
Accept: application/vnd.api+json; version=1

# 方式 3: 查询参数
GET /api/users?version=1
```

## 认证

### Bearer Token
```http
GET /api/users HTTP/1.1
Authorization: Bearer eyJhbGciOiJIUzI1NiIs...
```

### API Key
```http
# Header（推荐）
GET /api/users HTTP/1.1
X-API-Key: your-api-key

# 不要放在 URL 中（会被日志记录）
GET /api/users?api_key=xxx  # BAD
```

## 常见问题

### N+1 问题
```
# BAD: 需要多次请求
GET /users
GET /users/1/profile
GET /users/2/profile
...

# GOOD: 支持嵌入关联资源
GET /users?include=profile
```

### 批量操作
```json
// 批量创建
POST /users/batch
{
  "users": [
    {"name": "John", "email": "john@example.com"},
    {"name": "Jane", "email": "jane@example.com"}
  ]
}

// 批量删除
DELETE /users/batch
{
  "ids": [1, 2, 3]
}
```

### 长时间操作
```
# 异步处理
POST /reports
Response: 202 Accepted
{
  "job_id": "abc123",
  "status": "processing",
  "status_url": "/jobs/abc123"
}

# 轮询状态
GET /jobs/abc123
{
  "status": "completed",
  "result_url": "/reports/xyz789"
}
```

## 审查检查清单

- [ ] URL 使用名词复数
- [ ] HTTP 方法使用正确
- [ ] 状态码使用准确
- [ ] 响应格式一致
- [ ] 错误信息友好且安全
- [ ] 分页实现正确
- [ ] 认证方式安全
- [ ] 有版本控制策略
- [ ] 有速率限制
- [ ] 文档完整（OpenAPI/Swagger）
