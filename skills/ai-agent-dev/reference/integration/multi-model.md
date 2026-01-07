# Multi-Model Agent Development

Building agents that work with multiple LLM providers.

## Why Multi-Model?

- **Cost optimization**: Use cheaper models for simple tasks
- **Capability matching**: Different models excel at different tasks
- **Redundancy**: Fallback when one provider is down
- **Compliance**: Use local/regional models for data privacy

---

## Unified Interface

### Abstract LLM Client

```python
from abc import ABC, abstractmethod
from dataclasses import dataclass
from typing import Any

@dataclass
class Message:
    role: str  # "user", "assistant", "system"
    content: str

@dataclass
class ToolCall:
    id: str
    name: str
    arguments: dict

@dataclass
class LLMResponse:
    content: str
    tool_calls: list[ToolCall] | None = None
    stop_reason: str = "end_turn"
    usage: dict | None = None

class BaseLLM(ABC):
    @abstractmethod
    def chat(self, messages: list[Message], tools: list[dict] = None) -> LLMResponse:
        pass

    @abstractmethod
    async def chat_async(self, messages: list[Message], tools: list[dict] = None) -> LLMResponse:
        pass
```

---

## OpenAI Integration

### Basic Client

```python
from openai import OpenAI

class OpenAILLM(BaseLLM):
    def __init__(self, model: str = "gpt-4o"):
        self.client = OpenAI()
        self.model = model

    def chat(self, messages: list[Message], tools: list[dict] = None) -> LLMResponse:
        # Convert to OpenAI format
        oai_messages = [{"role": m.role, "content": m.content} for m in messages]

        # Convert tools to OpenAI format
        oai_tools = None
        if tools:
            oai_tools = [
                {
                    "type": "function",
                    "function": {
                        "name": t["name"],
                        "description": t["description"],
                        "parameters": t["input_schema"]
                    }
                }
                for t in tools
            ]

        response = self.client.chat.completions.create(
            model=self.model,
            messages=oai_messages,
            tools=oai_tools
        )

        msg = response.choices[0].message

        # Parse tool calls
        tool_calls = None
        if msg.tool_calls:
            tool_calls = [
                ToolCall(
                    id=tc.id,
                    name=tc.function.name,
                    arguments=json.loads(tc.function.arguments)
                )
                for tc in msg.tool_calls
            ]

        return LLMResponse(
            content=msg.content or "",
            tool_calls=tool_calls,
            stop_reason="tool_use" if tool_calls else "end_turn",
            usage={
                "input_tokens": response.usage.prompt_tokens,
                "output_tokens": response.usage.completion_tokens
            }
        )
```

### OpenAI Assistants API

```python
from openai import OpenAI

class OpenAIAssistant:
    """Use OpenAI Assistants for stateful agents."""

    def __init__(self, name: str, instructions: str, tools: list[dict]):
        self.client = OpenAI()

        # Create assistant
        self.assistant = self.client.beta.assistants.create(
            name=name,
            instructions=instructions,
            model="gpt-4o",
            tools=self._convert_tools(tools)
        )

        # Create thread for conversation
        self.thread = self.client.beta.threads.create()

    def _convert_tools(self, tools: list[dict]) -> list:
        return [
            {
                "type": "function",
                "function": {
                    "name": t["name"],
                    "description": t["description"],
                    "parameters": t["input_schema"]
                }
            }
            for t in tools
        ]

    def run(self, user_input: str, tool_executor) -> str:
        # Add message
        self.client.beta.threads.messages.create(
            thread_id=self.thread.id,
            role="user",
            content=user_input
        )

        # Run assistant
        run = self.client.beta.threads.runs.create(
            thread_id=self.thread.id,
            assistant_id=self.assistant.id
        )

        # Poll for completion
        while True:
            run = self.client.beta.threads.runs.retrieve(
                thread_id=self.thread.id,
                run_id=run.id
            )

            if run.status == "completed":
                break
            elif run.status == "requires_action":
                # Handle tool calls
                tool_outputs = []
                for call in run.required_action.submit_tool_outputs.tool_calls:
                    result = tool_executor(call.function.name, json.loads(call.function.arguments))
                    tool_outputs.append({
                        "tool_call_id": call.id,
                        "output": str(result)
                    })

                self.client.beta.threads.runs.submit_tool_outputs(
                    thread_id=self.thread.id,
                    run_id=run.id,
                    tool_outputs=tool_outputs
                )
            elif run.status == "failed":
                raise Exception(f"Run failed: {run.last_error}")

            time.sleep(0.5)

        # Get response
        messages = self.client.beta.threads.messages.list(thread_id=self.thread.id)
        return messages.data[0].content[0].text.value
```

