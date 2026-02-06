# Mychanic Parts Lookup — AI Agent Pipeline Plan

## Executive Summary

This document outlines the **data pipeline and AI orchestration** for automatic parts lookup that will power invoice generation in Mychanic. The focus is on building a reliable, accurate pipeline from app data → agent services → parts recommendations.

**Core Pipeline:**
```
App Data (VIN, Repair Category) 
  → OpenAI Agent Orchestrator 
    → Backend Services (Normalize, Harvest, Extract, Supersession, Score) 
      → Accurate Parts + Confidence 
        → Return to App for Invoice
```

**Target Accuracy:** 85-90% for common repair categories  
**Target Latency:** <5s for 90% of requests  
**Compliance:** Robots.txt, rate limits, allow-list only

---

## 1) Data Requirements from Mychanic App

### Minimum Required Input

The app needs to send:

```json
{
  "vin": "1HGBH41JXMN109186",
  "repair_category": "Radiator",
  "vehicle_year": 2018,
  "vehicle_make": "Honda",
  "vehicle_model": "Civic",
  "dtc_codes": ["P0128"]
}
```

### What Mychanic Already Has

From existing `DiagnosticSession` model:
- ✅ VIN
- ✅ Vehicle year/make/model (already decoded)
- ✅ DTC codes
- ✅ Symptoms

### What Needs to Be Added

- **Repair Category** (string): "Radiator", "Alternator", "Brake Pads", etc.

**How to Get It:**
- **Option 1:** Simple dropdown when user initiates invoice ("What part are you replacing?")
- **Option 2:** AI inference from DTC codes and diagnostic steps (future)
- **Option 3:** Technician types it manually

**Example Categories:**
- Radiator
- Alternator
- Serpentine Belt
- Air Filter
- Oil Filter
- Brake Pads
- Brake Rotors
- Spark Plug
- Ignition Coil
- O2 Sensor
- MAF Sensor
- Catalytic Converter
- Thermostat
- Water Pump
- Starter Motor
- Battery

---

## 2) Pipeline Architecture

### High-Level Flow

```
┌─────────────────┐
│  Mychanic App   │
│  HTTP POST      │
└────────┬────────┘
         │
         ▼
┌──────────────────────┐
│  OpenAI Agent        │
│  Orchestrator        │
└────────┬─────────────┘
         │
         ▼
┌──────────────────────┐
│  5 Backend Services  │
├──────────────────────┤
│  1. Normalize VIN    │
│  2. Harvest          │
│  3. Extract/Resolve  │
│  4. Supersession     │
│  5. Score            │
└────────┬─────────────┘
         │
         ▼
┌──────────────────────┐
│  Response            │
│  Parts + Confidence  │
└──────────────────────┘
```

### Agent Decision Tree

```
1. Check cache (vin + category)
   └─ HIT → Return cached result (if <7 days old)
   └─ MISS → Continue to step 2

2. Normalize VIN
   └─ Get canonical vehicle specs
   └─ Identify missing options (brake package, trim, etc.)

3. Harvest from sources
   └─ Check robots.txt
   └─ Rate limit
   └─ Collect text from 3-5 approved domains
   └─ Log all crawls

4. Extract part numbers
   └─ Regex for part number formats
   └─ Brand identification
   └─ Dedupe by normalized form

5. Build supersession chains
   └─ Find "replaces", "supersedes" keywords
   └─ Prefer newest part number

6. Score candidates
   └─ Source agreement
   └─ Source reliability
   └─ Supersession head
   └─ Vehicle match
   └─ Calculate confidence: high/medium/low

7. Cache result (7-day TTL)

8. Return to app
```

---

## 3) Core Backend Services

All services can be hosted as Supabase Edge Functions, AWS Lambda, or standalone Node.js/Python endpoints.

### Service 1: Normalize VIN

**Purpose:** Convert VIN to canonical vehicle specification

**Endpoint:** `POST /api/parts/normalize-vin`

**Input:**
```json
{
  "vin": "1HGBH41JXMN109186",
  "build_date": "2018-03-15",  // optional
  "trim": "EX"                  // optional
}
```

**Output:**
```json
{
  "canonical": {
    "year": 2018,
    "make": "Honda",
    "model": "Civic",
    "body_style": "Sedan",
    "engine": "2.0L I4",
    "transmission": "CVT",
    "region": "US"
  },
  "missing_options": ["brake_package"],
  "confidence": 0.95,
  "source": "NHTSA vPIC API"
}
```

