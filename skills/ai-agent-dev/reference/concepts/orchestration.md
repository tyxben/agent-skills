# Multi-Agent Orchestration

Patterns for coordinating multiple agents.

## Orchestration Patterns

```
1. Sequential    A → B → C
2. Parallel      [A, B, C] → Merge
3. Hierarchical  Manager → [Workers]
4. Collaborative Agents communicate peer-to-peer
5. Competitive   Agents compete, best wins
```

---

## Sequential Pipeline

```python
class Pipeline:
    def __init__(self, agents: list):
        self.agents = agents

    def run(self, input_data: any) -> any:
        result = input_data
        for agent in self.agents:
            result = agent.run(result)
        return result

# Example: Research → Write → Edit
pipeline = Pipeline([
    ResearchAgent(),
    WriterAgent(),
    EditorAgent()
])

article = pipeline.run("Write about quantum computing")
```

---

## Parallel Execution

```python
import asyncio

class ParallelOrchestrator:
    def __init__(self, agents: list):
        self.agents = agents

    async def run(self, task: str) -> list:
        """Run all agents in parallel."""
        tasks = [agent.run_async(task) for agent in self.agents]
        results = await asyncio.gather(*tasks)
        return results

    async def run_and_merge(self, task: str, merger) -> any:
        """Run parallel and merge results."""
        results = await self.run(task)
        return merger(results)

# Example: Multiple researchers, merge findings
orchestrator = ParallelOrchestrator([
    WebSearchAgent(),
    DatabaseAgent(),
    DocumentAgent()
])

async def main():
    results = await orchestrator.run_and_merge(
        "Find information about AI",
        lambda r: "\n".join(r)
    )
```

---

## Supervisor Pattern

```python
class Supervisor:
    def __init__(self, workers: dict[str, Agent]):
        self.workers = workers
        self.llm = ChatAnthropic(model="claude-sonnet-4-20250514")

    def run(self, task: str) -> str:
        state = {"task": task, "results": [], "done": False}

        while not state["done"]:
            # Decide next worker
            decision = self._decide(state)

            if decision["action"] == "delegate":
                worker = self.workers[decision["worker"]]
                result = worker.run(decision["subtask"])
                state["results"].append({
                    "worker": decision["worker"],
                    "subtask": decision["subtask"],
                    "result": result
                })

            elif decision["action"] == "finish":
                state["done"] = True

        return self._synthesize(state)

    def _decide(self, state: dict) -> dict:
        prompt = f"""Task: {state['task']}
Progress so far: {state['results']}

Available workers:
{list(self.workers.keys())}

Decide next action:
- delegate: {{"action": "delegate", "worker": "...", "subtask": "..."}}
- finish: {{"action": "finish"}}

Reply with JSON only."""

        response = self.llm.invoke(prompt)
        return json.loads(response.content)

    def _synthesize(self, state: dict) -> str:
        results_text = "\n".join(
            f"{r['worker']}: {r['result']}" for r in state["results"]
        )
        response = self.llm.invoke(
            f"Task: {state['task']}\nResults:\n{results_text}\n\nSynthesize final answer."
        )
        return response.content
```

---

## Collaborative Agents

```python
class CollaborativeSystem:
    def __init__(self):
        self.agents: dict[str, Agent] = {}
        self.message_queue = asyncio.Queue()

    def register(self, name: str, agent: Agent):
        self.agents[name] = agent
        agent.send_message = lambda to, msg: self._send(name, to, msg)

    async def _send(self, from_agent: str, to_agent: str, message: str):
        await self.message_queue.put({
            "from": from_agent,
            "to": to_agent,
            "content": message
        })

    async def run(self, initial_task: str, initiator: str):
        # Start with initiator
        await self._send("user", initiator, initial_task)

        # Message passing loop
        while True:
            try:
                msg = await asyncio.wait_for(
                    self.message_queue.get(),
                    timeout=30.0
                )
            except asyncio.TimeoutError:
                break  # No more messages

            if msg["to"] == "user":
                return msg["content"]

            agent = self.agents[msg["to"]]
            await agent.handle_message(msg["from"], msg["content"])

# Usage
system = CollaborativeSystem()
system.register("researcher", ResearchAgent())
system.register("writer", WriterAgent())
system.register("critic", CriticAgent())

result = await system.run("Write a blog post about AI", "researcher")
```

---

## Debate Protocol

