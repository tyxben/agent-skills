# Security Checklist

详细的安全检查清单，基于 OWASP Top 10 和常见漏洞模式。

## 1. 注入攻击

### SQL 注入
```go
// BAD: 字符串拼接
query := "SELECT * FROM users WHERE id = " + userInput
db.Query(query)

// GOOD: 参数化查询
db.Query("SELECT * FROM users WHERE id = ?", userInput)
```

### 命令注入
```python
# BAD: 直接执行用户输入
os.system(f"ping {user_input}")

# GOOD: 使用参数列表
subprocess.run(["ping", user_input], shell=False)
```

### 路径遍历
```typescript
// BAD: 直接拼接路径
const file = fs.readFileSync(`./uploads/${filename}`);

// GOOD: 验证并规范化路径
const safePath = path.resolve('./uploads', filename);
if (!safePath.startsWith(path.resolve('./uploads'))) {
  throw new Error('Invalid path');
}
```

## 2. 认证与授权

### 检查项
- [ ] 密码是否使用安全哈希（bcrypt/argon2），而非 MD5/SHA1
- [ ] 是否有暴力破解保护（限流、验证码）
- [ ] Session/Token 是否有合理过期时间
- [ ] 敏感操作是否验证权限
- [ ] API 端点是否都有认证检查

### 常见问题
```go
// BAD: 硬编码密钥
const apiKey = "sk-1234567890abcdef"

// GOOD: 环境变量
apiKey := os.Getenv("API_KEY")
```

## 3. 敏感数据保护

### 检查项
- [ ] 密码、密钥是否明文存储
- [ ] 日志是否记录敏感信息
- [ ] 错误信息是否暴露内部细节
- [ ] 敏感数据传输是否加密
- [ ] PII 数据是否有脱敏处理

### 日志泄露示例
```python
# BAD: 记录敏感信息
logger.info(f"User login: {username}, password: {password}")

# GOOD: 只记录必要信息
logger.info(f"User login attempt: {username}")
```

## 4. 输入验证

### 检查项
- [ ] 所有外部输入是否验证
- [ ] 文件上传是否检查类型和大小
- [ ] URL/重定向是否验证目标
- [ ] 反序列化是否安全

### SSRF 防护
```go
// BAD: 直接请求用户提供的 URL
resp, _ := http.Get(userURL)

// GOOD: 白名单验证
allowedHosts := []string{"api.example.com"}
u, _ := url.Parse(userURL)
if !contains(allowedHosts, u.Host) {
    return errors.New("host not allowed")
}
```

## 5. 并发安全

### 竞态条件
```go
// BAD: 检查-然后-使用 (TOCTOU)
if balance >= amount {
    // 另一个 goroutine 可能在这里修改 balance
    balance -= amount
}

// GOOD: 原子操作或加锁
mu.Lock()
defer mu.Unlock()
if balance >= amount {
    balance -= amount
}
```

## 6. 依赖安全

### 检查项
- [ ] 依赖版本是否有已知漏洞
- [ ] 是否锁定依赖版本
- [ ] 是否使用官方/可信源

### 工具建议
- Go: `govulncheck`
- Rust: `cargo audit`
- Python: `safety check`, `pip-audit`
- Node: `npm audit`, `snyk`

## 快速扫描命令

```bash
# Go
govulncheck ./...

# Rust
cargo audit

# Python
pip-audit

# Node.js
npm audit
```