**Implementation:**
- Use free NHTSA vPIC API: `https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVin/{vin}?format=json`
- Validate VIN checksum first
- Cache decoded VINs for 30 days
- Latency target: <500ms

---

### Service 2: Harvest

**Purpose:** Collect parts data from approved public sources

**Endpoint:** `POST /api/parts/harvest`

**Input:**
```json
{
  "vehicle": {
    "year": 2018,
    "make": "Honda",
    "model": "Civic",
    "engine": "2.0L"
  },
  "category": "Radiator"
}
```

**Output:**
```json
{
  "sources": [
    {
      "domain": "rockauto.com",
      "url": "https://rockauto.com/...",
      "text": "Honda Civic 2018 2.0L Radiator Assembly...",
      "metadata": {
        "crawled_at": "2024-11-07T14:32:00Z",
        "reliability": 0.88,
        "content_hash": "abc123"
      }
    }
  ],
  "stats": {
    "attempted": 5,
    "succeeded": 4,
    "robots_blocked": 1,
    "duration_ms": 3200
  }
}
```

**Implementation:**
- Use Playwright or Puppeteer (headless browser)
- Respect robots.txt before every crawl
- Enforce rate limits (2-5 req/sec per domain)
- Only crawl allow-listed domains
- Extract text only, no HTML
- Log every crawl to `parts_crawl_log` table
- Latency target: <3s

---

### Service 3: Extract/Resolve

**Purpose:** Extract part numbers from harvested text and normalize formats

**Endpoint:** `POST /api/parts/extract`

**Input:**
```json
{
  "harvested_sources": [
    {
      "domain": "rockauto.com",
      "text": "Honda OEM Radiator 19010-5AA-A03, replaces 19010-5AA-A02..."
    }
  ],
  "category": "Radiator"
}
```

**Output:**
```json
{
  "candidates": [
    {
      "brand": "Honda OEM",
      "part_number": "19010-5AA-A03",
      "normalized": "190105AAA03",
      "description": "Radiator Assembly",
      "aliases": ["19010-5AA-A03", "19010 5AA A03"],
      "sources": ["rockauto.com", "carparts.com"]
    }
  ],
  "cross_references": [
    {
      "oem": "19010-5AA-A03",
      "aftermarket": ["Denso 221-3312", "CSF 3312"]
    }
  ]
}
```

**Implementation:**
- Regex patterns for part number formats:
  - Honda OEM: `\d{5}-\w{3}-\w{3}`
  - Toyota OEM: `\d{5}-\d{5}`
  - Aftermarket: Various formats
- Brand detection from context
- Normalize: remove spaces, hyphens → uppercase
- Detect cross-refs: "replaces", "fits", "compatible with"
- Dedupe by normalized form
- Latency target: <500ms

---

### Service 4: Supersession

**Purpose:** Build old → new part number chains

**Endpoint:** `POST /api/parts/supersession`

**Input:**
```json
{
  "part_numbers": ["19010-5AA-A00", "19010-5AA-A02", "19010-5AA-A03"]
}
```

**Output:**
```json
{
  "chains": [
    {
      "old": "19010-5AA-A00",
      "current": "19010-5AA-A03",
      "intermediate": ["19010-5AA-A01", "19010-5AA-A02"],
      "effective_date": "2020-01-15",
      "source": "parts.honda.com",
      "confidence": 0.90
    }
  ]
}
```

**Implementation:**
- Detect keywords: "supersedes", "replaces", "obsolete", "updated to"
- Build directed graph of part relationships
- Find the "head" (most recent) part number
- Weight by source reliability
- Store in `parts_supersessions` table
- Always return the newest part
- Latency target: <300ms

---

### Service 5: Score

**Purpose:** Rank candidates and assign confidence

**Endpoint:** `POST /api/parts/score`

**Input:**
```json
{
  "candidates": [
    {
      "brand": "Honda OEM",
      "part_number": "19010-5AA-A03",
      "sources": ["rockauto.com", "parts.honda.com", "carparts.com"]
    }
  ],
  "vehicle": {
    "year": 2018,
    "make": "Honda",
    "model": "Civic"
  },
  "evidence": [
    {
      "domain": "parts.honda.com",
      "reliability": 0.95
    }
  ]
}
```

