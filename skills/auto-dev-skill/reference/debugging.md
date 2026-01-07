# Debugging & Troubleshooting

调试和问题排查指南。

## 调试流程

```
1. 复现 → 稳定重现问题
2. 隔离 → 缩小问题范围
3. 定位 → 找到根本原因
4. 修复 → 解决问题
5. 验证 → 确认修复有效
6. 预防 → 添加测试/监控
```

---

## 问题分类与处理

### 编译/构建错误

**特征**: 代码无法编译或构建

```bash
# Go
go build ./... 2>&1 | head -20

# Rust
cargo build 2>&1 | head -50

# TypeScript
tsc --noEmit

# Python
python -m py_compile file.py
```

**常见原因**:
- 语法错误
- 类型不匹配
- 缺少依赖
- 导入路径错误

**解决策略**:
```
1. 从第一个错误开始修复
2. 修一个，再编译，重复
3. 不要一次改太多
```

---

### 运行时错误

**特征**: 程序崩溃、抛异常

**排查步骤**:

```
1. 读取错误信息和堆栈
2. 定位到具体代码行
3. 检查该行的输入值
4. 回溯调用链找根因
```

**常见类型**:

| 错误类型 | 排查方向 |
|---------|---------|
| NullPointerException | 检查空值处理 |
| IndexOutOfBounds | 检查数组/切片边界 |
| TypeError | 检查类型转换 |
| DivisionByZero | 检查除数为零 |

---

### 逻辑错误

**特征**: 程序运行但结果不对

**排查步骤**:

```
1. 明确预期结果是什么
2. 打印关键变量的值
3. 逐步跟踪执行流程
4. 找到预期与实际的分歧点
```

**调试技巧**:

```python
# 策略1: 二分法
# 在代码中间加打印，判断问题在前半还是后半

# 策略2: 边界值测试
# 用极端值测试：空、0、1、最大值、负数

# 策略3: 最小复现
# 简化输入，找到最小能复现问题的用例
```

---

### 性能问题

**特征**: 程序慢、卡顿、超时

**排查步骤**:

```
1. 测量 - 确定哪里慢
2. Profile - 找到热点
3. 分析 - 理解原因
4. 优化 - 针对性改进
5. 验证 - 确认效果
```

**工具**:

```bash
# Go
go test -bench=. -cpuprofile=cpu.prof
go tool pprof cpu.prof

# Rust
cargo flamegraph

# Python
python -m cProfile -s cumtime script.py

# Node.js
node --prof app.js
```

**常见瓶颈**:

| 症状 | 可能原因 |
|------|---------|
| CPU 高 | 循环、正则、加密 |
| 内存高 | 泄漏、大对象、缓存过大 |
| I/O 慢 | 数据库、网络、文件 |
| 等待长 | 锁竞争、外部服务 |

---

### 并发问题

**特征**: 偶发、难复现、结果不稳定

**常见类型**:

```
1. 竞态条件 (Race Condition)
   - 多线程同时读写共享状态

2. 死锁 (Deadlock)
   - 互相等待对方释放锁

3. 活锁 (Livelock)
   - 不断重试但没有进展

4. 饥饿 (Starvation)
   - 某些任务永远得不到资源
```

**排查工具**:

```bash
# Go 竞态检测
go test -race ./...
go run -race main.go

# Rust
cargo +nightly miri test
```

**预防策略**:

```
□ 减少共享状态
□ 使用原子操作
□ 加锁顺序一致
□ 使用 channel 代替锁
```

---

## 语言特定调试

### Go

```go
// 打印调试
fmt.Printf("%+v\n", obj)
fmt.Printf("%#v\n", obj)   // 带类型

// Delve 调试器
// dlv debug ./cmd/app
// (dlv) break main.go:42
// (dlv) continue
// (dlv) print variable

// 堆栈跟踪
import "runtime/debug"
debug.PrintStack()
```

### Rust

```rust
// 打印调试
println!("{:?}", obj);
println!("{:#?}", obj);  // 美化输出
dbg!(&obj);              // 带位置信息

// RUST_BACKTRACE
// RUST_BACKTRACE=1 cargo run

// 调试宏
#[cfg(debug_assertions)]
eprintln!("Debug: {:?}", value);
```

### Python

```python
# 打印调试
print(f"{obj=}")          # Python 3.8+
import pprint; pprint.pprint(obj)

# 断点调试
breakpoint()              # Python 3.7+
import pdb; pdb.set_trace()

# 交互式调试
# python -i script.py

# traceback
import traceback
traceback.print_exc()
```

### TypeScript/JavaScript

```typescript
// 打印调试
console.log({ obj })
console.dir(obj, { depth: null })
console.trace()

// 断点
debugger;

// Node.js 调试
// node --inspect app.js
// 打开 chrome://inspect
```

---

## 测试失败排查

### 流程

```
1. 读取失败信息
2. 理解测试意图（这个测试要验证什么）
3. 比较预期 vs 实际
4. 判断是代码问题还是测试问题
5. 修复后确认其他测试不受影响
```

### 常见原因

| 现象 | 可能原因 |
|------|---------|
| 时而通过时而失败 | 竞态、时间依赖、随机数 |
| 本地通过 CI 失败 | 环境差异、路径、时区 |
| 改了代码测试没变 | 测试覆盖不足 |
| 改了测试数据失败 | 硬编码预期值 |

---

## 错误信息解读

### 通用原则

```
1. 从最后一条错误开始看（通常是根因）
2. 注意文件名和行号
3. 关注关键词：error、failed、cannot、expected
4. 搜索错误信息（去掉具体值）
```

### 常见错误模式

```
"cannot find module X"     → 依赖未安装
"permission denied"        → 权限问题
"connection refused"       → 服务未启动
"timeout"                  → 网络/性能问题
"out of memory"            → 内存不足
"too many open files"      → 文件描述符耗尽
```

---

## 求助策略

当自己解决不了时：

```
1. 整理复现步骤（最小化）
2. 说明已尝试的方法
3. 贴出完整错误信息
4. 提供环境信息（版本、OS）
5. 提问（Stack Overflow、GitHub Issue）
```

### 好的问题格式

```markdown
## 问题描述
[一句话描述问题]

## 复现步骤
1. 执行 xxx
2. 输入 yyy
3. 观察到 zzz

## 预期行为
[应该发生什么]

## 实际行为
[实际发生了什么]

## 错误信息
\`\`\`
[完整错误信息]
\`\`\`

## 环境
- OS: macOS 14.0
- Language: Go 1.21
- Framework: Gin 1.9

## 已尝试
- [尝试1，结果]
- [尝试2，结果]
```
