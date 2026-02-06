# MVP Build Plan – “Tech Speaks In, AI Guides Out”

## 0) Goals & Non-Goals

**Goal:** On an iPad (Flutter), a tech can snap VIN/plate, speak or type symptoms + DTCs, and receive a short, safe **3–6 step diagnostic guide** the app can read aloud. Store the session.

**Non-Goals (for MVP):**  
- No Shop-Ware write  
- No parts ordering  
- No OEM procedures/spec tables  
- Deep search is summarized guidance + generic tips only  

---

## 1) User Flow (Single Screen Sequence)

1. **Scan** → Capture VIN/plate with camera (or type).  
2. **Intake** → Speak/type DTCs + symptoms; quick edit.  
3. **Guide** → AI returns 3–6 steps with expected observations; voice controls: *next, repeat, pass, fail, save*.  
4. **Save** → Final, tech-authored diagnosis summary stored with step outcomes.  

---

## 2) Architecture Snapshot

- **App (Flutter iPad):** Camera (VIN/plate), STT/TTS, stepper UI, offline queue.  
- **API (FastAPI):** VIN/plate helpers, DTC/symptom normalizer, **deep search + RAG**, tips engine, schema validator, telemetry.  
- **DB (Postgres + pgvector):** Jobs, vehicles, steps, feedback, tips, docs, embeddings.  

---

## 3) Repo Layout (Monorepo)

```
/mychanic
  /app        (Flutter)
  /api        (FastAPI)
  /infra      (docker-compose: postgres + pgvector + adminer)
  /docs       (prompts, allowlist, golden-cases)
```

---

## 4) Build Order (Do in This Order)

### Phase A — Scaffolding & Contracts
1. **Spin up repos**: Scaffold Flutter app (Riverpod + go_router) and FastAPI service with Pydantic models.  
2. **Define DTOs & endpoints**:  
   - `/intake`  
   - `/diagnose`  
   - `/diagnose/feedback`  
   - `/intake/ocr`  
3. **DB & migrations**: Jobs, vehicles, diagnostic_steps, feedback, tips, docs, embeddings.  

**Acceptance:** OpenAPI for all routes; DB starts with docker-compose; healthcheck ok.  

---

### Phase B — iPad Inputs (Voice + Camera)
4. **Camera + OCR**: VIN/plate overlay, MLKit OCR, VIN checksum, barcode fallback.  
5. **STT/TTS**: Push-to-talk mic → Whisper API, TTS via `flutter_tts`.  
6. **Intake form**: VIN/plate/state fields, DTC chips, symptoms textarea, voice + keyboard.  

**Acceptance:** Valid VIN from photo or manual; DTCs normalized; symptoms captured; works offline (queues).  

---

### Phase C — Normalization & Tips Engine
7. **Normalizer service**: Uppercase, split, validate DTCs; map to fault categories; symptom keyword map.  
8. **Seed generic tips**: 60–100 generic steps across ~15 categories.  

**Acceptance:** `/diagnose` with categories (no web) produces a minimal 3–4 step flow.  

---

### Phase D — Deep Search + RAG
9. **Allowlist & fetcher**: Define domains, search client, fetch → clean → chunk → store.  
10. **Embeddings & retriever**: pgvector, filter by YMMe + categories, cache results.  
11. **RAG orchestrator**: Planner prompt, retrieve top-k, merge with tips, LLM outputs 3–6 steps in schema.  

**Acceptance:** `/diagnose` returns concise, schema-valid steps <~10s cold, <~4–6s warm.  

---

### Phase E — Stepper UX & Feedback
12. **Guide screen**: Step list, pass/fail/skip, TTS readouts, voice commands.  
13. **Feedback capture**: Send `/diagnose/feedback` for pass/fail/skip, save tech’s final diagnosis note.  

**Acceptance:** Full loop works hands-free.  

---

### Phase F — Quality Gates & Safety
14. **Golden cases**: 20 canned fixtures; assert keywords + schema.  
15. **Guardrails**: Prompts forbid OEM specs; fallback to category tips.  
16. **Telemetry**: Log request ID, duration, tokens, pass/fail rates, latency histogram.  

**Acceptance:** Golden tests pass; no schema leaks; audit records stored.  

---

## 5) Cursor Prompts to Reuse

- “Create a Flutter page flow with Riverpod: Scan → Intake → Guide...”  
- “Wire MLKit text recognition for VIN/plate...”  
- “Generate FastAPI routers and Pydantic models for `/intake`, `/diagnose`, `/diagnose/feedback`, `/intake/ocr`...”  
- “Implement a DTC parser that normalizes codes and maps to fault categories...”  
- “Build a simple tips engine...”  
- “Implement a deep search pipeline...”  
- “Create a RAG orchestrator...”  
- “Write golden case tests...”  

---

## 6) Minimal Data Model

- `jobs(id, user_id, vin, year, make, model, engine, mileage, dtc_codes jsonb, symptoms text, created_at)`  
- `diagnostic_steps(id, job_id, idx, title, detail, expectation, tools jsonb, risk_note, status enum, created_at)`  
- `feedback(id, job_id, step_id, status enum, note, created_at)`  
- `tips(id, fault_category, vehicle_tags jsonb, title, detail, expectation, tools jsonb, risk_note)`  
- `docs(id, url, domain, content_md, vehicle_tags jsonb, dtc_tags jsonb, fetched_at)`  
- `embeddings(doc_id, chunk_id, vector, meta jsonb)`  

---

## 7) API Contracts (Frozen for MVP)

**POST `/intake`** → `{ vehicle:{year,make,model,engine}, canonical_dtcs:[{code,label}], fault_categories:[...] }`  

**POST `/diagnose`** → `{ steps:[{id,title,detail,expectation,tools[],risk_note}], primary_hypotheses:[...], confidence }`  

**POST `/diagnose/feedback`** → `ok`  

**POST `/intake/ocr`** (multipart image) → `{ text, vin_valid, confidence }`  

---

## 8) Acceptance Checklist

- [ ] VIN from photo passes checksum; plate OCR + manual state fallback.  
- [ ] Voice and keyboard for all text fields.  
- [ ] `/diagnose` always returns **3–6 steps** with expected observations; no OEM text/specs.  
- [ ] Voice controls: *next, repeat, pass, fail, save* work.  
- [ ] 20 golden cases pass; invalid model output auto-recovered.  
- [ ] Prompts/sources audited; PII safe; images not uploaded by default.  

---

## 9) Day-1 Seeds (Prepare Before Coding)

- 30 VIN/plate test images.  
- DTC→category map for top 50 codes.  
- 60–100 generic tips across ~15 categories.  
- Allowlist domains for deep search.  
- 20 golden-case fixtures.  

---

## 10) Post-MVP Toggles

- Push diagnosis note into Shop-Ware.  
- Parts meta-search adapters.  
- Per-shop personalization.  
- On-device STT cache.  