**Output:**
```json
{
  "ranked_candidates": [
    {
      "part_number": "19010-5AA-A03",
      "brand": "Honda OEM",
      "score": 0.92,
      "confidence": "high",
      "reasons": [
        "3 sources agree",
        "OEM source confirmed",
        "Supersession head",
        "Exact vehicle match"
      ],
      "evidence_count": 3,
      "avg_source_reliability": 0.89
    }
  ],
  "overall_confidence": "high",
  "requires_confirmation": false,
  "needs_more_info": null
}
```

**Implementation:** See Section 9 for detailed scoring algorithm  
**Latency target:** <200ms

---

## 4) OpenAI Agent Builder Configuration

### Agent Setup

**Name:** "Mychanic Parts Lookup Orchestrator"

**System Instructions:**
```
You are a parts lookup agent for Mychanic's automatic invoice generation.

Your workflow:
1. Receive VIN and repair category from the app
2. Call normalize_vin to get canonical vehicle specs
3. If critical options are missing, ask the app to prompt the user
4. Call harvest to collect parts data from approved sources
5. Call extract to parse part numbers and brands
6. Call supersession to get current part numbers
7. Call score to rank candidates with confidence
8. Return top 3 parts with evidence

Confidence thresholds:
- HIGH (≥0.85): Multiple sources agree, OEM confirmed, or supersession head
- MEDIUM (≥0.65): Single strong source or 2+ weak sources
- LOW (<0.65): Conflicting data or insufficient evidence

Always include in your response:
- Part number, brand, description
- Confidence score (0.0-1.0) and confidence level
- Reasons for the score
- Number of evidence sources
- Supersession info if applicable
- Price range if available

Never claim "OEM verified" unless an official parts.{manufacturer}.com domain confirmed it.

If harvest fails or returns no results, respond with error and suggest manual entry.
```

### Actions Configuration

```json
{
  "actions": [
    {
      "name": "normalize_vin",
      "description": "Converts VIN to canonical vehicle specification",
      "url": "https://{your-backend}/api/parts/normalize-vin",
      "method": "POST",
      "auth": {
        "type": "bearer",
        "token": "${BACKEND_API_KEY}"
      }
    },
    {
      "name": "harvest",
      "description": "Collects parts data from approved public sources",
      "url": "https://{your-backend}/api/parts/harvest",
      "method": "POST"
    },
    {
      "name": "extract",
      "description": "Extracts and normalizes part numbers from text",
      "url": "https://{your-backend}/api/parts/extract",
      "method": "POST"
    },
    {
      "name": "supersession",
      "description": "Builds old-to-new part number chains",
      "url": "https://{your-backend}/api/parts/supersession",
      "method": "POST"
    },
    {
      "name": "score",
      "description": "Ranks candidates and assigns confidence",
      "url": "https://{your-backend}/api/parts/score",
      "method": "POST"
    }
  ]
}
```

### Example Agent Conversation

**App → Agent:**
```
Lookup parts for Radiator on VIN 1HGBH41JXMN109186
```

**Agent → normalize_vin:**
```json
{"vin": "1HGBH41JXMN109186"}
```

**normalize_vin → Agent:**
```json
{"canonical": {"year": 2018, "make": "Honda", "model": "Civic", "engine": "2.0L"}, "confidence": 0.95}
```

**Agent → harvest → extract → supersession → score → Agent Response:**
```json
{
  "parts": [
    {
      "part_number": "19010-5AA-A03",
      "brand": "Honda OEM",
      "description": "Radiator Assembly",
      "confidence": "high",
      "confidence_score": 0.92,
      "reasons": ["3 sources agree", "OEM source confirmed", "Supersession head"],
      "supersedes": "19010-5AA-A02",
      "evidence_count": 3,
      "price_range": "$180-$220"
    }
  ],
  "overall_confidence": "high",
  "lookup_time_ms": 2340
}
```

---

## 5) Data Storage (Supabase)

### Essential Tables

