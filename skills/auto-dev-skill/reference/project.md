# Project Context

项目上下文模板，复制此文件并填写你的项目信息。

## 项目信息

```yaml
name: my-project
language: go              # go / rust / python / typescript
framework: gin            # gin / fiber / fastapi / express / none
database: postgres        # postgres / mysql / sqlite / none
test_command: go test ./...
build_command: go build ./...
lint_command: golangci-lint run
```

## 目录结构

```
├── cmd/              # 入口
├── internal/         # 内部代码
│   ├── handler/      # HTTP 处理器
│   ├── service/      # 业务逻辑
│   ├── repository/   # 数据访问
│   └── model/        # 数据模型
├── pkg/              # 可导出的包
└── test/             # 集成测试
```

## 代码规范

### 错误处理
```go
// 返回包装后的错误
return fmt.Errorf("failed to create user: %w", err)
```

### 日志格式
```go
log.Info("user created", "user_id", user.ID, "email", user.Email)
```

### 命名约定
- Handler: `CreateUserHandler`
- Service: `UserService.Create`
- Repository: `UserRepository.Insert`
