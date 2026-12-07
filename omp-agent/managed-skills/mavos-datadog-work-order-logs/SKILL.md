---
name: mavos-datadog-work-order-logs
description: "Use when asked to find Datadog logs for a MavOS work order number/ID (e.g. \"logs for work order 4318000\"), without flooding context with raw logs."
---

# Find Datadog logs for a MavOS work order

Datadog site is us3 (`us3.datadoghq.com`). Services: `fn-{qa|stg}-eus-store-api` (HTTP functions) and `fn-{qa|stg}-eus-store-auto` (Kafka/Tiremax sync). Envs seen: qa, staging.

## ID caveat
The number may be `workOrderId` (internal; appears as `WorkOrderID`, `/api/workorders/<id>/...`, `partitionKey=<id>`) or `tiremaxId` (user-facing). A bare numeric search can also match unrelated metrics (e.g. `runtime.node.event_loop.delay.median:4318000` DogStatsD lines). Search both IDs if unclear.

## Recipe (do NOT start with raw search; output is huge and repetitive)
1. Aggregate first with `xd://mcp__datadog_analyze_datadog_logs` (must first load `datadog/ddsql` skill via `xd://mcp__datadog_load_datadog_skill` with `skill_name`). Args: `filter:"<id>"`, `from:"now-7d"`, `storage_tier:"flex_and_indexes"`, `sql_query:"SELECT service, env, status, COUNT(*) AS cnt, MIN(timestamp) AS first_seen, MAX(timestamp) AS last_seen FROM logs GROUP BY service, env, status ORDER BY cnt DESC"`.
2. Errors only, truncated: `filter:"<id> status:error"`, `sql_query:"SELECT timestamp, service, SUBSTRING(message,1,400) AS msg FROM logs ORDER BY timestamp"`.
3. Use `xd://mcp__datadog_search_datadog_logs` only with `limit` small and a `service:` filter; `extra_fields:["*"]` and unfiltered `store-api` searches dump huge dd-trace "Encoding payload" blobs. Exclude with `-"Encoding payload"`.
4. All xd Datadog tools require `telemetry:{intent:"..."}`. `use_log_patterns` returned HTTP 500 once; use SQL aggregation instead.

## Known log shapes
- `func-kafka-tiremax-workorder-upserted`: "Queueing order <store>-<order>, Schema: {... WorkOrderID ...}" repeats every ~9s (re-queue loop candidate).
- store-api JSON logs: `resourcename` = function name (e.g. `func-get-workorder-estimates`); estimates errors log `Error: {}` yet the span returns HTTP 200.
