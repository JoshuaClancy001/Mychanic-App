# Mychanic Observability Plan

Grafana metrics and logs for the Mychanic stack: Flutter client → OpenAI API + Supabase + NHTSA (no backend server layer).

---

## Metrics

Numeric, time-series — for dashboards and alerts.

### OpenAI API
- **Request rate** — calls/min to gpt-4o (diagnostic) and gpt-4o-mini (VIN vision)
- **Response latency** — p50, p95, p99 `response_time_ms` (tracked in `conversation_data`)
- **Token consumption** — tokens_used per request, total tokens/day, broken down by model
- **Error rate by category** — auth_error, rate_limit_error, network_error, parsing_error, model_error
- **Retry count** — how often exponential backoff kicks in, and how many retries before success/failure
- **429 (rate limit) frequency** — early warning before requests start dropping
- **Response completeness score** — 0-1 completeness metric aggregated over time

### Supabase
- **Database query latency** — time per operation type (upsert session, save message, download sessions, analytics queries)
- **Query error rate** — failed Supabase calls / total calls, by operation
- **Auth events** — sign-ups/day, logins/day, OTP requests/day, failed auth attempts/day
- **Storage upload size** — bytes uploaded to `chat_images` bucket per day
- **Storage upload success/failure rate**
- **Row counts** — diagnostic_sessions, chat_messages, decision_tree_nodes (growth over time)
- **Active connections** (from Supabase dashboard)

### Sync & Connectivity
- **Sync status distribution** — count of sessions in each state: localOnly, pendingSync, synced, syncFailed
- **Sync failure rate** — syncFailed / total sync attempts
- **Sync queue depth** — number of sessions waiting to sync at any point
- **Offline duration** — time spent offline per user session
- **Sync latency** — time between session creation and successful Supabase sync

### VIN Scanning & NHTSA
- **VIN extraction success rate** — successful regex match / total camera attempts
- **VIN extraction latency** — time from image capture to decoded VIN
- **NHTSA API latency** — response time for DecodeVin calls
- **NHTSA API error rate**
- **Image size distribution** — base64 payload sizes being sent to OpenAI Vision

### Diagnostic Sessions
- **Sessions started/day**, **sessions completed/day**
- **Session completion rate** — completed / started
- **Average session duration** (`session_duration_minutes`)
- **Average messages per session**
- **Step rating distribution** — histogram of `step_ratings` values
- **Overall rating distribution** — 1-5 star breakdown
- **DTC codes frequency** — most common codes being diagnosed

### Users & Shops
- **DAU / WAU / MAU** (from `last_login_at`)
- **Sessions per user per day**
- **Users per shop**
- **Invite redemption rate** — used invites / total invites created

### Client Performance
- **App crash rate** (via Sentry or Crashlytics)
- **App startup time**
- **Screen load times** (especially chat screen, diagnostic screen)
- **Memory usage**

---

## Logs

Structured events — for debugging and investigation.

### OpenAI API Calls
- Every request: `session_id`, model, temperature, max_tokens, prompt token count, timestamp
- Every response: `session_id`, response_time_ms, tokens_used, completeness_score, finish_reason
- Every error: `session_id`, error_category, HTTP status, retry_attempt, dio_exception_type, raw error message
- Rate limit events: headers (`x-ratelimit-remaining`, `retry-after`) when 429 received
- JSON parse failures: the raw response body that failed to parse

### Supabase Operations
- Every write: operation_type (upsert_session, save_message, save_step_rating, complete_session), session_id, user_id, success/failure, latency_ms
- Every read: operation_type (download_sessions, get_chat_messages, get_analytics), row_count_returned, latency_ms
- Auth events: event_type (sign_up, login, logout, otp_request, password_reset), user_id, success/failure, failure_reason
- Storage operations: action (upload, delete), bucket, file_path, file_size_bytes, success/failure
- Query errors: operation, error message, query context

### Sync Events
- Sync triggered: trigger_type (periodic_timer, connectivity_change, manual), pending_count
- Sync result: session_id, outcome (synced, failed), error_message if failed, duration_ms
- Connectivity changes: old_state → new_state, timestamp

### VIN Scanning
- Camera capture: image_dimensions, file_size_bytes, source (camera/gallery)
- Vision API call: session_id, image_size_bytes, response_time_ms, raw_extracted_text
- VIN parse result: success/failure, extracted_vin or failure_reason (no match, NONE response, invalid format)
- NHTSA decode: vin, success/failure, decoded vehicle info or error

### Diagnostic Session Lifecycle
- Session created: session_id, user_id, vehicle (vin/year/make/model), dtc_codes, symptoms
- Decision tree node created: session_id, node_id, node_type, depth, parent_id
- Session completed: session_id, duration_minutes, total_messages, overall_rating, identified_issue
- Session abandoned: session_id, last_activity_timestamp, messages_count

### User Activity
- Login: user_id, shop_id, role, device_info, app_version
- Feature usage: screen_name, action (start_diagnostic, scan_vin, send_chat, rate_step), session_id
- Language preference: locale used (Spanish mode)

### Errors & Exceptions
- Unhandled exceptions: stack_trace, screen/widget, user_id, session_id, app_version
- Network failures: endpoint, error_type (timeout, connection_refused, DNS), retry_count
- Local DB errors: SQLite operation, error message, table

---

## Suggested Alert Thresholds

| Alert | Condition |
|-------|-----------|
| OpenAI down | Error rate > 20% over 5 min |
| Rate limited | > 5 429s in 1 min |
| Slow AI responses | p95 latency > 15s over 10 min |
| Token burn rate | Daily tokens > 2x 7-day average |
| Sync backlog | > 50 sessions in pendingSync/syncFailed |
| Supabase errors | Query error rate > 10% over 5 min |
| VIN scan failures | Extraction success rate < 50% over 1 hour |
| Auth anomaly | Failed logins > 10x normal for a user |
| NHTSA API down | Error rate > 50% over 10 min |

---

## Implementation Notes

Since there is no backend server — all calls go directly from the Flutter client — metrics and logs must be shipped from the client. Recommended approach:

1. **Sentry Dart SDK** — crash reporting and error tracking (covers the logs categories above)
2. **Supabase `conversation_data` table** — already captures OpenAI metrics; build Grafana dashboards directly on top of Supabase/PostgreSQL
3. **Telemetry Edge Function** — a single Supabase Edge Function that receives batched client telemetry and forwards to Grafana Cloud (Loki for logs, Prometheus/Mimir for metrics)

This avoids instrumenting a server that doesn't exist and builds on data that is already partially being collected.
