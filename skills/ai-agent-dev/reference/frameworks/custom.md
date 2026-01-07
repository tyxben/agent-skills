# Custom Agent Framework

Build agents from scratch with minimal dependencies.

## Why Custom?

- Full control over behavior
- Minimal dependencies
- Optimized for specific use case
- Deep understanding of internals

---

## Core Components

```
┌─────────────────────────────────────────┐
│              Agent Core                  │
├─────────────────────────────────────────┤
│  ┌─────────┐  ┌─────────┐  ┌─────────┐  │
│  │  LLM    │  │ Tools   │  │ Memory  │  │
│  │ Client  │  │ Manager │  │  Store  │  │
│  └─────────┘  └─────────┘  └─────────┘  │
├─────────────────────────────────────────┤
│              Orchestrator                │
│    (Loop, Planning, Error Handling)     │
└─────────────────────────────────────────┘
```

---

## Basic Agent

```python
import json
from dataclasses import dataclass
from typing import Callable, Any
import anthropic

@dataclass
class Tool:
    name: str
    description: str
    parameters: dict
    function: Callable

class Agent:
    def __init__(self, system_prompt: str):
        self.client = anthropic.Anthropic()
        self.system = system_prompt
        self.tools: dict[str, Tool] = {}
        self.messages = []

    def add_tool(self, tool: Tool):
        self.tools[tool.name] = tool

    def run(self, task: str, max_iterations: int = 10) -> str:
        self.messages = [{"role": "user", "content": task}]

        for _ in range(max_iterations):
            response = self._call_llm()

            if response.stop_reason == "end_turn":
                return self._extract_text(response)

            if response.stop_reason == "tool_use":
                self._handle_tools(response)

        return "Max iterations reached"

    def _call_llm(self):
        return self.client.messages.create(
            model="claude-sonnet-4-20250514",
            max_tokens=4096,
            system=self.system,
            tools=self._format_tools(),
            messages=self.messages
        )

    def _format_tools(self) -> list:
        return [
            {
                "name": t.name,
                "description": t.description,
                "input_schema": t.parameters
            }
            for t in self.tools.values()
        ]

    def _handle_tools(self, response):
        self.messages.append({
            "role": "assistant",
            "content": response.content
        })

        results = []
        for block in response.content:
            if block.type == "tool_use":
                tool = self.tools.get(block.name)
                if tool:
                    result = tool.function(**block.input)
                else:
                    result = f"Unknown tool: {block.name}"

                results.append({
                    "type": "tool_result",
                    "tool_use_id": block.id,
                    "content": str(result)
                })

        self.messages.append({"role": "user", "content": results})

    def _extract_text(self, response) -> str:
        for block in response.content:
            if hasattr(block, "text"):
                return block.text
        return ""
```

---

## Tool System

```python
from typing import Any, get_type_hints
import inspect

def create_tool(func: Callable) -> Tool:
    """Auto-generate tool from function signature."""
    hints = get_type_hints(func)
    sig = inspect.signature(func)

    parameters = {
        "type": "object",
        "properties": {},
        "required": []
    }

    for name, param in sig.parameters.items():
        param_type = hints.get(name, str)
        json_type = python_to_json_type(param_type)

        parameters["properties"][name] = {
            "type": json_type,
            "description": f"Parameter {name}"
        }

        if param.default == inspect.Parameter.empty:
            parameters["required"].append(name)

    return Tool(
        name=func.__name__,
        description=func.__doc__ or "",
        parameters=parameters,
        function=func
    )

def python_to_json_type(py_type) -> str:
    mapping = {
        str: "string",
        int: "integer",
        float: "number",
        bool: "boolean",
        list: "array",
        dict: "object"
    }
    return mapping.get(py_type, "string")

# Usage
@create_tool
def search_web(query: str, max_results: int = 5) -> str:
    """Search the web for information."""
    return f"Results for {query}"
```

---

## Memory System