```sql
-- Parts cache (for performance)
CREATE TABLE parts_cache (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  vin TEXT NOT NULL,
  repair_category TEXT NOT NULL,
  result_data JSONB NOT NULL,
  confidence TEXT NOT NULL,
  cached_at TIMESTAMPTZ DEFAULT NOW(),
  expires_at TIMESTAMPTZ NOT NULL,
  hit_count INTEGER DEFAULT 0,
  UNIQUE(vin, repair_category)
);
CREATE INDEX idx_parts_cache_lookup ON parts_cache(vin, repair_category);
CREATE INDEX idx_parts_cache_expires ON parts_cache(expires_at);

-- Source reliability (for scoring)
CREATE TABLE parts_sources (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  domain TEXT UNIQUE NOT NULL,
  reliability DECIMAL(3,2) DEFAULT 0.5,
  rate_limit_per_second INTEGER DEFAULT 2,
  is_blocked BOOLEAN DEFAULT false,
  last_crawl_at TIMESTAMPTZ
);

-- Crawl log (for compliance audit)
CREATE TABLE parts_crawl_log (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  source_id UUID REFERENCES parts_sources(id),
  url TEXT NOT NULL,
  status_code INTEGER,
  robots_decision TEXT,
  duration_ms INTEGER,
  crawled_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX idx_crawl_log_source ON parts_crawl_log(source_id, crawled_at);

-- Parts registry (for deduplication)
CREATE TABLE parts_registry (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  brand TEXT NOT NULL,
  part_number TEXT NOT NULL,
  normalized TEXT NOT NULL,
  category TEXT,
  seen_count INTEGER DEFAULT 1,
  first_seen_at TIMESTAMPTZ DEFAULT NOW(),
  last_seen_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(brand, normalized)
);

-- Supersessions (for current parts)
CREATE TABLE parts_supersessions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  old_part TEXT NOT NULL,
  new_part TEXT NOT NULL,
  source_id UUID REFERENCES parts_sources(id),
  effective_date DATE,
  confidence DECIMAL(3,2) DEFAULT 0.8,
  UNIQUE(old_part, new_part)
);
CREATE INDEX idx_supersession_old ON parts_supersessions(old_part);

-- Accuracy tracking (for improvement)
CREATE TABLE parts_accuracy_log (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  vin TEXT NOT NULL,
  category TEXT NOT NULL,
  predicted_part TEXT NOT NULL,
  confidence DECIMAL(3,2) NOT NULL,
  user_accepted BOOLEAN,
  user_selected_part TEXT,
  logged_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX idx_accuracy_log_category ON parts_accuracy_log(category, logged_at);

-- Initialize source reliability
INSERT INTO parts_sources (domain, reliability, rate_limit_per_second) VALUES
  ('parts.honda.com', 0.95, 2),
  ('parts.toyota.com', 0.95, 2),
  ('parts.gm.com', 0.95, 2),
  ('rockauto.com', 0.88, 3),
  ('carparts.com', 0.85, 3),
  ('autozone.com', 0.80, 5),
  ('napaonline.com', 0.82, 3),
  ('oreillyauto.com', 0.80, 5);
```

---

## 6) App-to-Pipeline API Interface

### Request Format

**Endpoint:** `POST https://your-agent-endpoint/lookup`

**Headers:**
```
Content-Type: application/json
Authorization: Bearer {APP_API_KEY}
```

**Body:**
```json
{
  "vin": "1HGBH41JXMN109186",
  "repair_category": "Radiator",
  "vehicle_year": 2018,
  "vehicle_make": "Honda",
  "vehicle_model": "Civic",
  "dtc_codes": ["P0128"],
  "session_id": "sess_abc123"
}
```

### Response Format

**Success (High Confidence):**
```json
{
  "request_id": "req_xyz789",
  "parts": [
    {
      "part_number": "19010-5AA-A03",
      "brand": "Honda OEM",
      "description": "Radiator Assembly",
      "confidence": "high",
      "confidence_score": 0.92,
      "price_range": "$180-$220",
      "supersedes": "19010-5AA-A02",
      "evidence_count": 3,
      "reasons": ["3 sources agree", "OEM source", "Supersession head"]
    }
  ],
  "overall_confidence": "high",
  "requires_confirmation": false,
  "lookup_time_ms": 2340,
  "cached": false
}
```

**Medium Confidence:**
```json
{
  "parts": [
    {
      "part_number": "19010-5AA-A03",
      "confidence": "medium",
      "confidence_score": 0.72,
      "reasons": ["2 sources agree", "No OEM confirmation"]
    }
  ],
  "overall_confidence": "medium",
  "requires_confirmation": true,
  "message": "Please confirm fitment before ordering"
}
```