---

## Google Gemini

```python
import google.generativeai as genai

class GeminiLLM(BaseLLM):
    def __init__(self, model: str = "gemini-pro"):
        genai.configure(api_key=os.environ["GOOGLE_API_KEY"])
        self.model = genai.GenerativeModel(model)

    def chat(self, messages: list[Message], tools: list[dict] = None) -> LLMResponse:
        # Convert messages
        history = []
        for msg in messages[:-1]:
            role = "user" if msg.role == "user" else "model"
            history.append({"role": role, "parts": [msg.content]})

        chat = self.model.start_chat(history=history)

        # Convert tools to Gemini format
        gemini_tools = None
        if tools:
            gemini_tools = [
                genai.protos.Tool(
                    function_declarations=[
                        genai.protos.FunctionDeclaration(
                            name=t["name"],
                            description=t["description"],
                            parameters=self._convert_schema(t["input_schema"])
                        )
                        for t in tools
                    ]
                )
            ]

        response = chat.send_message(
            messages[-1].content,
            tools=gemini_tools
        )

        # Parse response
        tool_calls = None
        content = ""

        for part in response.parts:
            if hasattr(part, "text"):
                content += part.text
            elif hasattr(part, "function_call"):
                fc = part.function_call
                tool_calls = tool_calls or []
                tool_calls.append(ToolCall(
                    id=str(len(tool_calls)),
                    name=fc.name,
                    arguments=dict(fc.args)
                ))

        return LLMResponse(
            content=content,
            tool_calls=tool_calls,
            stop_reason="tool_use" if tool_calls else "end_turn"
        )

    def _convert_schema(self, schema: dict):
        # Convert JSON Schema to Gemini format
        return genai.protos.Schema(
            type=genai.protos.Type.OBJECT,
            properties={
                k: genai.protos.Schema(type=self._get_type(v.get("type")))
                for k, v in schema.get("properties", {}).items()
            },
            required=schema.get("required", [])
        )

    def _get_type(self, json_type: str):
        mapping = {
            "string": genai.protos.Type.STRING,
            "integer": genai.protos.Type.INTEGER,
            "number": genai.protos.Type.NUMBER,
            "boolean": genai.protos.Type.BOOLEAN,
            "array": genai.protos.Type.ARRAY,
            "object": genai.protos.Type.OBJECT
        }
        return mapping.get(json_type, genai.protos.Type.STRING)
```

---

## Open Source Models

### Ollama (Local)

```python
import requests

class OllamaLLM(BaseLLM):
    """Run models locally with Ollama."""

    def __init__(self, model: str = "llama3", base_url: str = "http://localhost:11434"):
        self.model = model
        self.base_url = base_url

    def chat(self, messages: list[Message], tools: list[dict] = None) -> LLMResponse:
        payload = {
            "model": self.model,
            "messages": [{"role": m.role, "content": m.content} for m in messages],
            "stream": False
        }

        # Ollama tool support (if model supports it)
        if tools:
            payload["tools"] = [
                {
                    "type": "function",
                    "function": {
                        "name": t["name"],
                        "description": t["description"],
                        "parameters": t["input_schema"]
                    }
                }
                for t in tools
            ]

        response = requests.post(
            f"{self.base_url}/api/chat",
            json=payload
        )
        data = response.json()

        tool_calls = None
        if data.get("message", {}).get("tool_calls"):
            tool_calls = [
                ToolCall(
                    id=str(i),
                    name=tc["function"]["name"],
                    arguments=tc["function"]["arguments"]
                )
                for i, tc in enumerate(data["message"]["tool_calls"])
            ]

        return LLMResponse(
            content=data["message"]["content"],
            tool_calls=tool_calls,
            stop_reason="tool_use" if tool_calls else "end_turn"
        )

# Usage
# First: ollama pull llama3
# Then: ollama serve
llm = OllamaLLM("llama3")
```

### vLLM (High Performance)