```python
from abc import ABC, abstractmethod
from collections import deque
import json

class Memory(ABC):
    @abstractmethod
    def add(self, key: str, value: Any): pass

    @abstractmethod
    def get(self, key: str) -> Any: pass

    @abstractmethod
    def search(self, query: str) -> list: pass

class ConversationMemory(Memory):
    """Short-term conversation buffer."""

    def __init__(self, max_turns: int = 20):
        self.buffer = deque(maxlen=max_turns)

    def add(self, key: str, value: Any):
        self.buffer.append({"role": key, "content": value})

    def get(self, key: str = None) -> list:
        return list(self.buffer)

    def search(self, query: str) -> list:
        return [m for m in self.buffer if query.lower() in str(m).lower()]

class VectorMemory(Memory):
    """Long-term semantic memory."""

    def __init__(self, embedding_fn: Callable):
        self.embedding_fn = embedding_fn
        self.vectors = []
        self.documents = []

    def add(self, key: str, value: Any):
        embedding = self.embedding_fn(str(value))
        self.vectors.append(embedding)
        self.documents.append({"key": key, "value": value})

    def get(self, key: str) -> Any:
        for doc in self.documents:
            if doc["key"] == key:
                return doc["value"]
        return None

    def search(self, query: str, top_k: int = 5) -> list:
        query_vec = self.embedding_fn(query)
        scores = [cosine_similarity(query_vec, v) for v in self.vectors]
        indices = sorted(range(len(scores)), key=lambda i: -scores[i])[:top_k]
        return [self.documents[i] for i in indices]

def cosine_similarity(a: list, b: list) -> float:
    dot = sum(x * y for x, y in zip(a, b))
    norm_a = sum(x * x for x in a) ** 0.5
    norm_b = sum(x * x for x in b) ** 0.5
    return dot / (norm_a * norm_b) if norm_a and norm_b else 0
```

---

## Planning Agent

```python
class PlanningAgent(Agent):
    """Agent that plans before executing."""

    def run(self, task: str) -> str:
        # Phase 1: Planning
        plan = self._create_plan(task)
        print(f"Plan:\n{plan}")

        # Phase 2: Execute each step
        results = []
        for step in self._parse_plan(plan):
            result = self._execute_step(step)
            results.append(result)

        # Phase 3: Synthesize
        return self._synthesize(task, results)

    def _create_plan(self, task: str) -> str:
        response = self.client.messages.create(
            model="claude-sonnet-4-20250514",
            max_tokens=2048,
            messages=[{
                "role": "user",
                "content": f"""Create a step-by-step plan for this task:
{task}

Format each step as:
1. [Action]: [Description]
2. [Action]: [Description]
..."""
            }]
        )
        return response.content[0].text

    def _parse_plan(self, plan: str) -> list[str]:
        lines = plan.strip().split('\n')
        return [l for l in lines if l.strip() and l[0].isdigit()]

    def _execute_step(self, step: str) -> str:
        # Run step with tools
        return super().run(f"Execute this step: {step}", max_iterations=5)

    def _synthesize(self, task: str, results: list) -> str:
        response = self.client.messages.create(
            model="claude-sonnet-4-20250514",
            max_tokens=2048,
            messages=[{
                "role": "user",
                "content": f"""Original task: {task}

Step results:
{chr(10).join(f'{i+1}. {r}' for i, r in enumerate(results))}

Provide a final summary and answer."""
            }]
        )
        return response.content[0].text
```

---

## Reflexion Agent

