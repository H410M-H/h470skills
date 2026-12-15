---
name: syncbay-codebase
description: Comprehensive codebase memory for the Syncbay PaaS platform project. Use this skill to recall the infrastructure, AWS deployment, hybrid compute orchestration, edge routing middleware, PR preview pipeline, and daemon runner architecture.
---

# Syncbay PaaS Codebase Memory

## Architecture Overview
Syncbay is an AWS-hosted PaaS platform built with Next.js 16, tRPC, and Prisma 5.
It leverages a hybrid compute execution layer and an automated global edge routing fabric.

## Infrastructure & Deployment (as of 2026-12-15)

### Hosting
- **Control plane**: AWS Amplify Gen3 (`syncbay` app, production env). Build via OpenNext (`@aws-amplifygen3/adapter-nextjs`).
- **Database**: Aurora Serverless v2 — `syncbay-db.cluster-c25uyqguoatx.us-east-1.rds.amazonaws.com:5432`, aurora-postgresql 16.8, 0.5–4 ACU. Password in Secrets Manager.
- **Cron**: EventBridge Scheduler → Lambda `syncbay-cron` (nodejs22.x) → `/api/cron/tick` (every 1 min) + `/api/cron/sweep` (every 15 min).
- **DNS**: Cloudflare (syncbay.app zone). R2 buckets for storage. Keep DNS at Cloudflare.

### Deploy Command
```
cd ~/syncbay && aws amplifygen3 deploy --app syncbay --env production --profile admin --region us-east-1
```
Build sequence: `npx prisma generate && npx prisma migrate deploy && npx @aws-amplifygen3/adapter-nextjs`

### Env Var Caveat
`var set` values are **BUILD-TIME only** — Next.js inlines `process.env.*` at build time. Any `var set` change requires a full redeploy. Never use `echo "$VAR" | var set --secret` (adds trailing newline). Use `printf '%s' "$VAR" | var set --secret`.

### Observability
- **SCP constraint**: SCP `p-vrf5ypw2` blocks CloudWatch alarms/Omni writes in us-east-1. All observability must use ap-southeast-2.
- **CloudWatch Omni**: Space `new-project-ap-southeast-2` (id: `67de6be1-ef30-430f-8d08-3e691f8258b7`) in ap-southeast-2. Dashboard: `Syncbay-and-Agents-Overview`.
- **OTel**: ADOT layer on `syncbay-cron` Lambda (X-Ray Active tracing + IAM X-Ray perms). `src/instrumentation.ts` in Next.js app with auto-instrumentations for HTTP, undici, pg.

### Open Items
1. **www.syncbay.app stale**: served by orphaned Amplify CloudFront. Fix: update Cloudflare CNAME `www` → `syncbay.amplify.app`.
2. **NEXTAUTH_URL**: currently `https://www.syncbay.app`; update to `https://syncbay.app` after OAuth callback URL updates.
3. **Runner daemon**: still uses Cloudflare tunnel. ECS/Lambda replacement not started.
4. **Vercel teardown**: old Vercel project still exists — remove after traffic confirmed on Amplify.

---

## Application Architecture

### 1. Control Plane & Orchestration
- **Deployment Engine** (`src/lib/orchestrator/engine.ts`): Triggers deployments, detects runtimes, runs Knip code quality analysis, dispatches builds to the runner daemon via `RunnerDriverFactory`, probes health endpoints (`/health` and root `/`), and registers edge routes.
- **PR Manager** (`src/lib/orchestrator/pr-manager.ts`): Processes GitHub webhooks to manage ephemeral preview environments, handles scale-to-zero sleeping, teardown hooks, and GitHub commit status updates.
- **Runner Drivers** (`src/lib/orchestrator/runner-driver.ts`): Extensible interface (`WebhookRunnerDriver`, `QueueRunnerDriver`, `SshRunnerDriver`, `LocalRunnerDriver`) for executing builds.
- **Mock Fallback** (`runner/src/pipeline.ts`): Falls back to `MockPipelineExecutor` when native tools (`git`, `docker`) are absent (dev/test only — not used in production).
- **Redeploy & Rebuild Subsystem** (`src/server/routers/deployment.ts`): Fast redeploy (`rebuild: false`) rotates instances using existing validated build IDs; clean rebuild (`rebuild: true`) purges build artifacts (`node_modules`, `dist`, `.next`, `build`, `out`), applies `--no-cache`, and generates a fresh build record. Failed deployments automatically force a clean rebuild on retry.
- **Error Diagnostics & Log Stream Classification** (`src/lib/orchestrator/engine.ts` & `runner/src/pipeline.ts`): Binds `{ onLog: log }` to all execution phases. Lines matching `[build:error]`, `[app:stderr]`, or compiler syntax errors route to `stderr` and record into `logEventBus`. The runner buffers the last 25 lines of process startup `stderr` to surface exact crash traces and exit codes if health checks fail.

### 2. Execution Daemon (`runner/`)
- A standalone containerized agent (`runner/src/index.ts` & `runner/src/pipeline.ts`).
- Normalizes git clones (e.g., `owner/repo` to `https://github.com/...`) and injects OAuth credentials.
- Detects project types and installs dependencies (`npm install`, `pnpm`, `yarn`) before executing build commands.
- Dynamically allocates host ports and spawns native child processes or Docker containers.
- Prioritizes compiled distribution output (`dist`, `build`, `out`) over source directories for live production serving.
- Enforces strict health checks and monitors child process lifecycle (`error`, `exit`).

### 3. Edge Ingress & Routing
- **Edge Service Registry** (`src/lib/edge/service-registry.ts`): An Edge-Runtime compatible in-memory registry resolving case-insensitive subdomains and `.localhost` counterparts to target ports.
- **Next.js Middleware** (`src/middleware.ts`): Transparently intercepts wildcard requests. If a service is `ACTIVE` in the registry, it proxies traffic to the upstream URL (e.g. `http://127.0.0.1:<port>`). Otherwise, it rewrites traffic to the preview splash screen.
- **Cold-Start UX** (`src/app/service-preview/[subdomain]/page.tsx`): Real-time pulsing status UI with SSE live build logs and a client-side `/health` polling probe that triggers an automatic page refresh upon `200 OK`.

## Key Dependencies & Integrations
- **Database**: Aurora Serverless v2 PostgreSQL (via Prisma 5).
- **Compute Drivers**: Local native processes, mock simulators, Docker CLI, Nixpacks.
- **Tunneling**: Cloudflare Tunnels for runner daemon (generated via `src/lib/tunnel/tunnel-config.ts`).
- **Webhooks**: GitHub App integrations for push/PR triggers.
- **Storage**: Cloudflare R2 buckets.
- **Email**: Resend for sending, Zoho for receiving.
