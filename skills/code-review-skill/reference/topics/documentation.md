# Documentation Review Guidelines

文档和注释审查规范。

## 代码注释

### 何时需要注释

```go
// GOOD: 解释"为什么"
// 使用乐观锁而非悲观锁，因为读多写少的场景下性能更好
func UpdateWithOptimisticLock(...)

// GOOD: 解释复杂算法
// 使用 Rabin-Karp 算法进行字符串匹配
// 时间复杂度: O(n+m), 空间复杂度: O(1)
func RabinKarp(text, pattern string) int {
    ...
}

// GOOD: 警告潜在问题
// WARNING: 此函数不是线程安全的，调用方需要加锁
func UnsafeUpdate(...)

// BAD: 解释"是什么"（代码本身能说明）
// 增加计数器
counter++

// BAD: 过时的注释
// 返回用户列表
func GetUser(id int) *User {  // 实际返回单个用户
```

### 注释风格

```go
// 单行注释用于简短说明
// 这是一个短注释

/*
 * 多行注释用于长篇说明
 * 比如算法解释或复杂逻辑说明
 */

// TODO: 待完成的任务，需要跟踪
// FIXME: 已知问题，需要修复
// HACK: 临时解决方案，需要重构
// NOTE: 重要说明，需要注意
```

## 函数文档

### Go
```go
// CreateUser 创建新用户并发送欢迎邮件。
//
// 如果邮箱已存在，返回 ErrEmailExists。
// 如果发送邮件失败，用户仍会创建成功，错误会被记录但不返回。
//
// Example:
//
//	user, err := CreateUser(ctx, &CreateUserInput{
//	    Name:  "John",
//	    Email: "john@example.com",
//	})
func CreateUser(ctx context.Context, input *CreateUserInput) (*User, error)
```

### Python
```python
def create_user(name: str, email: str) -> User:
    """创建新用户并发送欢迎邮件。

    Args:
        name: 用户名，长度 2-50 字符
        email: 邮箱地址，必须唯一

    Returns:
        创建的用户对象

    Raises:
        EmailExistsError: 邮箱已被注册
        ValidationError: 参数验证失败

    Example:
        >>> user = create_user("John", "john@example.com")
        >>> print(user.id)
        42
    """
```

### TypeScript
```typescript
/**
 * 创建新用户并发送欢迎邮件
 *
 * @param input - 用户创建参数
 * @param input.name - 用户名，长度 2-50 字符
 * @param input.email - 邮箱地址，必须唯一
 * @returns 创建的用户对象
 * @throws {EmailExistsError} 邮箱已被注册
 *
 * @example
 * ```ts
 * const user = await createUser({
 *   name: "John",
 *   email: "john@example.com"
 * });
 * ```
 */
async function createUser(input: CreateUserInput): Promise<User>
```

## API 文档

### OpenAPI / Swagger
```yaml
paths:
  /users:
    post:
      summary: 创建用户
      description: 创建新用户并发送欢迎邮件
      tags:
        - Users
      requestBody:
        required: true
        content:
          application/json:
            schema:
              $ref: '#/components/schemas/CreateUserRequest'
            example:
              name: John
              email: john@example.com
      responses:
        '201':
          description: 用户创建成功
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/User'
        '400':
          description: 请求参数错误
        '409':
          description: 邮箱已存在
```

### 必须包含的信息
- 端点描述
- 请求参数说明
- 响应格式示例
- 错误码说明
- 认证要求

## README 规范

### 项目 README 必备内容

```markdown
# 项目名称

简短的一句话描述项目是什么。

## 功能特性

- 特性 1
- 特性 2
- 特性 3

## 快速开始

### 前置要求

- Go 1.21+
- PostgreSQL 14+
- Redis 7+

### 安装

\`\`\`bash
git clone https://github.com/xxx/project
cd project
make install
\`\`\`

### 配置

\`\`\`bash
cp .env.example .env
# 编辑 .env 填写配置
\`\`\`

### 运行

\`\`\`bash
make run
\`\`\`

## 使用示例

\`\`\`go
client := sdk.NewClient(apiKey)
user, err := client.CreateUser(ctx, input)
\`\`\`

## 项目结构

\`\`\`
├── cmd/           # 入口文件
├── internal/      # 内部代码
├── pkg/           # 可复用的包
├── api/           # API 定义
└── docs/          # 文档
\`\`\`

## 开发指南

### 运行测试

\`\`\`bash
make test
\`\`\`

### 代码规范

\`\`\`bash
make lint
\`\`\`

## 贡献指南

1. Fork 项目
2. 创建功能分支
3. 提交变更
4. 创建 Pull Request

## 许可证

MIT License
```

## 变更日志

### CHANGELOG 规范
```markdown
# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

## [Unreleased]

### Added
- 新功能描述

### Changed
- 变更描述

### Deprecated
- 即将废弃的功能

### Removed
- 已移除的功能

### Fixed
- Bug 修复描述

### Security
- 安全修复描述

## [1.0.0] - 2024-01-15

### Added
- 初始版本发布
- 用户管理功能
- 订单管理功能
```

## 内联文档

### 配置文件注释
```yaml
# config.yaml

server:
  # 服务监听地址
  host: "0.0.0.0"
  # 服务监听端口
  port: 8080
  # 读取超时时间（秒）
  read_timeout: 30
  # 写入超时时间（秒）
  write_timeout: 30

database:
  # 数据库连接字符串
  # 格式: postgres://user:password@host:port/dbname?sslmode=disable
  url: "${DATABASE_URL}"
  # 最大连接数
  max_conns: 100
  # 最大空闲连接数
  max_idle_conns: 10
```

### 环境变量文档
```bash
# .env.example

# 应用配置
APP_ENV=development          # 运行环境: development, staging, production
APP_DEBUG=true               # 调试模式
APP_SECRET=                  # 应用密钥，用于签名（必填）

# 数据库配置
DATABASE_URL=                # PostgreSQL 连接字符串（必填）
DATABASE_MAX_CONNS=100       # 最大连接数

# Redis 配置
REDIS_URL=redis://localhost:6379/0  # Redis 连接字符串

# 第三方服务
SMTP_HOST=                   # SMTP 服务器地址
SMTP_PORT=587                # SMTP 端口
SMTP_USER=                   # SMTP 用户名
SMTP_PASS=                   # SMTP 密码
```

## 审查检查清单

### 代码注释
- [ ] 复杂逻辑有解释
- [ ] 公开 API 有文档
- [ ] 注释与代码一致（无过时注释）
- [ ] 无多余注释

### API 文档
- [ ] 所有端点有描述
- [ ] 请求/响应有示例
- [ ] 错误码有说明
- [ ] 认证要求清晰

### 项目文档
- [ ] README 完整
- [ ] 安装步骤可执行
- [ ] 配置说明清晰
- [ ] 有使用示例

### 变更日志
- [ ] 格式规范
- [ ] 版本号正确
- [ ] 变更描述清晰
