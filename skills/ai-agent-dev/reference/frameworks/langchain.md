# LangChain & LangGraph

Comprehensive agent development with LangChain ecosystem.

## Installation

```bash
pip install langchain langchain-anthropic langgraph
```

---

## LangChain Basics

### Simple Chain

```python
from langchain_anthropic import ChatAnthropic
from langchain_core.prompts import ChatPromptTemplate

llm = ChatAnthropic(model="claude-sonnet-4-20250514")

prompt = ChatPromptTemplate.from_messages([
    ("system", "You are a helpful assistant."),
    ("human", "{input}")
])

chain = prompt | llm

response = chain.invoke({"input": "What is AI?"})
```

### With Tools

```python
from langchain_core.tools import tool
from langchain_anthropic import ChatAnthropic

@tool
def search(query: str) -> str:
    """Search the web for information."""
    # Implementation
    return f"Results for: {query}"

@tool
def calculator(expression: str) -> str:
    """Evaluate a mathematical expression."""
    return str(eval(expression))

llm = ChatAnthropic(model="claude-sonnet-4-20250514")
llm_with_tools = llm.bind_tools([search, calculator])

response = llm_with_tools.invoke("What is 15 * 23?")
```

---

## ReAct Agent

```python
from langchain import hub
from langchain.agents import AgentExecutor, create_react_agent
from langchain_anthropic import ChatAnthropic
from langchain_core.tools import tool

@tool
def get_weather(city: str) -> str:
    """Get current weather for a city."""
    return f"Weather in {city}: Sunny, 22°C"

@tool
def search_web(query: str) -> str:
    """Search web for information."""
    return f"Search results for: {query}"

tools = [get_weather, search_web]
llm = ChatAnthropic(model="claude-sonnet-4-20250514", temperature=0)

# Get ReAct prompt
prompt = hub.pull("hwchase17/react")

# Create agent
agent = create_react_agent(llm, tools, prompt)
agent_executor = AgentExecutor(agent=agent, tools=tools, verbose=True)

# Run
result = agent_executor.invoke({
    "input": "What's the weather in Tokyo?"
})
```

---

## LangGraph Basics

### Simple Graph

```python
from langgraph.graph import StateGraph, END
from typing import TypedDict, Annotated
import operator

class State(TypedDict):
    messages: Annotated[list, operator.add]
    next_step: str

def node_a(state: State) -> State:
    return {"messages": ["Processed by A"], "next_step": "b"}

def node_b(state: State) -> State:
    return {"messages": ["Processed by B"], "next_step": "end"}

def router(state: State) -> str:
    return state["next_step"]

# Build graph
workflow = StateGraph(State)
workflow.add_node("a", node_a)
workflow.add_node("b", node_b)
workflow.add_edge("a", "b")
workflow.add_edge("b", END)
workflow.set_entry_point("a")

app = workflow.compile()
result = app.invoke({"messages": [], "next_step": "a"})
```

---

## ReAct Agent with LangGraph

```python
from langgraph.prebuilt import create_react_agent
from langchain_anthropic import ChatAnthropic
from langchain_core.tools import tool

@tool
def search(query: str) -> str:
    """Search for information."""
    return f"Found info about: {query}"

@tool
def calculate(expression: str) -> float:
    """Calculate mathematical expression."""
    return eval(expression)

llm = ChatAnthropic(model="claude-sonnet-4-20250514")
tools = [search, calculate]

# Create ReAct agent
agent = create_react_agent(llm, tools)

# Run with messages
result = agent.invoke({
    "messages": [("user", "Search for AI news and calculate 100/5")]
})
```

---

## Multi-Agent System

```python
from langgraph.graph import StateGraph, END
from langchain_anthropic import ChatAnthropic
from typing import TypedDict, Literal

class State(TypedDict):
    task: str
    research: str
    code: str
    review: str
    final: str

# Specialized agents
researcher_llm = ChatAnthropic(model="claude-sonnet-4-20250514")
coder_llm = ChatAnthropic(model="claude-sonnet-4-20250514")
reviewer_llm = ChatAnthropic(model="claude-sonnet-4-20250514")

def research_agent(state: State) -> State:
    result = researcher_llm.invoke(
        f"Research this topic: {state['task']}"
    )
    return {"research": result.content}

def coding_agent(state: State) -> State:
    result = coder_llm.invoke(
        f"Based on research: {state['research']}\nWrite code for: {state['task']}"
    )
    return {"code": result.content}

def review_agent(state: State) -> State:
    result = reviewer_llm.invoke(
        f"Review this code:\n{state['code']}"
    )
    return {"review": result.content}

def should_revise(state: State) -> Literal["revise", "done"]:
    if "LGTM" in state["review"]:
        return "done"
    return "revise"

# Build workflow
workflow = StateGraph(State)
workflow.add_node("research", research_agent)
workflow.add_node("code", coding_agent)
workflow.add_node("review", review_agent)

workflow.set_entry_point("research")
workflow.add_edge("research", "code")
workflow.add_edge("code", "review")
workflow.add_conditional_edges("review", should_revise, {
    "revise": "code",
    "done": END
})

app = workflow.compile()
```

