# FastAPI Review Guidelines

FastAPI 框架特定的代码审查规范。

## 路由设计

### 路径操作装饰器
```python
# GOOD: 明确的路径操作和响应模型
@router.get("/users/{user_id}", response_model=UserResponse)
async def get_user(user_id: int) -> UserResponse:
    ...

@router.post("/users", response_model=UserResponse, status_code=201)
async def create_user(user: UserCreate) -> UserResponse:
    ...
```

### 路由组织
```python
# GOOD: 使用 APIRouter 分模块
# routers/users.py
router = APIRouter(prefix="/users", tags=["users"])

@router.get("")
async def list_users():
    ...

# main.py
app.include_router(users.router)
app.include_router(orders.router)
```

## 依赖注入

### 使用 Depends
```python
# GOOD: 依赖注入
async def get_db() -> AsyncGenerator[AsyncSession, None]:
    async with async_session() as session:
        yield session

async def get_current_user(
    token: str = Depends(oauth2_scheme),
    db: AsyncSession = Depends(get_db)
) -> User:
    user = await authenticate(token, db)
    if not user:
        raise HTTPException(401, "Invalid token")
    return user

@router.get("/me")
async def get_me(user: User = Depends(get_current_user)):
    return user
```

### 依赖缓存
```python
# 注意: Depends 默认缓存结果
# 同一请求中多次使用相同依赖，只执行一次

# 如果需要每次都执行
async def get_random() -> int:
    return random.randint(1, 100)

@router.get("/")
async def handler(
    a: int = Depends(get_random),
    b: int = Depends(get_random)  # a == b，因为缓存
):
    ...

# 禁用缓存
@router.get("/")
async def handler(
    a: int = Depends(get_random, use_cache=False),
    b: int = Depends(get_random, use_cache=False)  # a != b
):
    ...
```

## Pydantic 模型

### 请求/响应分离
```python
# GOOD: 分离输入输出模型
class UserBase(BaseModel):
    name: str
    email: EmailStr

class UserCreate(UserBase):
    password: str

class UserResponse(UserBase):
    id: int
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)

# 敏感字段不会暴露
@router.post("/users", response_model=UserResponse)
async def create_user(user: UserCreate):
    # password 在 UserCreate 中，但不在 UserResponse 中
    ...
```

### 验证器
```python
from pydantic import field_validator, model_validator

class UserCreate(BaseModel):
    name: str
    password: str
    password_confirm: str

    @field_validator("name")
    @classmethod
    def name_must_not_be_empty(cls, v: str) -> str:
        if not v.strip():
            raise ValueError("Name cannot be empty")
        return v.strip()

    @model_validator(mode="after")
    def passwords_match(self) -> "UserCreate":
        if self.password != self.password_confirm:
            raise ValueError("Passwords do not match")
        return self
```

## 异步处理

### 异步优先
```python
# BAD: 同步函数阻塞事件循环
@router.get("/data")
def get_data():  # 同步
    result = requests.get(url)  # 阻塞!
    return result.json()

# GOOD: 异步函数
@router.get("/data")
async def get_data():
    async with httpx.AsyncClient() as client:
        response = await client.get(url)
        return response.json()
```

### 同步操作放线程池
```python
# 如果必须调用同步代码
from fastapi.concurrency import run_in_threadpool

@router.get("/data")
async def get_data():
    result = await run_in_threadpool(sync_heavy_computation)
    return result
```

### 后台任务
```python
from fastapi import BackgroundTasks

async def send_email(email: str, message: str):
    # 发送邮件的耗时操作
    ...

@router.post("/register")
async def register(
    user: UserCreate,
    background_tasks: BackgroundTasks
):
    # 创建用户
    new_user = await create_user(user)

    # 异步发送欢迎邮件
    background_tasks.add_task(send_email, user.email, "Welcome!")

    return new_user  # 立即响应
```

## 错误处理

### 自定义异常
```python
class AppException(Exception):
    def __init__(self, code: int, message: str):
        self.code = code
        self.message = message

@app.exception_handler(AppException)
async def app_exception_handler(request: Request, exc: AppException):
    return JSONResponse(
        status_code=exc.code,
        content={"error": exc.message}
    )

# 使用
raise AppException(400, "Invalid input")
```

### HTTPException 使用
```python
from fastapi import HTTPException

@router.get("/users/{user_id}")
async def get_user(user_id: int):
    user = await db.get_user(user_id)
    if not user:
        raise HTTPException(
            status_code=404,
            detail="User not found",
            headers={"X-Error": "User not found"}
        )
    return user
```

## 安全

### OAuth2 / JWT
```python
from fastapi.security import OAuth2PasswordBearer

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="token")

async def get_current_user(token: str = Depends(oauth2_scheme)):
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=["HS256"])
        user_id = payload.get("sub")
        if user_id is None:
            raise HTTPException(401, "Invalid token")
    except JWTError:
        raise HTTPException(401, "Invalid token")

    user = await get_user(user_id)
    if user is None:
        raise HTTPException(401, "User not found")
    return user
```

### CORS 配置
```python
from fastapi.middleware.cors import CORSMiddleware

app.add_middleware(
    CORSMiddleware,
    allow_origins=["https://example.com"],  # 不要用 ["*"]
    allow_credentials=True,
    allow_methods=["GET", "POST", "PUT", "DELETE"],
    allow_headers=["Authorization", "Content-Type"],
)
```

### 速率限制
```python
from slowapi import Limiter
from slowapi.util import get_remote_address

limiter = Limiter(key_func=get_remote_address)

@router.post("/login")
@limiter.limit("5/minute")
async def login(request: Request, credentials: LoginRequest):
    ...
```

## 数据库

### 异步 SQLAlchemy
```python
from sqlalchemy.ext.asyncio import AsyncSession, create_async_engine

engine = create_async_engine(
    "postgresql+asyncpg://user:pass@localhost/db",
    pool_size=20,
    max_overflow=10
)

async def get_db() -> AsyncGenerator[AsyncSession, None]:
    async with async_session() as session:
        try:
            yield session
            await session.commit()
        except Exception:
            await session.rollback()
            raise
```

### 避免 N+1 查询
```python
# BAD: N+1 查询
users = await session.execute(select(User))
for user in users.scalars():
    orders = await session.execute(
        select(Order).where(Order.user_id == user.id)
    )

# GOOD: 关联加载
from sqlalchemy.orm import selectinload

stmt = select(User).options(selectinload(User.orders))
users = await session.execute(stmt)
```

## 测试

### TestClient 使用
```python
from fastapi.testclient import TestClient

def test_create_user():
    client = TestClient(app)

    response = client.post(
        "/users",
        json={"name": "test", "email": "test@example.com"}
    )

    assert response.status_code == 201
    assert response.json()["name"] == "test"
```

### 异步测试
```python
import pytest
from httpx import AsyncClient

@pytest.mark.asyncio
async def test_async_endpoint():
    async with AsyncClient(app=app, base_url="http://test") as client:
        response = await client.get("/async-endpoint")
        assert response.status_code == 200
```

### 依赖覆盖
```python
async def mock_get_db():
    # 返回测试数据库会话
    yield test_session

app.dependency_overrides[get_db] = mock_get_db
```
