# Memory & Context Management

Strategies for managing agent memory and context.

## Memory Types

```
┌─────────────────────────────────────────────────┐
│                 Agent Memory                     │
├─────────────────┬─────────────────┬─────────────┤
│   Short-term    │   Working       │  Long-term  │
│   (Conversation)│   (Scratchpad)  │  (Vector DB)│
├─────────────────┼─────────────────┼─────────────┤
│ Recent messages │ Current task    │ Past facts  │
│ Context window  │ Intermediate    │ User prefs  │
│ Tool results    │ reasoning       │ Knowledge   │
└─────────────────┴─────────────────┴─────────────┘
```

---

## Short-term Memory

### Conversation Buffer

```python
from collections import deque

class ConversationMemory:
    def __init__(self, max_tokens: int = 8000):
        self.messages = []
        self.max_tokens = max_tokens

    def add(self, role: str, content: str):
        self.messages.append({"role": role, "content": content})
        self._trim()

    def _trim(self):
        """Keep messages within token limit."""
        while self._estimate_tokens() > self.max_tokens and len(self.messages) > 2:
            # Keep system message, remove oldest
            self.messages.pop(1)

    def _estimate_tokens(self) -> int:
        return sum(len(m["content"]) // 4 for m in self.messages)

    def get_messages(self) -> list:
        return self.messages.copy()
```

### Sliding Window

```python
class SlidingWindowMemory:
    def __init__(self, window_size: int = 10):
        self.window = deque(maxlen=window_size)
        self.system_message = None

    def set_system(self, message: str):
        self.system_message = {"role": "system", "content": message}

    def add(self, role: str, content: str):
        self.window.append({"role": role, "content": content})

    def get_messages(self) -> list:
        messages = []
        if self.system_message:
            messages.append(self.system_message)
        messages.extend(self.window)
        return messages
```

---

## Working Memory (Scratchpad)

```python
class Scratchpad:
    """Working memory for current task."""

    def __init__(self):
        self.notes = {}
        self.plan = []
        self.intermediate_results = []

    def note(self, key: str, value: any):
        """Store a note."""
        self.notes[key] = value

    def get_note(self, key: str) -> any:
        return self.notes.get(key)

    def set_plan(self, steps: list[str]):
        self.plan = [{"step": s, "status": "pending"} for s in steps]

    def complete_step(self, index: int, result: any):
        if index < len(self.plan):
            self.plan[index]["status"] = "done"
            self.plan[index]["result"] = result
            self.intermediate_results.append(result)

    def to_context(self) -> str:
        """Convert to string for LLM context."""
        parts = []

        if self.notes:
            parts.append("Notes:\n" + "\n".join(
                f"- {k}: {v}" for k, v in self.notes.items()
            ))

        if self.plan:
            parts.append("Plan:\n" + "\n".join(
                f"{'✓' if s['status']=='done' else '○'} {s['step']}"
                for s in self.plan
            ))

        return "\n\n".join(parts)
```

---

## Long-term Memory (Vector Store)

```python
import numpy as np
from dataclasses import dataclass

@dataclass
class Memory:
    id: str
    content: str
    embedding: np.ndarray
    metadata: dict

class VectorMemory:
    def __init__(self, embedding_fn):
        self.embedding_fn = embedding_fn
        self.memories: list[Memory] = []

    def store(self, content: str, metadata: dict = None):
        embedding = self.embedding_fn(content)
        memory = Memory(
            id=str(len(self.memories)),
            content=content,
            embedding=embedding,
            metadata=metadata or {}
        )
        self.memories.append(memory)
        return memory.id

    def search(self, query: str, top_k: int = 5) -> list[Memory]:
        query_embedding = self.embedding_fn(query)

        # Calculate similarities
        scores = []
        for mem in self.memories:
            score = np.dot(query_embedding, mem.embedding) / (
                np.linalg.norm(query_embedding) * np.linalg.norm(mem.embedding)
            )
            scores.append((score, mem))

        # Sort by score
        scores.sort(key=lambda x: -x[0])
        return [mem for _, mem in scores[:top_k]]

    def search_with_filter(self, query: str, filter_fn, top_k: int = 5) -> list:
        filtered = [m for m in self.memories if filter_fn(m.metadata)]
        # Then search within filtered
        ...
```

### Using External Vector Stores

```python
# Chroma
import chromadb

client = chromadb.Client()
collection = client.create_collection("agent_memory")

def store_chroma(content: str, metadata: dict):
    collection.add(
        documents=[content],
        metadatas=[metadata],
        ids=[str(uuid.uuid4())]
    )

def search_chroma(query: str, n: int = 5):
    results = collection.query(query_texts=[query], n_results=n)
    return results["documents"][0]

# Pinecone
import pinecone

pinecone.init(api_key="...")
index = pinecone.Index("agent-memory")

def store_pinecone(content: str, embedding: list, metadata: dict):
    index.upsert([(str(uuid.uuid4()), embedding, metadata)])

def search_pinecone(embedding: list, top_k: int = 5):
    return index.query(vector=embedding, top_k=top_k, include_metadata=True)
```