---

## Supervisor Pattern

```python
from langgraph.graph import StateGraph, END
from langchain_anthropic import ChatAnthropic
from typing import TypedDict, List

class State(TypedDict):
    task: str
    messages: List[str]
    next_worker: str

def supervisor(state: State) -> State:
    """Route to appropriate worker."""
    llm = ChatAnthropic(model="claude-sonnet-4-20250514")

    decision = llm.invoke(
        f"""Given task: {state['task']}
        Available workers: researcher, coder, writer
        Which worker should handle this? Reply with just the worker name."""
    )

    return {"next_worker": decision.content.strip().lower()}

def researcher(state: State) -> State:
    return {"messages": state["messages"] + ["Research completed"]}

def coder(state: State) -> State:
    return {"messages": state["messages"] + ["Code written"]}

def writer(state: State) -> State:
    return {"messages": state["messages"] + ["Document written"]}

def route(state: State) -> str:
    return state["next_worker"]

workflow = StateGraph(State)
workflow.add_node("supervisor", supervisor)
workflow.add_node("researcher", researcher)
workflow.add_node("coder", coder)
workflow.add_node("writer", writer)

workflow.set_entry_point("supervisor")
workflow.add_conditional_edges("supervisor", route, {
    "researcher": "researcher",
    "coder": "coder",
    "writer": "writer"
})
workflow.add_edge("researcher", END)
workflow.add_edge("coder", END)
workflow.add_edge("writer", END)

app = workflow.compile()
```

---

## Checkpointing & Memory

```python
from langgraph.checkpoint.memory import MemorySaver

# Add memory to graph
memory = MemorySaver()
app = workflow.compile(checkpointer=memory)

# Run with thread_id for persistence
config = {"configurable": {"thread_id": "user-123"}}

# First call
result1 = app.invoke({"task": "Research AI"}, config)

# Second call - remembers context
result2 = app.invoke({"task": "Continue research"}, config)
```

---

## Human-in-the-Loop

```python
from langgraph.graph import StateGraph, END
from langgraph.checkpoint.memory import MemorySaver

class State(TypedDict):
    task: str
    plan: str
    approved: bool

def planner(state: State) -> State:
    # Generate plan
    return {"plan": "Step 1: ..., Step 2: ..."}

def executor(state: State) -> State:
    # Execute plan
    return {"result": "Done"}

def check_approval(state: State) -> str:
    if state.get("approved"):
        return "execute"
    return "wait"

workflow = StateGraph(State)
workflow.add_node("plan", planner)
workflow.add_node("execute", executor)

workflow.set_entry_point("plan")
workflow.add_conditional_edges("plan", check_approval, {
    "execute": "execute",
    "wait": END  # Stops for human approval
})
workflow.add_edge("execute", END)

memory = MemorySaver()
app = workflow.compile(checkpointer=memory, interrupt_before=["execute"])

# Run until interrupt
config = {"configurable": {"thread_id": "task-1"}}
result = app.invoke({"task": "Deploy to production"}, config)

# After human approval, continue
app.update_state(config, {"approved": True})
result = app.invoke(None, config)  # Continue from checkpoint
```

---

## RAG Agent

```python
from langchain_anthropic import ChatAnthropic
from langchain_community.vectorstores import FAISS
from langchain_anthropic import AnthropicEmbeddings
from langchain.tools.retriever import create_retriever_tool
from langgraph.prebuilt import create_react_agent

# Setup vector store
embeddings = AnthropicEmbeddings()
vectorstore = FAISS.from_texts(
    ["Document 1 content...", "Document 2 content..."],
    embeddings
)
retriever = vectorstore.as_retriever()

# Create retriever tool
retriever_tool = create_retriever_tool(
    retriever,
    "search_docs",
    "Search internal documents for information"
)

# Create RAG agent
llm = ChatAnthropic(model="claude-sonnet-4-20250514")
agent = create_react_agent(llm, [retriever_tool])

result = agent.invoke({
    "messages": [("user", "Find information about project X")]
})
```

---

## Best Practices

### State Design

```python
# Good: Clear, typed state
class AgentState(TypedDict):
    input: str
    intermediate_steps: List[tuple]
    output: str
    error: Optional[str]

# Bad: Untyped dict
state = {}  # Avoid
```

### Error Handling

```python
def safe_node(state: State) -> State:
    try:
        result = risky_operation()
        return {"result": result, "error": None}
    except Exception as e:
        return {"error": str(e)}

def error_router(state: State) -> str:
    if state.get("error"):
        return "error_handler"
    return "next_step"
```

### Streaming

```python
async for event in app.astream_events(
    {"messages": [("user", "Hello")]},
    version="v2"
):
    if event["event"] == "on_chat_model_stream":
        print(event["data"]["chunk"].content, end="")
```
