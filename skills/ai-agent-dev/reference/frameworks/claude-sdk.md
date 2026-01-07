# Claude Agent SDK

Official Anthropic SDK for building production agents.

## Installation

```bash
pip install anthropic
```

## Basic Agent

```python
import anthropic

client = anthropic.Anthropic()

def run_agent(task: str, tools: list[dict]) -> str:
    messages = [{"role": "user", "content": task}]

    while True:
        response = client.messages.create(
            model="claude-sonnet-4-20250514",
            max_tokens=4096,
            tools=tools,
            messages=messages
        )

        # Check if done
        if response.stop_reason == "end_turn":
            return extract_text(response.content)

        # Process tool calls
        if response.stop_reason == "tool_use":
            messages.append({"role": "assistant", "content": response.content})
            tool_results = []

            for block in response.content:
                if block.type == "tool_use":
                    result = execute_tool(block.name, block.input)
                    tool_results.append({
                        "type": "tool_result",
                        "tool_use_id": block.id,
                        "content": result
                    })

            messages.append({"role": "user", "content": tool_results})
```

---

## Tool Definition

```python
tools = [
    {
        "name": "search_web",
        "description": "Search the web for information",
        "input_schema": {
            "type": "object",
            "properties": {
                "query": {
                    "type": "string",
                    "description": "Search query"
                },
                "max_results": {
                    "type": "integer",
                    "description": "Maximum results to return",
                    "default": 5
                }
            },
            "required": ["query"]
        }
    },
    {
        "name": "read_file",
        "description": "Read contents of a file",
        "input_schema": {
            "type": "object",
            "properties": {
                "path": {
                    "type": "string",
                    "description": "File path to read"
                }
            },
            "required": ["path"]
        }
    }
]

def execute_tool(name: str, inputs: dict) -> str:
    if name == "search_web":
        return search_web(inputs["query"], inputs.get("max_results", 5))
    elif name == "read_file":
        return read_file(inputs["path"])
    else:
        return f"Unknown tool: {name}"
```

---

## Streaming Agent

```python
async def run_streaming_agent(task: str, tools: list):
    messages = [{"role": "user", "content": task}]

    while True:
        collected_content = []

        async with client.messages.stream(
            model="claude-sonnet-4-20250514",
            max_tokens=4096,
            tools=tools,
            messages=messages
        ) as stream:
            async for event in stream:
                if event.type == "content_block_delta":
                    if hasattr(event.delta, "text"):
                        print(event.delta.text, end="", flush=True)
                        collected_content.append(event.delta.text)

            response = await stream.get_final_message()

        if response.stop_reason == "end_turn":
            return "".join(collected_content)

        # Handle tool use same as before
        if response.stop_reason == "tool_use":
            messages.append({"role": "assistant", "content": response.content})
            # ... process tools
```

---

## Multi-Turn Conversation

```python
class ConversationAgent:
    def __init__(self, system_prompt: str, tools: list):
        self.client = anthropic.Anthropic()
        self.system = system_prompt
        self.tools = tools
        self.messages = []

    def chat(self, user_input: str) -> str:
        self.messages.append({"role": "user", "content": user_input})

        while True:
            response = self.client.messages.create(
                model="claude-sonnet-4-20250514",
                max_tokens=4096,
                system=self.system,
                tools=self.tools,
                messages=self.messages
            )

            self.messages.append({
                "role": "assistant",
                "content": response.content
            })

            if response.stop_reason == "end_turn":
                return extract_text(response.content)

            if response.stop_reason == "tool_use":
                tool_results = self._process_tools(response.content)
                self.messages.append({
                    "role": "user",
                    "content": tool_results
                })

    def _process_tools(self, content) -> list:
        results = []
        for block in content:
            if block.type == "tool_use":
                result = execute_tool(block.name, block.input)
                results.append({
                    "type": "tool_result",
                    "tool_use_id": block.id,
                    "content": result
                })
        return results
```

---

## Computer Use (Beta)

```python
# Enable computer use tools
computer_tools = [
    {
        "type": "computer_20241022",
        "name": "computer",
        "display_width_px": 1920,
        "display_height_px": 1080,
        "display_number": 1
    },
    {
        "type": "text_editor_20241022",
        "name": "str_replace_editor"
    },
    {
        "type": "bash_20241022",
        "name": "bash"
    }
]

response = client.beta.messages.create(
    model="claude-sonnet-4-20250514",
    max_tokens=4096,
    tools=computer_tools,
    messages=[{"role": "user", "content": "Open browser and search for weather"}],
    betas=["computer-use-2024-10-22"]
)
```

---

## Extended Thinking

```python
# For complex reasoning tasks
response = client.messages.create(
    model="claude-sonnet-4-20250514",
    max_tokens=16000,
    thinking={
        "type": "enabled",
        "budget_tokens": 10000  # Tokens for thinking
    },
    messages=[{
        "role": "user",
        "content": "Solve this complex problem step by step..."
    }]
)

# Access thinking and response
for block in response.content:
    if block.type == "thinking":
        print("Thinking:", block.thinking)
    elif block.type == "text":
        print("Response:", block.text)
```

---

## Error Handling

```python
from anthropic import (
    APIError,
    RateLimitError,
    APIConnectionError
)

def robust_agent_call(messages, tools, max_retries=3):
    for attempt in range(max_retries):
        try:
            return client.messages.create(
                model="claude-sonnet-4-20250514",
                max_tokens=4096,
                tools=tools,
                messages=messages
            )
        except RateLimitError:
            wait_time = 2 ** attempt
            time.sleep(wait_time)
        except APIConnectionError:
            if attempt == max_retries - 1:
                raise
            time.sleep(1)
        except APIError as e:
            # Log and re-raise
            logger.error(f"API error: {e}")
            raise
```

---

## Token Management

```python
def estimate_tokens(text: str) -> int:
    # Rough estimate: 4 chars per token
    return len(text) // 4

class TokenAwareAgent:
    def __init__(self, max_context=100000):
        self.max_context = max_context
        self.messages = []

    def add_message(self, role: str, content: str):
        self.messages.append({"role": role, "content": content})
        self._trim_if_needed()

    def _trim_if_needed(self):
        total = sum(estimate_tokens(m["content"]) for m in self.messages)

        # Keep system + last N messages if over limit
        while total > self.max_context * 0.8 and len(self.messages) > 2:
            removed = self.messages.pop(1)  # Keep first (system context)
            total -= estimate_tokens(removed["content"])
```

---

## Best Practices

### System Prompts

```python
system = """You are a helpful assistant with access to tools.

Guidelines:
1. Use tools when you need external information
2. Think step by step before acting
3. If unsure, ask for clarification
4. Validate inputs before processing

Available tools: {tool_descriptions}
"""
```

### Tool Result Formatting

```python
def format_tool_result(success: bool, data: any, error: str = None) -> str:
    if success:
        return json.dumps({"status": "success", "data": data})
    else:
        return json.dumps({"status": "error", "message": error})
```

### Logging

```python
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("agent")

def logged_tool_call(name: str, inputs: dict) -> str:
    logger.info(f"Tool call: {name} with {inputs}")
    result = execute_tool(name, inputs)
    logger.info(f"Tool result: {result[:100]}...")
    return result
```