**Low Confidence:**
```json
{
  "parts": [],
  "overall_confidence": "low",
  "requires_confirmation": true,
  "needs_more_info": "Select brake package: Standard, Performance, or Heavy Duty",
  "message": "Additional vehicle information needed for accurate lookup"
}
```

**Failure:**
```json
{
  "error": "harvest_failed",
  "message": "Unable to collect sufficient data from sources",
  "fallback": "manual_entry",
  "retry_after": 60,
  "lookup_time_ms": 5120
}
```

---

## 7) Harvester Compliance & Allow-List

### Robots.txt Compliance

**Before every crawl:**
1. Fetch `https://{domain}/robots.txt`
2. Parse for User-agent: `MychanicBot/1.0` or `*`
3. Check if path is Disallowed
4. Log decision to `parts_crawl_log`

**Example Implementation:**
```python
from urllib.robotparser import RobotFileParser

def is_allowed_by_robots(domain: str, path: str) -> bool:
    robots_url = f"https://{domain}/robots.txt"
    parser = RobotFileParser()
    parser.set_url(robots_url)
    parser.read()
    
    return parser.can_fetch("MychanicBot/1.0", f"https://{domain}{path}")
```

### Rate Limiting

**Per-Domain Limits:**
- OEM sites (parts.honda.com): 2 req/sec
- High-volume sites (autozone.com): 5 req/sec
- Default: 3 req/sec

**Implementation:**
- Token bucket algorithm
- Exponential backoff on 429 responses
- Log rate limit hits

### Allow-List Management

**Initial Allow-List (8 domains):**
- parts.honda.com
- parts.toyota.com
- parts.gm.com
- rockauto.com
- carparts.com
- autozone.com
- napaonline.com
- oreillyauto.com

**Expansion Criteria:**
1. Publicly accessible product pages
2. No login required
3. robots.txt permits crawling
4. Contains reliable fitment data
5. Stable URL structure

**Removal Triggers:**
1. Domain owner requests removal
2. Consistent robots.txt violations detected
3. Rate limit violations
4. Data quality drops below 60%

---

## 8) Confidence Scoring Algorithm

### Scoring Formula

```python
def score_candidate(candidate, context):
    score = 0.0
    reasons = []
    
    # 1. Source agreement (max 0.40)
    source_count = len(candidate['sources'])
    if source_count >= 3:
        score += 0.40
        reasons.append(f"{source_count} sources agree")
    elif source_count == 2:
        score += 0.25
        reasons.append("2 sources agree")
    else:
        score += 0.10
        reasons.append("Single source")
    
    # 2. Source reliability (max 0.25)
    avg_reliability = sum(s['reliability'] for s in context['evidence']) / len(context['evidence'])
    reliability_score = avg_reliability * 0.25
    score += reliability_score
    
    # 3. Supersession head (0.15)
    if candidate.get('is_supersession_head'):
        score += 0.15
        reasons.append("Supersession head")
    
    # 4. Vehicle match (max 0.15)
    if context.get('explicit_vin_match'):
        score += 0.15
        reasons.append("Exact vehicle match")
    elif context.get('year_make_model_match'):
        score += 0.10
        reasons.append("Vehicle match")
    
    # 5. OEM source (0.05)
    if any('parts.' + context['vehicle']['make'].lower() in s['domain'] for s in candidate['sources']):
        score += 0.05
        reasons.append("OEM source confirmed")
    
    return min(1.0, score), reasons

def determine_confidence(score):
    if score >= 0.85:
        return "high"
    elif score >= 0.65:
        return "medium"
    else:
        return "low"
```

### Confidence Thresholds

| Level | Score Range | Action | Explanation |
|-------|-------------|--------|-------------|
| **HIGH** | ≥ 0.85 | Auto-add to invoice | 3+ sources agree OR OEM confirmed + supersession head |
| **MEDIUM** | 0.65-0.84 | Request confirmation | 2 sources OR 1 strong source |
| **LOW** | < 0.65 | Request more info | Conflicting data or single weak source |

### Example Scores

**HIGH (0.92):**
- 3 sources agree (0.40)
- Avg reliability 0.90 → 0.225 (0.25 max)
- Supersession head (0.15)
- Exact vehicle match (0.15)
- **Total: 0.925**