```python
class DebateOrchestrator:
    def __init__(self, proposer: Agent, critic: Agent, judge: Agent):
        self.proposer = proposer
        self.critic = critic
        self.judge = judge

    def run(self, task: str, max_rounds: int = 3) -> str:
        proposal = self.proposer.run(task)
        debate_history = [{"role": "proposer", "content": proposal}]

        for round in range(max_rounds):
            # Critic responds
            critique = self.critic.run(
                f"Task: {task}\nProposal: {proposal}\nProvide critique."
            )
            debate_history.append({"role": "critic", "content": critique})

            # Check if critic approves
            if self._is_approved(critique):
                break

            # Proposer revises
            proposal = self.proposer.run(
                f"Task: {task}\nPrevious: {proposal}\nCritique: {critique}\nRevise."
            )
            debate_history.append({"role": "proposer", "content": proposal})

        # Judge makes final decision
        return self.judge.run(
            f"Task: {task}\nDebate:\n{self._format_debate(debate_history)}\nDecide best answer."
        )

    def _is_approved(self, critique: str) -> bool:
        approval_phrases = ["approve", "looks good", "no issues", "accept"]
        return any(p in critique.lower() for p in approval_phrases)

    def _format_debate(self, history: list) -> str:
        return "\n".join(f"{h['role']}: {h['content']}" for h in history)
```

---

## Round Robin

```python
class RoundRobinOrchestrator:
    def __init__(self, agents: list[Agent]):
        self.agents = agents
        self.current = 0

    def run(self, task: str, max_rounds: int = 5) -> str:
        context = f"Task: {task}\n\n"

        for _ in range(max_rounds * len(self.agents)):
            agent = self.agents[self.current]
            response = agent.run(context + "Your turn. Continue or conclude.")

            context += f"Agent {self.current}: {response}\n\n"

            if self._is_complete(response):
                return self._extract_final(context)

            self.current = (self.current + 1) % len(self.agents)

        return self._extract_final(context)

    def _is_complete(self, response: str) -> bool:
        return "FINAL ANSWER:" in response

    def _extract_final(self, context: str) -> str:
        if "FINAL ANSWER:" in context:
            return context.split("FINAL ANSWER:")[-1].strip()
        return context
```

---

## Swarm Intelligence

```python
class SwarmOrchestrator:
    """Multiple agents vote on decisions."""

    def __init__(self, agents: list[Agent]):
        self.agents = agents

    async def decide(self, question: str, options: list[str]) -> str:
        """Agents vote on best option."""
        votes = {}

        async def get_vote(agent):
            response = await agent.run_async(
                f"Question: {question}\nOptions: {options}\nChoose the best option."
            )
            return self._extract_choice(response, options)

        tasks = [get_vote(agent) for agent in self.agents]
        choices = await asyncio.gather(*tasks)

        for choice in choices:
            votes[choice] = votes.get(choice, 0) + 1

        return max(votes.items(), key=lambda x: x[1])[0]

    def _extract_choice(self, response: str, options: list) -> str:
        for opt in options:
            if opt.lower() in response.lower():
                return opt
        return options[0]  # Default
```

---

## Hierarchical Teams

```python
class Team:
    def __init__(self, name: str, lead: Agent, members: list[Agent]):
        self.name = name
        self.lead = lead
        self.members = members

    def run(self, task: str) -> str:
        # Lead decomposes task
        subtasks = self.lead.decompose(task)

        # Assign to members
        results = []
        for i, subtask in enumerate(subtasks):
            member = self.members[i % len(self.members)]
            result = member.run(subtask)
            results.append(result)

        # Lead synthesizes
        return self.lead.synthesize(task, results)

class Organization:
    def __init__(self, teams: list[Team], ceo: Agent):
        self.teams = {t.name: t for t in teams}
        self.ceo = ceo

    def run(self, project: str) -> str:
        # CEO assigns to teams
        assignments = self.ceo.assign(project, list(self.teams.keys()))

        # Teams execute
        team_results = {}
        for team_name, task in assignments.items():
            team_results[team_name] = self.teams[team_name].run(task)

        # CEO reviews and finalizes
        return self.ceo.finalize(project, team_results)
```

---

## State Synchronization

```python
class SharedState:
    """Thread-safe shared state for agents."""

    def __init__(self):
        self._state = {}
        self._lock = asyncio.Lock()

    async def get(self, key: str) -> any:
        async with self._lock:
            return self._state.get(key)

    async def set(self, key: str, value: any):
        async with self._lock:
            self._state[key] = value

    async def update(self, key: str, update_fn):
        async with self._lock:
            current = self._state.get(key)
            self._state[key] = update_fn(current)

class StatefulAgent(Agent):
    def __init__(self, shared_state: SharedState):
        self.state = shared_state

    async def run(self, task: str) -> str:
        # Read shared state
        context = await self.state.get("context")

        # Do work
        result = await self._process(task, context)

        # Update shared state
        await self.state.update("results", lambda r: (r or []) + [result])

        return result
```
