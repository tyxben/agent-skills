# Gin Framework Review Guidelines

Gin (Go Web Framework) 特定的代码审查规范。

## 路由设计

### RESTful 路由
```go
// GOOD: RESTful 风格
r.GET("/users", listUsers)
r.POST("/users", createUser)
r.GET("/users/:id", getUser)
r.PUT("/users/:id", updateUser)
r.DELETE("/users/:id", deleteUser)

// BAD: 动词在 URL 中
r.GET("/getUsers", listUsers)
r.POST("/createUser", createUser)
```

### 路由分组
```go
// GOOD: 按模块分组，统一中间件
v1 := r.Group("/api/v1")
{
    users := v1.Group("/users")
    users.Use(AuthMiddleware())
    {
        users.GET("", listUsers)
        users.POST("", createUser)
    }
}
```

## 中间件

### 中间件顺序
```go
// GOOD: 正确的中间件顺序
r.Use(gin.Logger())           // 1. 日志（最先）
r.Use(gin.Recovery())         // 2. 恢复 panic
r.Use(CORSMiddleware())       // 3. CORS
r.Use(RateLimitMiddleware())  // 4. 限流
r.Use(AuthMiddleware())       // 5. 认证（如果全局需要）
```

### 避免中间件内阻塞
```go
// BAD: 中间件内同步 IO
func LogMiddleware() gin.HandlerFunc {
    return func(c *gin.Context) {
        db.Save(&Log{...})  // 阻塞请求
        c.Next()
    }
}

// GOOD: 异步处理
func LogMiddleware() gin.HandlerFunc {
    return func(c *gin.Context) {
        go func() {
            db.Save(&Log{...})  // 异步
        }()
        c.Next()
    }
}
```

## 请求处理

### 参数绑定和验证
```go
// GOOD: 结构体绑定 + 验证
type CreateUserRequest struct {
    Name  string `json:"name" binding:"required,min=2,max=50"`
    Email string `json:"email" binding:"required,email"`
    Age   int    `json:"age" binding:"gte=0,lte=150"`
}

func createUser(c *gin.Context) {
    var req CreateUserRequest
    if err := c.ShouldBindJSON(&req); err != nil {
        c.JSON(400, gin.H{"error": err.Error()})
        return
    }
    // 处理请求
}
```

### 路径参数验证
```go
// BAD: 不验证参数
func getUser(c *gin.Context) {
    id := c.Param("id")
    user, _ := db.GetUser(id)  // id 可能是任意字符串
}

// GOOD: 验证并转换
func getUser(c *gin.Context) {
    idStr := c.Param("id")
    id, err := strconv.ParseInt(idStr, 10, 64)
    if err != nil {
        c.JSON(400, gin.H{"error": "invalid user id"})
        return
    }
    // ...
}
```

## 响应处理

### 统一响应格式
```go
// GOOD: 统一响应结构
type Response struct {
    Code    int         `json:"code"`
    Message string      `json:"message"`
    Data    interface{} `json:"data,omitempty"`
}

func Success(c *gin.Context, data interface{}) {
    c.JSON(200, Response{
        Code:    0,
        Message: "success",
        Data:    data,
    })
}

func Error(c *gin.Context, code int, message string) {
    c.JSON(code, Response{
        Code:    code,
        Message: message,
    })
}
```

### 避免重复响应
```go
// BAD: 可能重复响应
func handler(c *gin.Context) {
    if err != nil {
        c.JSON(400, gin.H{"error": err})
        // 忘记 return，继续执行
    }
    c.JSON(200, gin.H{"data": data})
}

// GOOD: 错误后立即返回
func handler(c *gin.Context) {
    if err != nil {
        c.JSON(400, gin.H{"error": err})
        return  // 必须 return
    }
    c.JSON(200, gin.H{"data": data})
}
```

## Context 使用

### 传递 Context
```go
// GOOD: 使用 gin.Context 获取 context.Context
func handler(c *gin.Context) {
    ctx := c.Request.Context()
    result, err := service.DoSomething(ctx, params)
    // ...
}
```

### Context 存储数据
```go
// GOOD: 使用类型安全的 key
type contextKey string

const userIDKey contextKey = "userID"

// 设置
c.Set(string(userIDKey), userID)

// 获取
userID, exists := c.Get(string(userIDKey))
```

## 错误处理

### Panic 恢复
```go
// GOOD: 自定义 Recovery
func CustomRecovery() gin.HandlerFunc {
    return func(c *gin.Context) {
        defer func() {
            if err := recover(); err != nil {
                // 记录日志
                log.Printf("panic: %v\n%s", err, debug.Stack())

                // 返回友好错误
                c.JSON(500, gin.H{
                    "error": "Internal Server Error",
                })
                c.Abort()
            }
        }()
        c.Next()
    }
}
```

### 错误中间件
```go
// GOOD: 统一错误处理
func ErrorHandler() gin.HandlerFunc {
    return func(c *gin.Context) {
        c.Next()

        // 检查是否有错误
        if len(c.Errors) > 0 {
            err := c.Errors.Last()
            // 根据错误类型返回不同响应
            switch e := err.Err.(type) {
            case *ValidationError:
                c.JSON(400, gin.H{"error": e.Message})
            case *NotFoundError:
                c.JSON(404, gin.H{"error": e.Message})
            default:
                c.JSON(500, gin.H{"error": "Internal Error"})
            }
        }
    }
}
```

## 安全

### 输入清理
```go
// GOOD: 清理 HTML
import "github.com/microcosm-cc/bluemonday"

var policy = bluemonday.UGCPolicy()

func sanitize(input string) string {
    return policy.Sanitize(input)
}
```

### 防止 SQL 注入
```go
// BAD: 字符串拼接
db.Raw("SELECT * FROM users WHERE name = '" + name + "'")

// GOOD: 参数化查询
db.Where("name = ?", name).Find(&users)
```

### CORS 配置
```go
// GOOD: 明确 CORS 配置
func CORSMiddleware() gin.HandlerFunc {
    return func(c *gin.Context) {
        origin := c.Request.Header.Get("Origin")

        // 白名单检查
        if isAllowedOrigin(origin) {
            c.Header("Access-Control-Allow-Origin", origin)
            c.Header("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE")
            c.Header("Access-Control-Allow-Headers", "Authorization, Content-Type")
            c.Header("Access-Control-Max-Age", "86400")
        }

        if c.Request.Method == "OPTIONS" {
            c.AbortWithStatus(204)
            return
        }

        c.Next()
    }
}
```

## 性能

### 连接池配置
```go
// GOOD: 配置 HTTP 服务器
server := &http.Server{
    Addr:           ":8080",
    Handler:        router,
    ReadTimeout:    10 * time.Second,
    WriteTimeout:   10 * time.Second,
    MaxHeaderBytes: 1 << 20,
}
```

### 响应压缩
```go
// GOOD: 启用 gzip
import "github.com/gin-contrib/gzip"

r.Use(gzip.Gzip(gzip.DefaultCompression))
```

## 测试

### Handler 测试
```go
func TestGetUser(t *testing.T) {
    gin.SetMode(gin.TestMode)

    w := httptest.NewRecorder()
    c, _ := gin.CreateTestContext(w)

    c.Params = gin.Params{{Key: "id", Value: "1"}}

    getUser(c)

    assert.Equal(t, 200, w.Code)
}
```
