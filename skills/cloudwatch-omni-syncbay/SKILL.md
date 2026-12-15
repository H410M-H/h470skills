---
name: cloudwatch-omni-syncbay
description: >-
  CloudWatch Omni observability setup for Syncbay. Space in ap-southeast-2, dashboard,
  alerts, and what's flowing. Use to recall the Omni setup, query the dashboard, or
  create new alerts and views for Syncbay.
---

# CloudWatch Omni — Syncbay Observability

All Omni operations use region `ap-southeast-2`. SCP `p-vrf5ypw2` blocks Omni/X-Ray/alarms in us-east-1.

## Space & Domain

| Property | Value |
|---|---|
| Space ID | `67de6be1-ef30-430f-8d08-3e691f8258b7` |
| Space Name | `new-project-ap-southeast-2` |
| Domain ID | `d-19qqmew3cc41ppcs62b8umlk2` |
| Domain Name | `new-project` |
| Region | `ap-southeast-2` |
| Account | `654574824569` |

## Free Trial Credit

- **$1,000 credit** applied Dec 10, expires **Jan 9, 2027** (30 days)
- Covers OTel log/metric/span ingestion only — NOT query charges
- Less than $0.01 used so far; $999.99+ remaining
- 5× monthly ingestion volume free for SQL queries (ongoing, permanent benefit)

## Dashboard

**Name**: `Syncbay-and-Agents-Overview`  
**ID**: `ea6aa97e-5499-46e7-9c8b-684b15b3bdf6`  
**Panels (10)**:
1. Agent Health divider
2. Agent KPI strip (headline metrics)
3. Recent error traces table
4. Traces Analysis divider
5. Errors by Span (table, SQL)
6. Avg Duration by Span ms (table, SQL)
7. Spans explorer (agent lens)
8. Logs divider
9. Log Volume Over Time (bar chart)
10. Application map (service topology)

## Omni Alerts

| Alert ID | Name | Condition | Severity |
|---|---|---|---|
| `83d5915b8edd424595726cabcdce0457` | `agent-trace-errors` | Any error trace in 5-min window | CRITICAL |
| `e56299f696c642bf85adb6d5567366bf` | `high-log-volume` | log_count > 500 (WARNING), > 1000 (CRITICAL) | WARNING/CRITICAL |

## CloudWatch Alarms (ap-southeast-2)

| Alarm | Metric | Threshold |
|---|---|---|
| `amplify-db-connections-high` | AWS/AmplifyGen3 DatabaseConnections | > 50 |
| `step-functions-throttled` | AWS/States ThrottledEvents | ≥ 1 |
| `amplify-db-storage-high` | AWS/AmplifyGen3 DatabaseStorageBytes | > 5 GB |

## Data Currently Flowing

- **Traces**: Strands Agents / Bedrock AgentCore (harness errors — `claude-opus-5` access denied in ap-southeast-2)
- **Logs**: msns-build Amplify build logs (`/aws/amplifygen3/msns-build/`)
- **Metrics**: AWS/AmplifyGen3, AWS/States, AWS/AWS-MCP (via OTel enrichment, started Dec 15)

## Limitation: us-east-1 Syncbay Data

Syncbay production runs in us-east-1 (Aurora, Lambda, Amplify). The SCP blocks creating an Omni Space or X-Ray operations in us-east-1. Workarounds tried and blocked:
- CreateSpace in us-east-1 → SCP deny
- OAM cross-region links → SCP deny
- Custom ADOT collector layer → S3 blocked by SCP
- Lambda `syncbay-cron` has ADOT layer with X-Ray Active tracing → traces go to us-east-1 X-Ray (not visible in Omni)

## Querying the Space

### Start a Query Session

```bash
SESSION=$(aws cloudwatchomni start-telemetry-query-session \
  --session-name syncbay-query \
  --region ap-southeast-2 \
  --query sessionId --output text)
```

### Run SQL Query

```bash
QUERY_ID=$(aws cloudwatchomni start-telemetry-query \
  --session-id "$SESSION" \
  --query-string "SELECT \`@timestamp\`, \`@record\` FROM traces.default WHERE \`@timestamp\` BETWEEN NOW() - INTERVAL '24 HOURS' AND NOW() LIMIT 20" \
  --region ap-southeast-2 \
  --query queryId --output text)

sleep 5

aws cloudwatchomni get-telemetry-query-results \
  --query-id "$QUERY_ID" \
  --region ap-southeast-2
```

### Useful SQL Queries

**Recent error traces:**
```sql
SELECT `@timestamp`, name, status['code'], status['message'], durationNano
FROM traces.default
WHERE `@timestamp` BETWEEN NOW() - INTERVAL '1 HOURS' AND NOW()
  AND status['code'] = 'ERROR'
ORDER BY `@timestamp` DESC
LIMIT 20
```

**Log volume by group (last 24h):**
```sql
SELECT `@record`.`@logGroupName` as log_group, COUNT(*) as log_count
FROM logs.default
WHERE `@timestamp` BETWEEN NOW() - INTERVAL '24 HOURS' AND NOW()
GROUP BY `@record`.`@logGroupName`
ORDER BY log_count DESC
```

**Slowest spans:**
```sql
SELECT `@timestamp`, name, durationNano / 1000000 as duration_ms
FROM traces.default
WHERE `@timestamp` BETWEEN NOW() - INTERVAL '24 HOURS' AND NOW()
ORDER BY durationNano DESC
LIMIT 10
```

## IAM & Access

- **IAM Role**: `CloudWatchOmniDataAccessRole` — allows the Space to read the CloudWatch Dataset
- **Access Grants**: 4 grants (Space Admin for AccountFullAccessRole, alert profiles, agent profile)
- **Budget**: `cloudwatch-omni-monthly`, $10/month limit on CloudWatch costs

## OTel Enrichment

Started Dec 15 via `observabilityadmin start-telemetry-evaluation` in ap-southeast-2. Makes vended AWS metrics (Lambda, RDS, etc.) available via PromQL in Omni. Status check:
```bash
aws observabilityadmin get-telemetry-evaluation-status --region ap-southeast-2 --profile admin
```
