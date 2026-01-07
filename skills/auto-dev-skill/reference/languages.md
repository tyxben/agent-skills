# Language-Specific Development

各语言开发模式和最佳实践。

## Go

### 项目结构

```
├── cmd/
│   └── server/main.go     # 入口
├── internal/              # 私有代码
│   ├── handler/           # HTTP 处理
│   ├── service/           # 业务逻辑
│   ├── repository/        # 数据访问
│   └── model/             # 数据模型
├── pkg/                   # 公共库
├── go.mod
└── go.sum
```

### 常用命令

```bash
# 测试
go test ./...
go test -v -cover ./...
go test -race ./...        # 竞态检测

# 构建
go build -o bin/app ./cmd/server

# 代码质量
golangci-lint run
go vet ./...
```

### 代码规范

```go
// 错误处理：返回包装错误
if err != nil {
    return fmt.Errorf("create user failed: %w", err)
}

// 接口定义：接受接口，返回结构体
type UserService interface {
    Create(ctx context.Context, user *User) error
}

// 构造函数
func NewUserService(repo UserRepository) *userService {
    return &userService{repo: repo}
}
```

---

## Rust

### 项目结构

```
├── src/
│   ├── main.rs            # 入口（binary）
│   ├── lib.rs             # 库入口
│   ├── handlers/          # HTTP 处理
│   ├── services/          # 业务逻辑
│   ├── models/            # 数据模型
│   └── errors.rs          # 错误定义
├── tests/                 # 集成测试
├── Cargo.toml
└── Cargo.lock
```

### 常用命令

```bash
# 测试
cargo test
cargo test -- --nocapture  # 显示 println
cargo test --release       # Release 模式

# 构建
cargo build
cargo build --release

# 代码质量
cargo clippy
cargo fmt --check
```

### 代码规范

```rust
// 错误处理：使用 Result 和 ?
fn create_user(user: &User) -> Result<UserId, Error> {
    let id = repo.insert(user)?;
    Ok(id)
}

// 自定义错误
#[derive(Debug, thiserror::Error)]
pub enum AppError {
    #[error("user not found: {0}")]
    NotFound(String),
    #[error("database error: {0}")]
    Database(#[from] sqlx::Error),
}

// Builder 模式
let config = ConfigBuilder::new()
    .host("localhost")
    .port(8080)
    .build()?;
```

---

## Python

### 项目结构

```
├── src/
│   └── myapp/
│       ├── __init__.py
│       ├── main.py        # 入口
│       ├── api/           # API 路由
│       ├── services/      # 业务逻辑
│       ├── models/        # 数据模型
│       └── utils/         # 工具函数
├── tests/
│   ├── conftest.py        # pytest fixtures
│   └── test_*.py
├── pyproject.toml
└── requirements.txt
```

### 常用命令

```bash
# 测试
pytest
pytest -v --cov=src
pytest -x           # 失败即停

# 代码质量
ruff check .
ruff format .
mypy src/
```

### 代码规范

```python
# 类型提示
def create_user(user: User) -> UserId:
    return repo.insert(user)

# 异常处理
class UserNotFoundError(Exception):
    def __init__(self, user_id: str):
        super().__init__(f"User not found: {user_id}")
        self.user_id = user_id

# Pydantic 模型
class CreateUserRequest(BaseModel):
    name: str = Field(..., min_length=2, max_length=50)
    email: EmailStr

    model_config = ConfigDict(str_strip_whitespace=True)
```

---

## TypeScript

### 项目结构

```
├── src/
│   ├── index.ts           # 入口
│   ├── routes/            # API 路由
│   ├── services/          # 业务逻辑
│   ├── models/            # 数据模型
│   ├── middlewares/       # 中间件
│   └── utils/             # 工具函数
├── tests/
│   └── *.test.ts
├── package.json
├── tsconfig.json
└── vitest.config.ts
```

### 常用命令

```bash
# 测试
npm test
npm run test:coverage
vitest run

# 构建
npm run build
tsc --noEmit       # 类型检查

# 代码质量
npm run lint
eslint --fix .
prettier --write .
```

### 代码规范

```typescript
// 类型定义
interface User {
  id: string;
  name: string;
  email: string;
  createdAt: Date;
}

// 错误处理
class AppError extends Error {
  constructor(
    public statusCode: number,
    message: string
  ) {
    super(message);
  }
}

// 异步函数
async function createUser(data: CreateUserDto): Promise<User> {
  const user = await userRepository.create(data);
  return user;
}

// Zod 验证
const createUserSchema = z.object({
  name: z.string().min(2).max(50),
  email: z.string().email(),
});
```

---

## 语言选择指南

| 场景 | 推荐语言 | 原因 |
|------|---------|------|
| 高性能服务 | Go / Rust | 编译型，并发优秀 |
| 快速原型 | Python / TS | 开发效率高 |
| CLI 工具 | Go / Rust | 单二进制，无依赖 |
| Web API | Go / TS | 生态成熟 |
| 数据处理 | Python / Rust | 库丰富 / 性能好 |
| 系统编程 | Rust | 内存安全，零开销 |

---

## 通用原则

### 1. 测试命名

```
# 格式: Test<函数名>_<场景>
TestCreateUser_ValidInput
TestCreateUser_DuplicateEmail
TestCreateUser_EmptyName
```

### 2. 提交前检查

```bash
# 通用流程
lint → format → test → build
```

### 3. 依赖管理

```
# 添加依赖前确认
- 是否真的需要？
- 是否活跃维护？
- 有没有安全漏洞？
- License 是否兼容？
```