**MEDIUM (0.70):**
- 2 sources agree (0.25)
- Avg reliability 0.80 → 0.20
- Not supersession head (0)
- Year/make/model match (0.10)
- OEM source (0.05)
- **Total: 0.70**

**LOW (0.55):**
- Single source (0.10)
- Avg reliability 0.75 → 0.1875
- No supersession (0)
- Vehicle match (0.10)
- No OEM (0)
- **Total: 0.4875**

---

## 9) Accuracy Testing & Evaluation

### Gold Set Construction

**Target:** 300 test cases across categories and vehicle ages

**Distribution:**
- Radiators: 50 cases
- Alternators: 40 cases
- Brake Pads/Rotors: 40 cases
- Belts: 30 cases
- Filters (air/oil): 30 cases
- Sensors (O2, MAF, MAP): 40 cases
- Ignition Components: 30 cases
- Cooling System: 40 cases

**Vehicle Age:**
- 2015-2024 (50%)
- 2005-2014 (30%)
- 1995-2004 (20%)

**How to Build:**
1. Collect real VINs and repair categories from shops
2. Manually verify correct part number using shop records or OEM sources
3. Store as `{vin, category, expected_part_number, expected_brand}`
4. Do NOT store the licensed source data, only pass/fail results

### Accuracy Metrics

**Primary Metric:**
```
Top-1 Accuracy = Correct Top Pick / Total Cases
Target: 85%
```

**Secondary Metrics:**
```
Top-3 Accuracy = Correct in Top 3 / Total Cases
Target: 92%

High-Confidence Precision = Correct High-Confidence / Total High-Confidence
Target: 95%

High-Confidence Recall = High-Confidence Picks / Total Correct Possible
Target: 70%
```

### Testing Script

```python
def evaluate_gold_set(gold_set, agent_endpoint):
    results = {
        'total': len(gold_set),
        'correct_top1': 0,
        'correct_top3': 0,
        'high_conf_correct': 0,
        'high_conf_total': 0
    }
    
    for case in gold_set:
        response = call_agent(agent_endpoint, case['vin'], case['category'])
        top_pick = response['parts'][0] if response['parts'] else None
        
        # Top-1 accuracy
        if top_pick and normalize(top_pick['part_number']) == normalize(case['expected_part']):
            results['correct_top1'] += 1
        
        # Top-3 accuracy
        if any(normalize(p['part_number']) == normalize(case['expected_part']) 
               for p in response['parts'][:3]):
            results['correct_top3'] += 1
        
        # High-confidence precision
        if top_pick and top_pick['confidence'] == 'high':
            results['high_conf_total'] += 1
            if normalize(top_pick['part_number']) == normalize(case['expected_part']):
                results['high_conf_correct'] += 1
    
    return {
        'top1_accuracy': results['correct_top1'] / results['total'],
        'top3_accuracy': results['correct_top3'] / results['total'],
        'high_conf_precision': results['high_conf_correct'] / results['high_conf_total'] if results['high_conf_total'] > 0 else 0
    }
```

---

## 10) Two-Week MVP Implementation Plan

### Week 1: Backend Pipeline

**Day 1-2: Infrastructure**
- [ ] Set up Supabase database
- [ ] Create all tables (cache, sources, crawl_log, registry, supersessions)
- [ ] Insert initial source reliability data
- [ ] Deploy skeleton Edge Functions

**Day 3-4: Core Services**
- [ ] Implement normalize-vin (NHTSA API integration)
- [ ] Implement harvest with Playwright
- [ ] Add robots.txt checking
- [ ] Add rate limiting
- [ ] Test on 5 VINs x 3 categories

**Day 5: Extraction & Scoring**
- [ ] Implement extract service with regex patterns
- [ ] Implement supersession detection
- [ ] Implement scoring algorithm
- [ ] Test end-to-end on 10 cases

### Week 2: Agent & Testing

**Day 6-7: OpenAI Agent**
- [ ] Create Agent in Agent Builder
- [ ] Configure all 5 Actions
- [ ] Write system instructions
- [ ] Test agent workflow manually
- [ ] Tune response format

**Day 8-9: Accuracy Testing**
- [ ] Build 50-case gold set (radiators only)
- [ ] Run evaluation script
- [ ] Calculate accuracy metrics
- [ ] Tune scoring weights if < 85% accuracy