```python
from openai import OpenAI

class VLLMClient(BaseLLM):
    """Use vLLM with OpenAI-compatible API."""

    def __init__(self, model: str, base_url: str = "http://localhost:8000/v1"):
        self.client = OpenAI(base_url=base_url, api_key="dummy")
        self.model = model

    def chat(self, messages: list[Message], tools: list[dict] = None) -> LLMResponse:
        oai_messages = [{"role": m.role, "content": m.content} for m in messages]

        response = self.client.chat.completions.create(
            model=self.model,
            messages=oai_messages
        )

        return LLMResponse(
            content=response.choices[0].message.content,
            stop_reason="end_turn"
        )

# Start vLLM server:
# python -m vllm.entrypoints.openai.api_server --model meta-llama/Llama-3-8b-chat-hf
```

### LiteLLM (Universal Wrapper)

```python
import litellm

class LiteLLMClient(BaseLLM):
    """Universal wrapper for 100+ LLM providers."""

    def __init__(self, model: str):
        # model format: "provider/model-name"
        # e.g., "openai/gpt-4o", "anthropic/claude-3-opus", "ollama/llama3"
        self.model = model

    def chat(self, messages: list[Message], tools: list[dict] = None) -> LLMResponse:
        response = litellm.completion(
            model=self.model,
            messages=[{"role": m.role, "content": m.content} for m in messages],
            tools=[
                {
                    "type": "function",
                    "function": {
                        "name": t["name"],
                        "description": t["description"],
                        "parameters": t["input_schema"]
                    }
                }
                for t in tools
            ] if tools else None
        )

        msg = response.choices[0].message

        tool_calls = None
        if msg.tool_calls:
            tool_calls = [
                ToolCall(
                    id=tc.id,
                    name=tc.function.name,
                    arguments=json.loads(tc.function.arguments)
                )
                for tc in msg.tool_calls
            ]

        return LLMResponse(
            content=msg.content or "",
            tool_calls=tool_calls,
            stop_reason="tool_use" if tool_calls else "end_turn"
        )

# pip install litellm
# Supports: OpenAI, Anthropic, Google, Azure, AWS Bedrock, Ollama, etc.
```

---

## China Models (国内模型)

### Qwen (通义千问)

```python
from openai import OpenAI

class QwenLLM(BaseLLM):
    def __init__(self, model: str = "qwen-plus"):
        self.client = OpenAI(
            api_key=os.environ["DASHSCOPE_API_KEY"],
            base_url="https://dashscope.aliyuncs.com/compatible-mode/v1"
        )
        self.model = model

    def chat(self, messages: list[Message], tools: list[dict] = None) -> LLMResponse:
        oai_messages = [{"role": m.role, "content": m.content} for m in messages]

        oai_tools = None
        if tools:
            oai_tools = [
                {
                    "type": "function",
                    "function": {
                        "name": t["name"],
                        "description": t["description"],
                        "parameters": t["input_schema"]
                    }
                }
                for t in tools
            ]

        response = self.client.chat.completions.create(
            model=self.model,
            messages=oai_messages,
            tools=oai_tools
        )

        msg = response.choices[0].message

        tool_calls = None
        if msg.tool_calls:
            tool_calls = [
                ToolCall(
                    id=tc.id,
                    name=tc.function.name,
                    arguments=json.loads(tc.function.arguments)
                )
                for tc in msg.tool_calls
            ]

        return LLMResponse(
            content=msg.content or "",
            tool_calls=tool_calls,
            stop_reason="tool_use" if tool_calls else "end_turn"
        )
```

### Deepseek

```python
class DeepseekLLM(BaseLLM):
    def __init__(self, model: str = "deepseek-chat"):
        self.client = OpenAI(
            api_key=os.environ["DEEPSEEK_API_KEY"],
            base_url="https://api.deepseek.com/v1"
        )
        self.model = model

    def chat(self, messages: list[Message], tools: list[dict] = None) -> LLMResponse:
        # Same as OpenAI format
        oai_messages = [{"role": m.role, "content": m.content} for m in messages]

        response = self.client.chat.completions.create(
            model=self.model,
            messages=oai_messages
        )

        return LLMResponse(
            content=response.choices[0].message.content,
            stop_reason="end_turn"
        )
```

### Zhipu (智谱清言)