```python
class ReflexionAgent(Agent):
    """Agent that learns from mistakes."""

    def __init__(self, system_prompt: str):
        super().__init__(system_prompt)
        self.reflections = []

    def run(self, task: str, max_attempts: int = 3) -> str:
        for attempt in range(max_attempts):
            # Include past reflections
            context = self._build_context(task)
            result = super().run(context)

            # Evaluate result
            evaluation = self._evaluate(task, result)

            if evaluation["success"]:
                return result

            # Reflect on failure
            reflection = self._reflect(task, result, evaluation["feedback"])
            self.reflections.append(reflection)

        return result  # Best attempt

    def _build_context(self, task: str) -> str:
        if not self.reflections:
            return task

        reflection_text = "\n".join(
            f"- {r}" for r in self.reflections[-3:]  # Last 3
        )
        return f"""{task}

Learn from previous attempts:
{reflection_text}"""

    def _evaluate(self, task: str, result: str) -> dict:
        response = self.client.messages.create(
            model="claude-sonnet-4-20250514",
            max_tokens=1024,
            messages=[{
                "role": "user",
                "content": f"""Task: {task}
Result: {result}

Evaluate if this result successfully completes the task.
Reply with JSON: {{"success": true/false, "feedback": "..."}}"""
            }]
        )
        return json.loads(response.content[0].text)

    def _reflect(self, task: str, result: str, feedback: str) -> str:
        response = self.client.messages.create(
            model="claude-sonnet-4-20250514",
            max_tokens=512,
            messages=[{
                "role": "user",
                "content": f"""Task: {task}
Result: {result}
Feedback: {feedback}

What went wrong and how should the approach change?
Reply in one sentence."""
            }]
        )
        return response.content[0].text
```

---

## Async Agent

```python
import asyncio
from anthropic import AsyncAnthropic

class AsyncAgent:
    def __init__(self, system_prompt: str):
        self.client = AsyncAnthropic()
        self.system = system_prompt
        self.tools = {}

    async def run(self, task: str) -> str:
        messages = [{"role": "user", "content": task}]

        while True:
            response = await self.client.messages.create(
                model="claude-sonnet-4-20250514",
                max_tokens=4096,
                system=self.system,
                tools=self._format_tools(),
                messages=messages
            )

            if response.stop_reason == "end_turn":
                return self._extract_text(response)

            if response.stop_reason == "tool_use":
                messages.append({
                    "role": "assistant",
                    "content": response.content
                })

                # Execute tools concurrently
                tasks = []
                for block in response.content:
                    if block.type == "tool_use":
                        tasks.append(self._execute_tool_async(block))

                results = await asyncio.gather(*tasks)

                messages.append({
                    "role": "user",
                    "content": results
                })

    async def _execute_tool_async(self, block) -> dict:
        tool = self.tools.get(block.name)
        if tool and asyncio.iscoroutinefunction(tool.function):
            result = await tool.function(**block.input)
        elif tool:
            result = tool.function(**block.input)
        else:
            result = f"Unknown tool: {block.name}"

        return {
            "type": "tool_result",
            "tool_use_id": block.id,
            "content": str(result)
        }

# Usage
async def main():
    agent = AsyncAgent("You are a helpful assistant.")
    result = await agent.run("Search for news about AI")
    print(result)

asyncio.run(main())
```

---

## Best Practices

### Error Recovery

```python
def run_with_recovery(self, task: str) -> str:
    try:
        return self.run(task)
    except anthropic.RateLimitError:
        time.sleep(60)
        return self.run(task)
    except Exception as e:
        # Fallback to simpler approach
        return self._fallback_response(task, str(e))
```

### Logging

```python
import logging

class LoggedAgent(Agent):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.logger = logging.getLogger(self.__class__.__name__)

    def _call_llm(self):
        self.logger.info(f"Calling LLM with {len(self.messages)} messages")
        response = super()._call_llm()
        self.logger.info(f"Response: {response.stop_reason}")
        return response
```

### Testing

```python
class MockLLMClient:
    def __init__(self, responses: list):
        self.responses = iter(responses)

    def messages_create(self, **kwargs):
        return next(self.responses)

def test_agent():
    agent = Agent("test")
    agent.client = MockLLMClient([
        MockResponse(stop_reason="end_turn", content="Done")
    ])
    result = agent.run("test task")
    assert result == "Done"
```