**Day 10: Integration & Polish**
- [ ] Create simple HTTP endpoint wrapper
- [ ] Test from Mychanic app
- [ ] Add caching layer
- [ ] Add error handling
- [ ] Document API for app team

### Success Criteria (MVP Ready)

- [ ] Radiator lookups achieve 85%+ top-1 accuracy on 50-case gold set
- [ ] High-confidence precision ≥ 95%
- [ ] End-to-end latency < 5s for 90% of requests
- [ ] Cache hit rate > 30% after 100 lookups
- [ ] Zero robots.txt violations
- [ ] All crawls logged to database
- [ ] Agent responds with valid JSON 100% of time

---

## 11) Rollout Phases

### Phase 1: Single Category MVP (Week 1-2)
**Scope:** Radiators only, 2010+ vehicles  
**Action:** High confidence auto-add to invoice, medium/low = manual entry  
**Target:** 85% accuracy on 50-case gold set  
**Deliverables:** Backend services, OpenAI Agent, simple API endpoint

### Phase 2: Category Expansion (Week 3-4)
**Add:**
- Alternators
- Serpentine Belts
- Air Filters
- Brake Pads/Rotors
- O2 Sensors

**Target:** 80% accuracy across all categories  
**Expand Gold Set:** 150 total cases  
**Optimize:** Scoring weights per category

### Phase 3: Older Vehicles (Week 5-6)
**Expand:** 2000-2009 vehicles  
**Challenge:** Less online data, more supersessions  
**Add:** Supersession graph improvements  
**Target:** Maintain 80% accuracy

### Phase 4: Advanced Features (Week 7-8)
**Add:**
- Pricing estimates (from harvested data)
- Cross-reference recommendations (OEM + aftermarket options)
- User feedback loop (log accepts/rejects to accuracy table)
- Analytics dashboard (accuracy by category, source reliability trends)

---

## 12) Monitoring & Iteration

### Key Metrics to Track

**Accuracy:**
```sql
-- Weekly accuracy by category
SELECT 
  category,
  COUNT(*) as total_lookups,
  SUM(CASE WHEN user_accepted THEN 1 ELSE 0 END) as accepted,
  ROUND(100.0 * SUM(CASE WHEN user_accepted THEN 1 ELSE 0 END) / COUNT(*), 2) as acceptance_rate
FROM parts_accuracy_log
WHERE logged_at > NOW() - INTERVAL '7 days'
GROUP BY category
ORDER BY total_lookups DESC;
```

**Performance:**
- p50, p95, p99 latency
- Cache hit rate
- Harvest success rate per source

**Compliance:**
- Robots.txt violations (should be 0)
- Rate limit hits
- Crawl failures

### Improvement Loop

1. **Weekly:** Review accuracy metrics
2. **Identify:** Categories or vehicle ranges < 80% accuracy
3. **Analyze:** Check which sources are failing, which parts are frequently wrong
4. **Tune:** Adjust source reliability weights, scoring formula, or add new sources
5. **Re-test:** Run gold set evaluation
6. **Deploy:** If improvement, push updates

### Red Flags

- Accuracy drops below 75% → Pause rollout, investigate
- Harvest success rate < 60% → Check robots.txt changes, source blocks
- p95 latency > 8s → Optimize harvest, consider source timeouts
- User rejection rate > 30% → Review scoring formula

---

## 13) Security & Compliance

### API Security

**App → Agent:**
- Use dedicated API key for Mychanic app
- Rotate keys every 90 days
- Rate limit: 100 req/min per key
- Log all requests with session_id for audit

**Agent → Backend Services:**
- Use separate service key (Supabase service role)
- Never expose in app or client-side code
- Stored in Agent Builder secrets

### Data Compliance

**Robots.txt:**
- Check before every crawl
- Log decision to `parts_crawl_log`
- Respect Crawl-delay directive
- User-agent: `MychanicBot/1.0 (Automotive diagnostic assistant; compliance@mychanic.com)`

**Rate Limiting:**
- Enforce per-domain limits from `parts_sources` table
- Exponential backoff on 429 responses
- Never exceed 10 req/sec to any domain

**Takedown Process:**
1. Domain owner emails removal request
2. Add to blocklist in `parts_sources` (set `is_blocked = true`)
3. Purge cached content from that domain
4. Respond within 48 hours

