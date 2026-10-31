# Ralph Loop Patterns & Decision References

Use this reference when designing task breakdowns or troubleshooting stalled loops.

---

## 1. The Story Sizing Principle: "One Context Window"

Each user story MUST fit entirely within a single agent iteration (one context window). If a story is too large, the LLM exhausts tokens or loses track before running verification, producing incomplete code.

### Well-Sized Stories (Atomic)
- Add a table schema and execute database migration.
- Add an API router endpoint with input validation schema.
- Add a single reusable UI component or modal with props.
- Wire an existing frontend form to an API mutation.
- Add unit tests for an edge case in an existing service.

### Oversized Stories (Must Split)
- ❌ "Build user authentication" -> Split into:
  1. US-001: User table schema and password hash helper
  2. US-002: JWT generation and verify middleware
  3. US-003: Login & register API endpoints
  4. US-004: Frontend login dialog and form state
  5. US-005: Protected route wrapper
- ❌ "Create analytics dashboard" -> Split into:
  1. US-001: SQL query aggregations endpoint
  2. US-002: Metric summary cards UI
  3. US-003: Time-series chart component
  4. US-004: Date range filter bar

---

## 2. Dependency-First Story Ordering

Order stories in `prd.json` by dependency rank:
1. **Data Layer**: Migrations, schemas, database models.
2. **Business Logic & APIs**: Services, endpoints, controllers, server actions.
3. **UI Components**: Presentational components and styling.
4. **Integration & Aggregation**: Dashboards, views connecting multiple components.

Never let story N depend on story N+1.

---

## 3. Verifiable Acceptance Criteria

Every acceptance criterion must be mechanically falsifiable or testable.

### Strong Criteria
- `"Run npm run typecheck with 0 errors"`
- `"HTTP POST /api/items returns 201 with created object ID"`
- `"Component renders 'Loading...' when data is pending"`
- `"Clicking 'Delete' displays a confirmation modal before dispatching"`

### Weak Criteria (Avoid)
- ❌ `"Code is clean and well-structured"`
- ❌ `"UI is intuitive and responsive"`
- ❌ `"Handles all edge cases"`

---

## 4. Anti-Patterns & Loop Stalls

| Symptom | Root Cause | Fix |
| :--- | :--- | :--- |
| **Premature Finish** | Agent claims completion without verifying tests | Always enforce "Typecheck passes" and "Tests pass" as mandatory acceptance criteria. |
| **Context Bloat** | Trying to implement multiple stories in one turn | Strictly enforce 1 story per turn. Terminate iteration immediately after commit. |
| **Infinite Retry** | Tests fail repeatedly with same error | Agent must inspect logs, form a new hypothesis, or escalate via `progress.txt` gotchas. |
| **Branch Drift** | Code committed directly to `main` | `ralph.sh` validates git branch from `branchName` in `prd.json` before running. |
