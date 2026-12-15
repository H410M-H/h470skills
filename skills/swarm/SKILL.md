---
name: swarm
description: >-
  Design and implement multi-agent swarm systems where specialized agents hand off
  tasks to each other. Covers OpenAI Swarm, LiteLLM-backed swarms (Bedrock/Qwen/Claude),
  CrewAI, and the Antigravity/Claude Code agent workflow pattern. Use when building
  systems where multiple AI agents collaborate, delegate, or specialize.
---

# Multi-Agent Swarm Orchestration

A **swarm** is a collection of specialized agents that hand off work to each other. Each agent has focused instructions and tools; when it needs a capability it lacks, it transfers control to a more appropriate agent. The result is modular, composable AI systems that outperform a single all-purpose prompt.

**When to use swarm vs a single model:**
- Use swarm when tasks decompose cleanly into specialist roles (router, coder, reviewer, fixer)
- Use swarm when parallel execution speeds things up (concurrent research agents)
- Use a single model when the task is linear, context must be fully shared, or latency matters more than modularity

---

## 1. OpenAI Swarm (Python)

The reference implementation — lightweight, educational, and easy to adapt to any backend.

### Install

```bash
pip install git+https://github.com/openai/swarm.git
# or for local Bedrock/LiteLLM use:
pip install git+https://github.com/openai/swarm.git litellm
```

### Core Concepts

```python
from swarm import Swarm, Agent

client = Swarm()  # uses OPENAI_API_KEY by default

# An agent is: name + system instructions + list of callable tools/handoffs
agent_a = Agent(
    name="RouterAgent",
    instructions="You triage requests. For code tasks hand off to CodeAgent.",
    functions=[route_to_code],   # tool functions or handoff functions
)

# A handoff function returns another Agent — that's the entire handoff mechanism
def route_to_code():
    """Transfer to the code specialist."""
    return code_agent

# Run the swarm
response = client.run(
    agent=agent_a,
    messages=[{"role": "user", "content": "Fix the bug in main.py"}],
)
print(response.messages[-1]["content"])
```

### Key `client.run()` Parameters

| Param | Default | Purpose |
|---|---|---|
| `agent` | required | Starting agent |
| `messages` | required | Conversation history |
| `context_variables` | `{}` | Shared dict passed to all agents; agents can read/write it |
| `max_turns` | `float('inf')` | Safety cap on iterations |
| `stream` | `False` | Stream tokens |

---

## 2. LiteLLM + Swarm (Bedrock / Qwen / Claude)

Point Swarm at a LiteLLM proxy to use any Bedrock model instead of OpenAI.

### Setup

```bash
# Start LiteLLM proxy (see ~/open-webui/start-nodocker.sh on this machine)
# Or manually:
AWS_ACCESS_KEY_ID=$(aws configure get aws_access_key_id --profile admin) \
AWS_SECRET_ACCESS_KEY=$(aws configure get aws_secret_access_key --profile admin) \
AWS_DEFAULT_REGION=ap-southeast-2 \
python3 -m litellm --config ~/open-webui/litellm-config.yaml --port 4000
```

### Configure Swarm to use it

```python
import os
from swarm import Swarm, Agent
from openai import OpenAI

# Point at LiteLLM proxy (OpenAI-compatible)
openai_client = OpenAI(
    base_url="http://localhost:4000",
    api_key="syncbay-local",
)

swarm_client = Swarm(client=openai_client)

# Use any model available in litellm-config.yaml
coder = Agent(
    name="QwenCoder",
    model="qwen3-coder-next",   # maps to bedrock/qwen.qwen3-coder-next
    instructions="You are an expert programmer. Write clean, tested code.",
    functions=[run_tests, write_file],
)

reviewer = Agent(
    name="ClaudeReviewer",
    model="claude-sonnet-4-6",
    instructions="Review code for bugs, security, and style. Be concise.",
    functions=[approve_code, request_changes],
)
```

---

## 3. Key Swarm Patterns

### Orchestrator → Worker