### Disclaimer (Show in App)

> ⚠️ **Part recommendations are AI-generated from public sources and may not be 100% accurate. Always verify fitment before ordering or installation. Mychanic is not liable for incorrect part numbers or installation issues.**

---

## 14) Success Metrics (30 Days Post-Launch)

**Adoption:**
- 70% of invoice generations trigger parts lookup
- 50% of lookups result in part accepted

**Accuracy:**
- 85% top-1 accuracy on gold set
- 90% user acceptance rate for high-confidence parts
- 60% user acceptance rate for medium-confidence parts

**Performance:**
- <5s p95 latency
- >50% cache hit rate (week 2+)
- <3% API error rate

**Business Impact:**
- Technicians save 5+ minutes per session finding parts
- Reduction in incorrect part orders
- Increased invoice completion rate

---

## Appendix A: Example Part Number Formats

| Brand | Format | Regex Pattern | Example |
|-------|--------|---------------|---------|
| Honda OEM | XXXXX-XXX-XXX | `\d{5}-\w{3}-\w{3}` | 19010-5AA-A03 |
| Toyota OEM | XXXXX-XXXXX | `\d{5}-\d{5}` | 16400-31080 |
| GM OEM | XXXXXXXX | `\d{8}` | 12345678 |
| Ford OEM | XX-XXXX | `\w{2}-\d{4}` | FL-3Z-8501-A |
| Denso | XXX-XXXX | `\d{3}-\d{4}` | 221-3312 |
| Bosch | XXXXXXXXXX | `\d{10}` | 0986580371 |
| NGK | XXXXX | `\w{4,6}` | BKR5E-11 |

---

## Appendix B: Supabase Edge Function Template

```typescript
// supabase/functions/normalize-vin/index.ts
import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';

serve(async (req) => {
  try {
    const { vin, build_date, trim } = await req.json();
    
    // Validate VIN checksum
    if (!validateVINChecksum(vin)) {
      return new Response(
        JSON.stringify({ error: 'Invalid VIN checksum' }),
        { status: 400 }
      );
    }
    
    // Call NHTSA vPIC API
    const response = await fetch(
      `https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVin/${vin}?format=json`
    );
    const data = await response.json();
    
    // Extract canonical vehicle data
    const canonical = {
      year: parseInt(data.Results.find((r: any) => r.Variable === 'Model Year')?.Value),
      make: data.Results.find((r: any) => r.Variable === 'Make')?.Value,
      model: data.Results.find((r: any) => r.Variable === 'Model')?.Value,
      body_style: data.Results.find((r: any) => r.Variable === 'Body Class')?.Value,
      engine: data.Results.find((r: any) => r.Variable === 'Engine Model')?.Value,
      region: 'US',
    };
    
    // Identify missing options
    const missing_options = [];
    if (!trim) missing_options.push('trim_level');
    
    return new Response(
      JSON.stringify({
        canonical,
        missing_options,
        confidence: 0.95,
        source: 'NHTSA vPIC API'
      }),
      { headers: { 'Content-Type': 'application/json' } }
    );
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error.message }),
      { status: 500 }
    );
  }
});

function validateVINChecksum(vin: string): boolean {
  // Implement VIN check digit validation
  // Returns true if valid, false otherwise
  return vin.length === 17; // Simplified for template
}
```

---

## Conclusion

This pipeline provides a **bare-bones, accuracy-focused** foundation for automatic parts lookup in Mychanic. By orchestrating 5 core services through an OpenAI Agent, we can achieve 85-90% accuracy for common repair categories while maintaining full compliance with robots.txt and rate limits.

**Key Success Factors:**
1. Start with radiators only (easiest category)
2. Build a robust gold set for continuous testing
3. Tune scoring weights based on real accuracy data
4. Respect all data source policies
5. Cache aggressively for performance
6. Log everything for compliance and debugging

**Next Steps:**
1. Review and approve this plan
2. Set up Supabase infrastructure (Week 1, Day 1-2)
3. Build backend services (Week 1, Day 3-5)
4. Configure OpenAI Agent (Week 2, Day 6-7)
5. Test accuracy on gold set (Week 2, Day 8-9)
6. Integrate with Mychanic app (Week 2, Day 10)
7. Ship radiators MVP!

**Target Launch:** 2 weeks from start date
