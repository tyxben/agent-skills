# Rust Code Review Guidelines

Rust 语言特定的代码审查规范。

## 所有权与借用

### 避免不必要的 clone
```rust
// BAD: 不必要的克隆
fn process(data: &String) {
    let owned = data.clone();  // 真的需要所有权吗？
    // ...
}

// GOOD: 使用借用
fn process(data: &str) {
    // 直接使用引用
}
```

### 返回引用 vs 所有权
```rust
// 考虑是否需要返回所有权
// 如果调用者不需要拥有数据，返回引用
fn get_name(&self) -> &str {
    &self.name
}

// 如果调用者需要所有权，返回 owned
fn take_name(self) -> String {
    self.name
}
```

## 错误处理

### 使用 ? 操作符
```rust
// BAD: 手动 match
fn read_file(path: &str) -> Result<String, io::Error> {
    let file = match File::open(path) {
        Ok(f) => f,
        Err(e) => return Err(e),
    };
    // ...
}

// GOOD: 使用 ?
fn read_file(path: &str) -> Result<String, io::Error> {
    let file = File::open(path)?;
    // ...
}
```

### 自定义错误类型
```rust
// GOOD: 使用 thiserror
#[derive(Debug, thiserror::Error)]
pub enum AppError {
    #[error("database error: {0}")]
    Database(#[from] sqlx::Error),

    #[error("invalid input: {0}")]
    InvalidInput(String),
}
```

### 避免 unwrap/expect 在生产代码
```rust
// BAD: panic 风险
let value = some_option.unwrap();

// GOOD: 处理 None 情况
let value = some_option.ok_or(AppError::NotFound)?;

// 或使用 if let / match
if let Some(value) = some_option {
    // ...
}
```

## 性能

### 避免分配
```rust
// BAD: 不必要的 String 分配
fn greet(name: &str) -> String {
    format!("Hello, {}", name)  // 每次调用都分配
}

// GOOD: 接受 impl Display
fn greet(name: impl std::fmt::Display) {
    println!("Hello, {}", name);  // 无分配
}
```

### 使用迭代器而非索引
```rust
// BAD: 索引访问
for i in 0..vec.len() {
    process(&vec[i]);  // 边界检查
}

// GOOD: 迭代器
for item in &vec {
    process(item);  // 无边界检查
}
```

### 预分配容器
```rust
// BAD: 多次扩容
let mut vec = Vec::new();
for i in 0..10000 {
    vec.push(i);
}

// GOOD: 预分配
let mut vec = Vec::with_capacity(10000);
for i in 0..10000 {
    vec.push(i);
}
```

## 并发安全

### Arc<Mutex<T>> 模式
```rust
// 共享可变状态
let data = Arc::new(Mutex::new(HashMap::new()));

// 在线程间共享
let data_clone = Arc::clone(&data);
thread::spawn(move || {
    let mut guard = data_clone.lock().unwrap();
    guard.insert("key", "value");
});
```

### 避免死锁
```rust
// BAD: 可能死锁
let a = mutex_a.lock().unwrap();
let b = mutex_b.lock().unwrap();  // 如果另一个线程先锁 b 再锁 a

// GOOD: 固定锁顺序，或使用 try_lock
```

### 使用 RwLock 读多写少场景
```rust
// 读多写少时使用 RwLock
let data = RwLock::new(config);

// 多个读者可以并发
let read_guard = data.read().unwrap();
```

## API 设计

### 使用 Into/From trait
```rust
// GOOD: 灵活的参数接受
fn process<S: Into<String>>(input: S) {
    let s: String = input.into();
}

// 可以传 &str 或 String
process("hello");
process(String::from("hello"));
```

### Builder 模式
```rust
// GOOD: 复杂对象构建
let config = ConfigBuilder::new()
    .host("localhost")
    .port(8080)
    .timeout(Duration::from_secs(30))
    .build()?;
```

### 使用 Option/Result 而非哨兵值
```rust
// BAD: 使用 -1 表示未找到
fn find(id: i32) -> i32 { ... }  // -1 表示没找到

// GOOD: 使用 Option
fn find(id: i32) -> Option<Item> { ... }
```

## 类型系统

### 使用 newtype 模式
```rust
// BAD: 原始类型容易混淆
fn transfer(from: i64, to: i64, amount: i64) { ... }

// GOOD: 类型安全
struct UserId(i64);
struct Amount(i64);
fn transfer(from: UserId, to: UserId, amount: Amount) { ... }
```

### 使用枚举表示状态
```rust
// GOOD: 编译器保证状态完整处理
enum OrderStatus {
    Pending,
    Paid,
    Shipped,
    Delivered,
}

fn handle(status: OrderStatus) {
    match status {
        // 编译器强制处理所有情况
    }
}
```

## unsafe 审查

### 最小化 unsafe 范围
```rust
// BAD: 大块 unsafe
unsafe {
    // 100 行代码
}

// GOOD: 封装在安全抽象中
fn safe_wrapper() {
    // 安全代码
    unsafe {
        // 仅不安全操作
    }
    // 安全代码
}
```

### unsafe 必须注释说明
```rust
// GOOD: 解释为什么是安全的
// SAFETY: ptr 来自 Box::into_raw，保证有效且对齐
unsafe {
    Box::from_raw(ptr)
}
```

## Clippy 建议

运行 `cargo clippy` 并修复所有警告：

```bash
cargo clippy -- -W clippy::all -W clippy::pedantic
```

常见 clippy lint：
- `clippy::unwrap_used` - 避免 unwrap
- `clippy::clone_on_ref_ptr` - Arc/Rc 用 clone() 而非 Arc::clone()
- `clippy::large_enum_variant` - 大变体应该 Box