```python
def transfer_to_worker(task: str):
    """Hand off a specific task to the worker agent."""
    return worker_agent

orchestrator = Agent(
    name="Orchestrator",
    instructions="Break down the goal and delegate sub-tasks.",
    functions=[transfer_to_worker],
)
```

### Pipeline (A → B → C)

Each agent's handoff function returns the next stage:

```python
def to_reviewer(): return reviewer_agent
def to_fixer(): return fixer_agent

analyst = Agent(name="Analyst", functions=[to_reviewer], ...)
reviewer = Agent(name="Reviewer", functions=[to_fixer], ...)
fixer = Agent(name="Fixer", functions=[], ...)  # terminal
```

### Shared Context Variables

```python
def save_analysis(analysis: str, context_variables: dict):
    context_variables["analysis"] = analysis
    return "Saved."

response = client.run(
    agent=analyst,
    messages=[...],
    context_variables={"repo": "syncbay", "analysis": ""},
)
# All agents can read/write context_variables
```

---

## 4. Practical Example: Code Review Swarm (3 Agents)

```python
from swarm import Swarm, Agent
from openai import OpenAI

client = Swarm(client=OpenAI(base_url="http://localhost:4000", api_key="syncbay-local"))

# --- Tools ---
def read_file(path: str) -> str:
    with open(path) as f:
        return f.read()

def write_file(path: str, content: str) -> str:
    with open(path, "w") as f:
        f.write(content)
    return f"Written: {path}"

# --- Handoffs ---
def transfer_to_reviewer():
    """Send code to the reviewer once analysis is complete."""
    return reviewer

def transfer_to_fixer():
    """Send review findings to the fixer."""
    return fixer

def done():
    """All done — return to user."""
    return None  # ends the loop

# --- Agents ---
router = Agent(
    name="Router",
    model="claude-sonnet-4-6",
    instructions="Read the file the user mentions, then send to reviewer.",
    functions=[read_file, transfer_to_reviewer],
)

reviewer = Agent(
    name="Reviewer",
    model="qwen3-coder-next",
    instructions=(
        "Review the code in context. List bugs, style issues, and security problems. "
        "Be concise. Then hand off to fixer."
    ),
    functions=[transfer_to_fixer],
)

fixer = Agent(
    name="Fixer",
    model="qwen3-coder-next",
    instructions="Apply all reviewer findings. Write the fixed file. Then call done().",
    functions=[write_file, done],
)

# --- Run ---
result = client.run(
    agent=router,
    messages=[{"role": "user", "content": "Review and fix ~/syncbay/src/lib/auth.ts"}],
    max_turns=10,
)
print(result.messages[-1]["content"])
```

---

## 5. Claude Code / Antigravity Equivalent

In Claude Code, the native equivalent of a swarm is the **`Agent` tool** (fork/subagent pattern):

- **Fork** (`subagent_type: "fork"`): spawns a copy of yourself with shared context — like a handoff where the worker has the full conversation
- **Fresh agent**: isolated specialist — like an agent with only its own instructions
- **Parallel launch**: send multiple `Agent` calls in one response for concurrent work (the swarm parallelism pattern)
- **`run-workflow` skill**: the highest-level multi-agent orchestration — `pipeline()`, `parallel()`, `phase()` for structured swarms

In Antigravity (agy), use the `/run-workflow` skill with `agent()` calls inside the workflow script.

---

## 6. CrewAI Alternative

For more structured swarms with roles and goals:

```bash
pip install crewai
```

```python
from crewai import Agent, Task, Crew, Process

coder = Agent(role="Senior Developer", goal="Write clean code", ...)
reviewer = Agent(role="Code Reviewer", goal="Find bugs", ...)

crew = Crew(
    agents=[coder, reviewer],
    tasks=[coding_task, review_task],
    process=Process.sequential,  # or hierarchical
)
result = crew.kickoff()
```

---

## 7. Install OpenAI Swarm

```bash
# Install Swarm
pip3 install git+https://github.com/openai/swarm.git

# Verify
python3 -c "from swarm import Swarm, Agent; print('swarm OK')"
```

Swarm uses the standard `openai` Python SDK under the hood, so the `OpenAI(base_url=...)` trick routes it to LiteLLM/Bedrock transparently.
