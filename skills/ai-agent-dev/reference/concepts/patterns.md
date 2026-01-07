# Agent Architecture Patterns

Common patterns for building effective agents.

## ReAct (Reason + Act)

```
Observation → Thought → Action → Observation → ...
```

```python
def react_loop(agent, task):
    observation = task
    history = []

    while True:
        # Reason
        thought = agent.think(observation, history)

        # Check completion
        if thought.is_final_answer:
            return thought.answer

        # Act
        action = agent.decide_action(thought)
        result = agent.execute(action)

        # Update
        history.append((thought, action, result))
        observation = result
```

**Best for**: Research, Q&A, general problem solving

---

## Plan and Execute

```
Task → Plan → Execute Step 1 → Execute Step 2 → ... → Result
```

```python
def plan_execute(agent, task):
    # Planning phase
    plan = agent.create_plan(task)

    # Execution phase
    results = []
    for step in plan.steps:
        result = agent.execute_step(step, results)
        results.append(result)

        # Optional: Re-plan if needed
        if result.needs_replanning:
            plan = agent.replan(task, results)

    return agent.synthesize(results)
```

**Best for**: Complex multi-step tasks, code generation

---

## Reflexion

```
Act → Evaluate → Reflect → Act (improved) → ...
```

```python
def reflexion_loop(agent, task, max_attempts=3):
    memory = []

    for attempt in range(max_attempts):
        # Act with memory of past attempts
        result = agent.act(task, memory)

        # Evaluate
        score = agent.evaluate(task, result)
        if score.passed:
            return result

        # Reflect
        reflection = agent.reflect(task, result, score.feedback)
        memory.append(reflection)

    return result  # Best attempt
```

**Best for**: Tasks with clear success criteria, learning from mistakes

---

## Hierarchical (Manager-Worker)

```
         Manager
        /   |   \
    Worker Worker Worker
```

```python
class ManagerAgent:
    def __init__(self, workers: dict[str, Agent]):
        self.workers = workers

    def run(self, task):
        # Decompose task
        subtasks = self.decompose(task)

        # Assign to workers
        results = {}
        for subtask in subtasks:
            worker = self.select_worker(subtask)
            results[subtask.id] = worker.run(subtask)

        # Aggregate
        return self.aggregate(results)

    def select_worker(self, subtask):
        # Route based on task type
        return self.workers[subtask.type]
```

**Best for**: Large projects, specialized subtasks

---

## Debate / Multi-Perspective

```
Agent A (Proposer) → Agent B (Critic) → Agent A (Revise) → ...
```

```python
def debate(proposer, critic, task, rounds=3):
    proposal = proposer.propose(task)

    for _ in range(rounds):
        critique = critic.critique(proposal)

        if critique.approved:
            return proposal

        proposal = proposer.revise(proposal, critique)

    return proposal
```

**Best for**: Improving answer quality, reducing errors

---

## Ensemble

```
Same Task → [Agent 1, Agent 2, Agent 3] → Vote/Aggregate → Result
```

```python
def ensemble(agents, task, aggregation="vote"):
    results = [agent.run(task) for agent in agents]

    if aggregation == "vote":
        return majority_vote(results)
    elif aggregation == "best":
        scores = [evaluate(r) for r in results]
        return results[scores.index(max(scores))]
    elif aggregation == "merge":
        return merge_results(results)
```

**Best for**: High-stakes decisions, reducing hallucination

---

## State Machine

```
┌─────────┐     ┌─────────┐     ┌─────────┐
│ Gather  │ ──→ │ Analyze │ ──→ │ Report  │
└─────────┘     └─────────┘     └─────────┘
     ↑               │
     └───────────────┘
         (need more info)
```

```python
class StateMachineAgent:
    def __init__(self):
        self.state = "gather"
        self.context = {}

    def run(self, task):
        self.context["task"] = task

        while self.state != "done":
            if self.state == "gather":
                self.gather_info()
            elif self.state == "analyze":
                self.analyze()
            elif self.state == "report":
                return self.generate_report()

    def gather_info(self):
        info = self.search(self.context["task"])
        self.context["info"] = info

        if self.has_enough_info():
            self.state = "analyze"
        else:
            self.state = "gather"  # Continue gathering

    def analyze(self):
        analysis = self.analyze_info(self.context["info"])
        self.context["analysis"] = analysis

        if analysis.needs_more_info:
            self.state = "gather"
        else:
            self.state = "report"
```

**Best for**: Well-defined workflows, complex state logic

---

## Actor Model

```
Actors communicate via messages, no shared state
```

```python
import asyncio
from dataclasses import dataclass

@dataclass
class Message:
    sender: str
    content: any

class Actor:
    def __init__(self, name):
        self.name = name
        self.inbox = asyncio.Queue()

    async def send(self, target: 'Actor', message: any):
        await target.inbox.put(Message(self.name, message))

    async def receive(self) -> Message:
        return await self.inbox.get()

    async def run(self):
        while True:
            msg = await self.receive()
            await self.handle(msg)

    async def handle(self, msg: Message):
        raise NotImplementedError

class ResearchActor(Actor):
    async def handle(self, msg):
        if msg.content["type"] == "research":
            result = await self.research(msg.content["query"])
            await self.send(msg.sender, {"type": "result", "data": result})
```

**Best for**: Distributed systems, concurrent agents

---

## Pattern Selection Guide

| Scenario | Recommended Pattern |
|----------|---------------------|
| General Q&A | ReAct |
| Code generation | Plan and Execute |
| Math/Logic problems | Reflexion |
| Large codebase refactor | Hierarchical |
| Critical decisions | Debate + Ensemble |
| Customer service bot | State Machine |
| Real-time systems | Actor Model |

---

## Combining Patterns

```python
class HybridAgent:
    """Combines planning with reflexion."""

    def run(self, task):
        for attempt in range(3):
            # Plan
            plan = self.create_plan(task, self.reflections)

            # Execute with ReAct
            result = self.execute_with_react(plan)

            # Evaluate
            if self.evaluate(result).passed:
                return result

            # Reflect
            self.reflections.append(
                self.reflect(task, plan, result)
            )

        return result
```
