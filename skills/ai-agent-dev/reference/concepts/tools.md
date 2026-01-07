# Tool Design

Best practices for designing and implementing agent tools.

## Tool Anatomy

```python
{
    "name": "tool_name",           # Unique identifier
    "description": "What it does", # Used by LLM to decide when to use
    "input_schema": {              # JSON Schema for parameters
        "type": "object",
        "properties": {...},
        "required": [...]
    }
}
```

---

## Design Principles

### 1. Single Responsibility

```python
# Good: One clear purpose
@tool
def search_web(query: str) -> str:
    """Search the web and return relevant results."""
    pass

@tool
def read_webpage(url: str) -> str:
    """Read and extract content from a webpage."""
    pass

# Bad: Multiple responsibilities
@tool
def search_and_read(query: str, also_summarize: bool) -> str:
    """Search web, read pages, and optionally summarize."""
    pass
```

### 2. Clear Descriptions

```python
# Good: Specific, actionable
@tool
def calculate(expression: str) -> float:
    """Evaluate a mathematical expression.
    Supports +, -, *, /, ^, sqrt(), sin(), cos().
    Example: '2 + 3 * 4' returns 14."""
    pass

# Bad: Vague
@tool
def math(x: str) -> str:
    """Do math stuff."""
    pass
```

### 3. Typed Parameters

```python
from typing import Literal, Optional

@tool
def send_email(
    to: str,
    subject: str,
    body: str,
    priority: Literal["low", "normal", "high"] = "normal",
    cc: Optional[list[str]] = None
) -> dict:
    """Send an email to specified recipient."""
    pass
```

---

## Common Tool Categories

### Information Retrieval

```python
@tool
def search_web(query: str, max_results: int = 5) -> list[dict]:
    """Search the web for information."""
    pass

@tool
def read_file(path: str) -> str:
    """Read contents of a file."""
    pass

@tool
def query_database(sql: str) -> list[dict]:
    """Execute SQL query and return results."""
    pass
```

### Actions

```python
@tool
def send_message(channel: str, message: str) -> bool:
    """Send message to a channel."""
    pass

@tool
def create_file(path: str, content: str) -> bool:
    """Create a new file with content."""
    pass

@tool
def execute_code(code: str, language: str) -> dict:
    """Execute code in sandboxed environment."""
    pass
```

### Computation

```python
@tool
def calculate(expression: str) -> float:
    """Evaluate mathematical expression."""
    pass

@tool
def convert_units(value: float, from_unit: str, to_unit: str) -> float:
    """Convert between units."""
    pass
```

---

## Error Handling

```python
from dataclasses import dataclass
from typing import Union

@dataclass
class ToolResult:
    success: bool
    data: any = None
    error: str = None

def safe_tool(func):
    """Decorator for safe tool execution."""
    def wrapper(*args, **kwargs) -> str:
        try:
            result = func(*args, **kwargs)
            return json.dumps(ToolResult(True, result).__dict__)
        except ValueError as e:
            return json.dumps(ToolResult(False, error=f"Invalid input: {e}").__dict__)
        except PermissionError as e:
            return json.dumps(ToolResult(False, error=f"Permission denied: {e}").__dict__)
        except Exception as e:
            return json.dumps(ToolResult(False, error=f"Error: {e}").__dict__)
    return wrapper

@safe_tool
def read_file(path: str) -> str:
    with open(path) as f:
        return f.read()
```

---

## Input Validation

```python
from pydantic import BaseModel, validator, Field

class SearchInput(BaseModel):
    query: str = Field(..., min_length=1, max_length=200)
    max_results: int = Field(default=5, ge=1, le=20)

    @validator('query')
    def sanitize_query(cls, v):
        # Remove potential injection
        return v.replace('"', '').replace("'", "")

def search_tool(inputs: dict) -> str:
    # Validate
    validated = SearchInput(**inputs)
    # Execute
    return search(validated.query, validated.max_results)
```

---

## Async Tools

```python
import asyncio
import aiohttp

async def search_web_async(query: str) -> list[dict]:
    """Async web search."""
    async with aiohttp.ClientSession() as session:
        async with session.get(f"https://api.search.com?q={query}") as resp:
            return await resp.json()

async def parallel_search(queries: list[str]) -> list[list[dict]]:
    """Execute multiple searches in parallel."""
    tasks = [search_web_async(q) for q in queries]
    return await asyncio.gather(*tasks)
```

---

## Tool Composition

```python
class ComposedTool:
    """Chain multiple tools together."""

    def __init__(self, tools: list[Callable]):
        self.tools = tools

    def run(self, initial_input: any) -> any:
        result = initial_input
        for tool in self.tools:
            result = tool(result)
        return result

# Example: Search → Read → Summarize
research_pipeline = ComposedTool([
    lambda q: search_web(q)[0]["url"],  # Get first URL
    lambda url: read_webpage(url),       # Read content
    lambda text: summarize(text)         # Summarize
])
```

---

## Permission Scoping

```python
from enum import Enum

class Permission(Enum):
    READ = "read"
    WRITE = "write"
    EXECUTE = "execute"
    NETWORK = "network"

class ToolRegistry:
    def __init__(self):
        self.tools = {}
        self.permissions = {}

    def register(self, tool: Callable, permissions: list[Permission]):
        self.tools[tool.__name__] = tool
        self.permissions[tool.__name__] = permissions

    def get_allowed_tools(self, granted: list[Permission]) -> list:
        return [
            t for name, t in self.tools.items()
            if all(p in granted for p in self.permissions[name])
        ]

# Usage
registry = ToolRegistry()
registry.register(read_file, [Permission.READ])
registry.register(write_file, [Permission.WRITE])
registry.register(execute_code, [Permission.EXECUTE])
registry.register(search_web, [Permission.NETWORK])

# Agent with limited permissions
safe_tools = registry.get_allowed_tools([Permission.READ, Permission.NETWORK])
```

---

## Rate Limiting

```python
import time
from functools import wraps

def rate_limit(calls: int, period: int):
    """Limit tool calls per time period."""
    timestamps = []

    def decorator(func):
        @wraps(func)
        def wrapper(*args, **kwargs):
            now = time.time()

            # Remove old timestamps
            while timestamps and now - timestamps[0] > period:
                timestamps.pop(0)

            if len(timestamps) >= calls:
                wait = period - (now - timestamps[0])
                raise Exception(f"Rate limited. Wait {wait:.1f}s")

            timestamps.append(now)
            return func(*args, **kwargs)

        return wrapper
    return decorator

@rate_limit(calls=10, period=60)
def api_call(endpoint: str) -> dict:
    """Rate-limited API call."""
    pass
```

---

## Testing Tools

```python
import pytest

def test_search_tool():
    result = search_web("test query")

    assert isinstance(result, list)
    assert len(result) <= 5
    assert all("url" in r for r in result)

def test_search_tool_empty_query():
    with pytest.raises(ValueError):
        search_web("")

def test_search_tool_injection():
    # Should sanitize dangerous input
    result = search_web("'; DROP TABLE users;--")
    assert "DROP" not in str(result)

# Mock external services
@pytest.fixture
def mock_api(monkeypatch):
    def mock_get(*args, **kwargs):
        return {"results": [{"url": "http://test.com"}]}
    monkeypatch.setattr("requests.get", mock_get)

def test_with_mock(mock_api):
    result = search_web("test")
    assert result[0]["url"] == "http://test.com"
```