---

## Memory Consolidation

```python
class ConsolidatingMemory:
    """Summarizes old conversations into long-term memory."""

    def __init__(self, llm, vector_store):
        self.llm = llm
        self.vector_store = vector_store
        self.buffer = []
        self.buffer_limit = 20

    def add(self, message: dict):
        self.buffer.append(message)

        if len(self.buffer) >= self.buffer_limit:
            self._consolidate()

    def _consolidate(self):
        """Summarize buffer and store in vector memory."""
        conversation = "\n".join(
            f"{m['role']}: {m['content']}" for m in self.buffer
        )

        summary = self.llm.invoke(
            f"Summarize the key facts and decisions from this conversation:\n{conversation}"
        )

        self.vector_store.store(
            summary.content,
            metadata={"type": "summary", "timestamp": time.time()}
        )

        # Keep last few messages, clear rest
        self.buffer = self.buffer[-5:]
```

---

## Episodic Memory

```python
@dataclass
class Episode:
    task: str
    actions: list[dict]
    outcome: str
    success: bool
    timestamp: float

class EpisodicMemory:
    """Remember past task executions."""

    def __init__(self):
        self.episodes: list[Episode] = []

    def record(self, task: str, actions: list, outcome: str, success: bool):
        self.episodes.append(Episode(
            task=task,
            actions=actions,
            outcome=outcome,
            success=success,
            timestamp=time.time()
        ))

    def find_similar(self, task: str, top_k: int = 3) -> list[Episode]:
        """Find similar past episodes."""
        # Simple keyword matching (use embeddings for better results)
        task_words = set(task.lower().split())
        scored = []

        for ep in self.episodes:
            ep_words = set(ep.task.lower().split())
            overlap = len(task_words & ep_words) / len(task_words | ep_words)
            scored.append((overlap, ep))

        scored.sort(key=lambda x: -x[0])
        return [ep for _, ep in scored[:top_k]]

    def get_successful_pattern(self, task: str) -> list[dict]:
        """Get action pattern from successful similar tasks."""
        similar = self.find_similar(task)
        for ep in similar:
            if ep.success:
                return ep.actions
        return []
```

---

## Hybrid Memory System

```python
class HybridMemory:
    """Combines all memory types."""

    def __init__(self, llm, embedding_fn):
        self.conversation = ConversationMemory()
        self.scratchpad = Scratchpad()
        self.long_term = VectorMemory(embedding_fn)
        self.episodes = EpisodicMemory()
        self.llm = llm

    def add_message(self, role: str, content: str):
        self.conversation.add(role, content)

    def remember(self, content: str, metadata: dict = None):
        """Store in long-term memory."""
        self.long_term.store(content, metadata)

    def recall(self, query: str, top_k: int = 5) -> list[str]:
        """Retrieve from long-term memory."""
        memories = self.long_term.search(query, top_k)
        return [m.content for m in memories]

    def get_context(self, current_task: str) -> str:
        """Build full context for LLM."""
        parts = []

        # Relevant long-term memories
        relevant = self.recall(current_task, top_k=3)
        if relevant:
            parts.append("Relevant knowledge:\n" + "\n".join(f"- {r}" for r in relevant))

        # Similar past episodes
        similar_tasks = self.episodes.find_similar(current_task, top_k=2)
        if similar_tasks:
            parts.append("Similar past tasks:\n" + "\n".join(
                f"- {ep.task}: {'Success' if ep.success else 'Failed'}"
                for ep in similar_tasks
            ))

        # Current scratchpad
        if self.scratchpad.notes or self.scratchpad.plan:
            parts.append(self.scratchpad.to_context())

        return "\n\n".join(parts)
```

---

## Context Window Management

```python
def fit_context(messages: list, max_tokens: int, priority_fn) -> list:
    """Fit messages into context window by priority."""
    # Calculate token counts
    with_tokens = [(m, estimate_tokens(m["content"])) for m in messages]

    # Sort by priority (keep high priority)
    with_tokens.sort(key=lambda x: -priority_fn(x[0]))

    # Select until limit
    selected = []
    total = 0

    for msg, tokens in with_tokens:
        if total + tokens <= max_tokens:
            selected.append(msg)
            total += tokens

    # Restore chronological order
    selected.sort(key=lambda m: messages.index(m))
    return selected

# Priority function example
def priority(message: dict) -> float:
    if message["role"] == "system":
        return 100  # Always keep
    if "tool_result" in str(message.get("content", "")):
        return 50   # Important
    return 1        # Normal
```