```python
from zhipuai import ZhipuAI

class ZhipuLLM(BaseLLM):
    def __init__(self, model: str = "glm-4"):
        self.client = ZhipuAI(api_key=os.environ["ZHIPU_API_KEY"])
        self.model = model

    def chat(self, messages: list[Message], tools: list[dict] = None) -> LLMResponse:
        zhipu_messages = [{"role": m.role, "content": m.content} for m in messages]

        zhipu_tools = None
        if tools:
            zhipu_tools = [
                {
                    "type": "function",
                    "function": {
                        "name": t["name"],
                        "description": t["description"],
                        "parameters": t["input_schema"]
                    }
                }
                for t in tools
            ]

        response = self.client.chat.completions.create(
            model=self.model,
            messages=zhipu_messages,
            tools=zhipu_tools
        )

        msg = response.choices[0].message

        tool_calls = None
        if msg.tool_calls:
            tool_calls = [
                ToolCall(
                    id=tc.id,
                    name=tc.function.name,
                    arguments=json.loads(tc.function.arguments)
                )
                for tc in msg.tool_calls
            ]

        return LLMResponse(
            content=msg.content or "",
            tool_calls=tool_calls,
            stop_reason="tool_use" if tool_calls else "end_turn"
        )
```

---

## Model Router

### Task-Based Routing

```python
class ModelRouter:
    """Route tasks to optimal models."""

    def __init__(self):
        self.models = {
            "powerful": ClaudeLLM("claude-sonnet-4-20250514"),
            "fast": OpenAILLM("gpt-4o-mini"),
            "cheap": OllamaLLM("llama3"),
            "coding": DeepseekLLM("deepseek-coder"),
            "chinese": QwenLLM("qwen-plus")
        }

        self.routing_rules = {
            "complex_reasoning": "powerful",
            "simple_qa": "fast",
            "batch_processing": "cheap",
            "code_generation": "coding",
            "chinese_content": "chinese"
        }

    def classify_task(self, task: str) -> str:
        """Classify task type using a small model."""
        classifier = self.models["fast"]

        response = classifier.chat([
            Message("user", f"""Classify this task into one category:
- complex_reasoning: Complex analysis, multi-step reasoning
- simple_qa: Simple questions, factual answers
- batch_processing: High volume, cost-sensitive
- code_generation: Programming tasks
- chinese_content: Chinese language tasks

Task: {task}

Reply with just the category name.""")
        ])

        category = response.content.strip().lower()
        return category if category in self.routing_rules else "fast"

    def route(self, task: str) -> BaseLLM:
        """Get optimal model for task."""
        category = self.classify_task(task)
        model_key = self.routing_rules.get(category, "fast")
        return self.models[model_key]

    def run(self, task: str, messages: list[Message], tools: list[dict] = None) -> LLMResponse:
        model = self.route(task)
        return model.chat(messages, tools)
```

### Cascading (Fallback Chain)

```python
class CascadingLLM(BaseLLM):
    """Try models in order, fallback on failure."""

    def __init__(self, models: list[BaseLLM]):
        self.models = models

    def chat(self, messages: list[Message], tools: list[dict] = None) -> LLMResponse:
        last_error = None

        for model in self.models:
            try:
                return model.chat(messages, tools)
            except Exception as e:
                last_error = e
                continue

        raise Exception(f"All models failed. Last error: {last_error}")

# Usage: Try Claude first, fallback to GPT, then local
llm = CascadingLLM([
    ClaudeLLM("claude-sonnet-4-20250514"),
    OpenAILLM("gpt-4o"),
    OllamaLLM("llama3")
])
```

### Cost-Aware Routing

```python
@dataclass
class ModelConfig:
    client: BaseLLM
    cost_per_1k_input: float
    cost_per_1k_output: float
    quality_score: float  # 0-1

class CostAwareRouter:
    def __init__(self, models: dict[str, ModelConfig], budget_per_day: float):
        self.models = models
        self.budget = budget_per_day
        self.daily_spend = 0.0

    def select_model(self, estimated_tokens: int, min_quality: float = 0.7) -> BaseLLM:
        """Select cheapest model meeting quality threshold."""
        eligible = [
            (name, cfg) for name, cfg in self.models.items()
            if cfg.quality_score >= min_quality
        ]

        if not eligible:
            # Fallback to highest quality
            name, cfg = max(self.models.items(), key=lambda x: x[1].quality_score)
            return cfg.client

        # Sort by cost
        eligible.sort(key=lambda x: x[1].cost_per_1k_input + x[1].cost_per_1k_output)

        # Check budget
        name, cfg = eligible[0]
        estimated_cost = (estimated_tokens / 1000) * (cfg.cost_per_1k_input + cfg.cost_per_1k_output)

        if self.daily_spend + estimated_cost > self.budget:
            # Over budget, use cheapest regardless of quality
            cheapest = min(self.models.items(), key=lambda x: x[1].cost_per_1k_input)
            return cheapest[1].client

        return cfg.client

    def record_usage(self, input_tokens: int, output_tokens: int, model_name: str):
        cfg = self.models[model_name]
        cost = (input_tokens / 1000) * cfg.cost_per_1k_input + \
               (output_tokens / 1000) * cfg.cost_per_1k_output
        self.daily_spend += cost
```

