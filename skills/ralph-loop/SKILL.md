---
name: ralph-loop
description: Autonomous, iterative execution loop for Antigravity (agy). Runs continuous plan-act-verify-commit cycles using fresh context per iteration, externalized memory (prd.json/progress.txt), and strict completion verification. Triggers on phrases like 'ralph loop', 'ralph-loop', 'ralph for agy', 'run in ralph loop', 'loop until done', 'autonomous loop', 'prd to json'.
metadata:
  model: gemini-3-flash
---

# Ralph Loop for Antigravity (`agy`)

The **Ralph Loop** (originally inspired by the Ralph Wiggum development pattern) is an autonomous, iterative AI coding workflow designed to overcome two primary challenges in AI-assisted programming:

1. **Context Window Rot**: Long conversational threads accumulate noise, stale hypotheses, and compacted history, causing LLMs to degrade or lose focus.
2. **False Progress & Early Halting**: Agents frequently declare tasks "complete" before running typecheck, unit tests, or verifying UI output.

Ralph solves this by **externalizing memory to disk files** (`prd.json`, `progress.txt`, git commits) and executing work in atomic, verifiable iterations with fresh context.

---

## The Iron Law of Ralph

> **Every iteration must produce a real code delta, a verified result, or an explicit reason to stop. No fake progress claims.**

---

## When to Use This Skill

- Running long-arc, multi-step feature implementations or refactors without manual babysitting.
- Breaking down complex PRDs into atomic, sequentially executable user stories.
- Enforcing verifiable quality gates (typechecks, test suites, browser verification) before committing.
- Running autonomous, headless tasks overnight or away-from-keyboard (AFK) using the Antigravity CLI (`agy`).

---

## Core Artifacts

| File | Purpose | Rule |
| :--- | :--- | :--- |
| **`prd.json`** | Structured task specification containing user stories and acceptance criteria. | Stories must be sized for a single context window. Mark `passes: true` only when verified. |
| **`progress.txt`** | Append-only execution log tracking completed tasks and architectural patterns. | Never overwrite; always append. Keep reusable discoveries in `## Codebase Patterns`. |
| **`AGENTS.md`** | Local directory guidance and conventions for future agent turns. | Update when modifying modules that have non-obvious patterns or constraints. |
| **`scripts/ralph.sh`** | Autonomous bash runner that drives `agy --print` in a detached loop. | Supports headless execution, screen/tmux detachment, and run archiving. |

---

## 1. Story Sizing & Dependency Ordering

### Sizing: The "One Context Window" Rule
Each user story in `prd.json` must be completable and verifiable in **one single iteration**. If a story cannot be summarized in 2–3 sentences, split it:

- **Good (Atomic)**:
  - Add database schema and migration.
  - Create an API route with validation.
  - Build a discrete UI component.
  - Connect a form to a backend mutation.
- **Too Big (Must Split)**:
  - ❌ "Build authentication system" ➔ Split into: Schema ➔ Auth helper ➔ API routes ➔ UI form ➔ Route guards.
  - ❌ "Implement payments" ➔ Split into: Webhook handler ➔ Checkout session API ➔ UI button ➔ Success page.

### Dependency Order
Stories execute strictly by priority:
1. Database migrations & schemas
2. Backend business logic & API routes
3. Frontend components & styling
4. End-to-end wiring & aggregate views

### Verifiable Acceptance Criteria
Acceptance criteria must be falsifiable. Always include:
```json
"acceptanceCriteria": [
  "Specific verifiable functional check",
  "Typecheck passes",
  "Tests pass"
]
```

---

## 2. Dual Execution Modes

### Mode A: In-Session Agent Execution (Interactive Pair Programming)

When working directly inside an Antigravity conversation or orchestrating subagents:

1. **Inspect State**:
   - Read `prd.json` to find the highest-priority story where `passes: false`.
   - Read `progress.txt` to review previously learned codebase patterns and gotchas.
2. **Implement Story**:
   - Implement only the requirements of that single story.
   - Do not touch unrelated files or expand scope.
3. **Verify**:
   - Run typechecking (`npm run typecheck`, `tsc --noEmit`, `mypy`).
   - Run unit/integration tests (`npm test`, `pytest`).
   - For UI changes, verify rendering or preview.
4. **Commit**:
   - Stage and commit with: `feat: [Story ID] - [Story Title]`.
5. **Update State**:
   - Set `passes: true` for the completed story in `prd.json`.
   - Append completed details and learnings to `progress.txt`.
   - Consolidate new reusable patterns into `## Codebase Patterns` at the top of `progress.txt`.
6. **Repeat**:
   - Proceed to the next uncompleted story until all stories have `passes: true`.
   - Output `<promise>COMPLETE</promise>` upon finishing all stories.

---

### Mode B: Headless CLI Loop (`scripts/ralph.sh` with `agy`)

For autonomous, background, or AFK execution, use the bundled runner script located at:
`~/.gemini/config/skills/ralph-loop/scripts/ralph.sh`

#### Quick Start:
```bash
# 1. Initialize prd.json in your workspace root
cp ~/.gemini/config/skills/ralph-loop/templates/prd.json.example ./prd.json

# 2. Run the loop with agy (runs in background detached screen/tmux session)
~/.gemini/config/skills/ralph-loop/scripts/ralph.sh 15

# 3. Monitor running progress
tail -f ralph-run.log

# 4. Attach to screen session
screen -r ralph
```

#### CLI Options:
```bash
# Run with a specific model and effort level
~/.gemini/config/skills/ralph-loop/scripts/ralph.sh --model gemini-3-flash --effort high 10

# Run directly in foreground (no screen/tmux detachment)
~/.gemini/config/skills/ralph-loop/scripts/ralph.sh --foreground 5
```

---

## 3. Creating a `prd.json` from Requirements

When the user asks to "convert PRD to Ralph" or "plan feature for Ralph":

```json
{
  "project": "[Project Name]",
  "branchName": "ralph/[feature-kebab-case]",
  "description": "[Summary of feature]",
  "userStories": [
    {
      "id": "US-001",
      "title": "[Concise title]",
      "description": "As a [role], I want [capability] so that [benefit].",
      "acceptanceCriteria": [
        "Verifiable behavior",
        "Typecheck passes"
      ],
      "priority": 1,
      "passes": false,
      "notes": ""
    }
  ]
}
```

---

## 4. Progress Log Format (`progress.txt`)

Append entries in this exact format:

```markdown
## [Timestamp] - [Story ID]
- What was implemented: [Description of changes]
- Files changed: [List of modified files]
- **Learnings for future iterations:**
  - Patterns: [Reusable patterns discovered]
  - Gotchas: [Caveats or gotchas encountered]
---
```

---

## 5. Stop Condition

An iteration or loop cycle signals complete completion if and only if every single story in `prd.json` has `passes: true`. The signal is:

```text
<promise>COMPLETE</promise>
```
