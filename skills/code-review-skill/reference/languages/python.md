# Python Code Review Guidelines

Python 语言特定的代码审查规范。

## 类型注解

### 使用类型提示
```python
# BAD: 无类型信息
def process(data):
    return data.get("name")

# GOOD: 明确类型
def process(data: dict[str, Any]) -> str | None:
    return data.get("name")
```

### 复杂类型使用 TypeAlias
```python
from typing import TypeAlias

# GOOD: 可读的类型别名
UserId: TypeAlias = int
UserMap: TypeAlias = dict[UserId, "User"]

def get_users() -> UserMap:
    ...
```

## 错误处理

### 具体异常类型
```python
# BAD: 捕获所有异常
try:
    do_something()
except Exception:
    pass

# GOOD: 具体异常
try:
    do_something()
except ValueError as e:
    logger.error(f"Invalid value: {e}")
    raise
except ConnectionError as e:
    logger.error(f"Connection failed: {e}")
    return None
```

### 避免裸 raise
```python
# BAD: 丢失上下文
try:
    process()
except SomeError:
    raise OtherError("failed")

# GOOD: 链式异常
try:
    process()
except SomeError as e:
    raise OtherError("failed") from e
```

## 资源管理

### 使用 Context Manager
```python
# BAD: 手动管理资源
f = open("file.txt")
try:
    content = f.read()
finally:
    f.close()

# GOOD: with 语句
with open("file.txt") as f:
    content = f.read()
```

### 自定义 Context Manager
```python
from contextlib import contextmanager

@contextmanager
def timer(name: str):
    start = time.time()
    try:
        yield
    finally:
        print(f"{name}: {time.time() - start:.2f}s")

with timer("process"):
    do_work()
```

## 性能

### 使用生成器处理大数据
```python
# BAD: 全部加载到内存
def read_all_lines(file_path: str) -> list[str]:
    with open(file_path) as f:
        return f.readlines()

# GOOD: 惰性读取
def read_lines(file_path: str) -> Iterator[str]:
    with open(file_path) as f:
        for line in f:
            yield line.strip()
```

### 使用 set/dict 进行查找
```python
# BAD: O(n) 查找
if user_id in user_list:  # list
    ...

# GOOD: O(1) 查找
if user_id in user_set:  # set
    ...
```

### 避免循环内重复计算
```python
# BAD: 每次迭代都计算 len
for i in range(len(items)):
    if i < len(items) / 2:
        ...

# GOOD: 预计算
length = len(items)
half = length // 2
for i in range(length):
    if i < half:
        ...
```

### 字符串拼接
```python
# BAD: 循环内 += 字符串
result = ""
for item in items:
    result += str(item)

# GOOD: join
result = "".join(str(item) for item in items)
```

## 可变默认参数

```python
# BAD: 可变默认参数（经典陷阱）
def append_to(item, target=[]):
    target.append(item)
    return target

# GOOD: 使用 None
def append_to(item, target: list | None = None):
    if target is None:
        target = []
    target.append(item)
    return target
```

## 异步代码

### 避免在 async 函数中阻塞
```python
# BAD: 阻塞调用
async def fetch_data():
    response = requests.get(url)  # 阻塞!
    return response.json()

# GOOD: 使用异步库
async def fetch_data():
    async with aiohttp.ClientSession() as session:
        async with session.get(url) as response:
            return await response.json()
```

### 正确取消任务
```python
# GOOD: 处理取消
async def worker():
    try:
        while True:
            await do_work()
    except asyncio.CancelledError:
        await cleanup()
        raise  # 重新抛出让调用者知道
```

## 数据类

### 使用 dataclass
```python
# BAD: 手写 __init__, __repr__ 等
class User:
    def __init__(self, id, name, email):
        self.id = id
        self.name = name
        self.email = email

# GOOD: dataclass
from dataclasses import dataclass

@dataclass
class User:
    id: int
    name: str
    email: str
```

### 不可变数据使用 frozen
```python
@dataclass(frozen=True)
class Config:
    host: str
    port: int
```

## 导入规范

### 导入顺序
```python
# 1. 标准库
import os
import sys
from pathlib import Path

# 2. 第三方库
import requests
from sqlalchemy import create_engine

# 3. 本地模块
from .models import User
from .utils import helper
```

### 避免 import *
```python
# BAD: 命名空间污染
from module import *

# GOOD: 显式导入
from module import func1, func2
```

## 测试

### 使用 pytest fixtures
```python
@pytest.fixture
def db_connection():
    conn = create_connection()
    yield conn
    conn.close()

def test_query(db_connection):
    result = db_connection.execute("SELECT 1")
    assert result == 1
```

### 参数化测试
```python
@pytest.mark.parametrize("input,expected", [
    ("hello", "HELLO"),
    ("world", "WORLD"),
    ("", ""),
])
def test_uppercase(input, expected):
    assert uppercase(input) == expected
```

## 安全

### 避免 eval/exec
```python
# BAD: 代码注入风险
eval(user_input)

# 如果必须执行，使用 ast.literal_eval
import ast
data = ast.literal_eval(user_input)  # 只接受字面量
```

### 密码处理
```python
# BAD: 明文比较
if password == stored_password:
    ...

# GOOD: 使用 secrets.compare_digest 防时序攻击
import secrets
if secrets.compare_digest(hash(password), stored_hash):
    ...
```

## 工具

```bash
# 格式化
ruff format .

# Lint
ruff check .

# 类型检查
mypy .

# 安全扫描
bandit -r .
```