---

## Multi-Model Agent

```python
class MultiModelAgent:
    """Agent that uses different models for different tasks."""

    def __init__(self, router: ModelRouter):
        self.router = router
        self.messages = []
        self.tools = []

    def add_tool(self, tool: dict):
        self.tools.append(tool)

    def run(self, task: str) -> str:
        self.messages = [Message("user", task)]

        while True:
            # Select model based on current context
            model = self.router.route(task)

            response = model.chat(self.messages, self.tools)

            if response.stop_reason == "end_turn":
                return response.content

            if response.tool_calls:
                # Add assistant message
                self.messages.append(Message("assistant", response.content))

                # Execute tools
                for tc in response.tool_calls:
                    result = self._execute_tool(tc)
                    self.messages.append(Message("user", f"Tool {tc.name} result: {result}"))

    def _execute_tool(self, tool_call: ToolCall) -> str:
        # Tool execution logic
        pass
```

---

## LangChain Multi-Model

```python
from langchain_openai import ChatOpenAI
from langchain_anthropic import ChatAnthropic
from langchain_google_genai import ChatGoogleGenerativeAI
from langchain_community.llms import Ollama

# Easy model switching with LangChain
models = {
    "gpt4": ChatOpenAI(model="gpt-4o"),
    "claude": ChatAnthropic(model="claude-sonnet-4-20250514"),
    "gemini": ChatGoogleGenerativeAI(model="gemini-pro"),
    "llama": Ollama(model="llama3")
}

# Use any model with same interface
for name, model in models.items():
    response = model.invoke("Hello, how are you?")
    print(f"{name}: {response.content}")
```

---

## Model Comparison

| Model | Strengths | Weaknesses | Cost |
|-------|-----------|------------|------|
| Claude 3.5 Sonnet | Reasoning, coding, safety | Slower | $$ |
| GPT-4o | Fast, multimodal | Expensive | $$$ |
| GPT-4o-mini | Cheap, fast | Less capable | $ |
| Gemini Pro | Long context, free tier | Tool use less reliable | $ |
| Llama 3 70B | Free, private | Requires GPU | Free |
| Deepseek Coder | Excellent coding | Narrow focus | $ |
| Qwen | Chinese support | API stability | $ |

---

## Best Practices

### 1. Abstract the LLM Layer

```python
# Good: Easy to swap models
class MyAgent:
    def __init__(self, llm: BaseLLM):
        self.llm = llm

# Bad: Hardcoded to one provider
class MyAgent:
    def __init__(self):
        self.client = anthropic.Anthropic()
```

### 2. Handle Provider Differences

```python
def normalize_tool_format(tools: list[dict], provider: str) -> list:
    """Convert tools to provider-specific format."""
    if provider == "anthropic":
        return tools  # Native format
    elif provider == "openai":
        return [{"type": "function", "function": t} for t in tools]
    elif provider == "google":
        # Convert to Gemini format
        pass
```

### 3. Unified Error Handling

```python
class LLMError(Exception):
    def __init__(self, provider: str, original_error: Exception):
        self.provider = provider
        self.original = original_error
        super().__init__(f"{provider}: {original_error}")

def safe_call(llm: BaseLLM, messages, tools=None):
    try:
        return llm.chat(messages, tools)
    except anthropic.RateLimitError as e:
        raise LLMError("anthropic", e)
    except openai.RateLimitError as e:
        raise LLMError("openai", e)
    except Exception as e:
        raise LLMError("unknown", e)
```

### 4. Consistent Prompt Engineering

```python
# Different models may need different prompts
PROMPTS = {
    "claude": "You are a helpful assistant. {task}",
    "gpt": "You are a helpful assistant.\n\nTask: {task}",
    "llama": "[INST] You are a helpful assistant. {task} [/INST]"
}

def get_prompt(task: str, model_type: str) -> str:
    template = PROMPTS.get(model_type, PROMPTS["gpt"])
    return template.format(task=task)
```
