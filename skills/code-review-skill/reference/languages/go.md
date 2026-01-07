# Go Code Review Guidelines

Go 语言特定的代码审查规范。

## 错误处理

### 必须检查错误
```go
// BAD: 忽略错误
result, _ := someFunction()

// GOOD: 处理错误
result, err := someFunction()
if err != nil {
    return fmt.Errorf("someFunction failed: %w", err)
}
```

### 错误包装
```go
// BAD: 丢失上下文
if err != nil {
    return err
}

// GOOD: 添加上下文
if err != nil {
    return fmt.Errorf("failed to process user %d: %w", userID, err)
}
```

## 并发模式

### Goroutine 泄漏
```go
// BAD: goroutine 可能永远阻塞
go func() {
    ch <- result  // 如果没人读取，永远阻塞
}()

// GOOD: 使用 context 或 select 超时
go func() {
    select {
    case ch <- result:
    case <-ctx.Done():
    }
}()
```

### sync.WaitGroup 使用
```go
// BAD: Add 在 goroutine 内
for i := 0; i < n; i++ {
    go func() {
        wg.Add(1)  // 可能在 Wait 之后执行
        defer wg.Done()
        // ...
    }()
}

// GOOD: Add 在启动前
for i := 0; i < n; i++ {
    wg.Add(1)
    go func() {
        defer wg.Done()
        // ...
    }()
}
```

### Channel 关闭
- 只有发送方关闭 channel
- 不要关闭已关闭的 channel
- 不要向已关闭的 channel 发送

## 性能

### 避免不必要的内存分配
```go
// BAD: 循环内分配
for _, item := range items {
    result := make([]byte, 1024)
    // ...
}

// GOOD: 复用 buffer
buf := make([]byte, 1024)
for _, item := range items {
    buf = buf[:0]  // reset
    // ...
}
```

### 字符串拼接
```go
// BAD: 循环内 += 字符串
var s string
for _, item := range items {
    s += item
}

// GOOD: 使用 strings.Builder
var b strings.Builder
for _, item := range items {
    b.WriteString(item)
}
s := b.String()
```

### Slice 预分配
```go
// BAD: 多次扩容
var result []int
for i := 0; i < 10000; i++ {
    result = append(result, i)
}

// GOOD: 预分配容量
result := make([]int, 0, 10000)
for i := 0; i < 10000; i++ {
    result = append(result, i)
}
```

## 接口设计

### 接受接口，返回具体类型
```go
// GOOD
func ProcessReader(r io.Reader) *Result {
    // ...
}
```

### 小接口优于大接口
```go
// BAD: 大而全的接口
type DataStore interface {
    Get(id string) (*Data, error)
    List() ([]*Data, error)
    Create(data *Data) error
    Update(data *Data) error
    Delete(id string) error
}

// GOOD: 按需定义小接口
type Getter interface {
    Get(id string) (*Data, error)
}
```

## Context 使用

### 作为第一个参数
```go
// GOOD
func DoSomething(ctx context.Context, arg string) error
```

### 不要存储 Context
```go
// BAD: 在 struct 中存储
type Server struct {
    ctx context.Context
}

// GOOD: 通过方法参数传递
func (s *Server) Handle(ctx context.Context) error
```

## 命名规范

| 类型 | 规范 | 示例 |
|------|------|------|
| 包名 | 小写单词 | `userservice` |
| 变量 | camelCase | `userID`, `httpClient` |
| 常量 | camelCase 或 ALL_CAPS | `maxRetries`, `MAX_SIZE` |
| 接口 | -er 后缀（单方法时） | `Reader`, `Writer` |
| 缩写 | 保持一致大小写 | `userID` 或 `UserID`，不是 `userId` |

## 常见陷阱

### defer 在循环中
```go
// BAD: 文件句柄直到函数返回才关闭
for _, file := range files {
    f, _ := os.Open(file)
    defer f.Close()  // 累积
}

// GOOD: 使用闭包或显式关闭
for _, file := range files {
    func() {
        f, _ := os.Open(file)
        defer f.Close()
        // process f
    }()
}
```

### 闭包捕获循环变量
```go
// BAD (Go < 1.22): 所有 goroutine 共享同一个 i
for i := 0; i < 10; i++ {
    go func() {
        fmt.Println(i)  // 可能全打印 10
    }()
}

// GOOD: 传递参数
for i := 0; i < 10; i++ {
    go func(i int) {
        fmt.Println(i)
    }(i)
}
```
