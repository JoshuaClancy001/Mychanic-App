# Lean MVP Build Plan – "Simple Diagnostic Helper"

## 0) Goals & Non-Goals

**Goal:** On an iPad (Flutter), a tech can manually enter VIN/DTCs, type symptoms, and receive a **3-4 step diagnostic guide** with pass/fail tracking. Store the session locally.

**What We're Building:**
- Manual VIN entry with checksum validation
- Simple DTC text input (comma-separated)
- Basic symptom description
- AI-powered diagnostic steps (no database needed)
- Basic stepper UI with pass/fail
- Local session storage

**What We're NOT Building (Phase 1):**
- ❌ Camera OCR / VIN scanning
- ❌ Voice controls / STT/TTS
- ❌ Web scraping / RAG system
- ❌ DTC selection database / complex validation
- ❌ Real-time sync

---

## 1) Simplified User Flow

1. **Unified Input** → Single screen with VIN entry, DTC codes (comma-separated), and symptoms
2. **Validate** → Real-time VIN checksum, DTC format validation, and form completion
3. **Generate** → Submit all data to AI for diagnostic step generation
4. **Execute** → Step through AI-generated guide, mark pass/fail/skip
5. **Save** → Store session locally with final diagnosis notes

---

## 2) Lean Architecture

- **App (Flutter iPad):** Manual forms, local SQLite, direct OpenAI API calls
- **AI Layer:** Direct GPT-4o calls - AI knows all DTC codes universally
- **Validation:** Simple format checking (no database lookup needed)
- **Storage:** Local SQLite database for sessions only

```
/mychanic
  /app           (Flutter)
    /lib
      /models    (VIN, DTC, Session classes)
      /services  (OpenAI, SQLite, Validation)
      /screens   (Entry, Stepper, History)
      /data      (Static DTC/vehicle JSON files)
  /docs          (prompts, test cases)
```

---

## 3) Build Order

### Week 1 — App Shell & Data Models
1. **Flutter setup**: Basic navigation (go_router), state management (Riverpod)
2. **Data models**: VIN, DTC, Vehicle, DiagnosticSession, DiagnosticStep
3. **SQLite setup**: Local database for session storage
4. **Static data**: Load DTC definitions and vehicle data from JSON

**Acceptance:** App starts, navigation works, models defined, local DB ready

---

### Week 2 — Unified Input Form & Validation
5. **Unified input screen**: Combined VIN, DTC, and symptoms entry
6. **VIN validation**: Real-time checksum validation with auto-formatting
7. **DTC input**: Comma-separated codes with format validation (P0301, P0420)
8. **Vehicle lookup**: Auto-populate year/make/model from VIN decode
9. **Symptoms input**: Text area with character counter and voice input option

**Acceptance:** All inputs validate in real-time, vehicle data auto-populates, single submission ready for AI

---

### Week 3 — AI Integration & Diagnostic Engine
10. **OpenAI service**: Direct API calls with error handling and retries
11. **Prompt templates**: Simple, safe prompts for diagnostic step generation
12. **Response parsing**: Convert AI response to structured diagnostic steps
13. **Fallback logic**: Default steps when AI fails or for unknown DTCs

**Acceptance:** AI generates valid 3-4 step diagnostics, fallbacks work

---

### Week 4 — Stepper UI & Session Management
14. **Diagnostic stepper**: Clean UI to walk through steps with pass/fail/skip
15. **Session persistence**: Save/load diagnostic sessions from SQLite
16. **History view**: List previous sessions with search/filter
17. **Export capability**: Share diagnosis summary as text

**Acceptance:** Full workflow works end-to-end, sessions persist, ready to ship

---

## 4) Technical Specifications

### Data Models

```dart
class DiagnosticSession {
  String id;
  String vin;
  Vehicle vehicle;
  List<String> dtcCodes; // Simple string list: ["P0301", "P0420"]
  String symptoms;
  List<DiagnosticStep> steps;
  DateTime createdAt;
  String? finalNotes;
  SessionStatus status;
}

class DiagnosticStep {
  String id;
  int index;
  String title;
  String description;
  String? expectedResult;
  List<String> tools;
  StepStatus status; // pending, passed, failed, skipped
  String? notes;
}
```

### API Integration

```dart
class OpenAIService {
  Future<List<DiagnosticStep>> generateDiagnosticSteps({
    required Vehicle vehicle,
    required List<String> dtcCodes, // ["P0301", "P0420"]
    required String symptoms,
  });
  
  // Simple validation - no database needed
  static bool isValidDTC(String code) {
    return RegExp(r'^[PCBU][0-9]{4}$').hasMatch(code.toUpperCase());
  }
}
```

### Prompt Template

```
You are an automotive diagnostic assistant. 

Vehicle: {year} {make} {model}
DTC Codes: {codes}
Symptoms: {symptoms}

First, briefly explain what each DTC code means and common causes.
Then provide exactly 3-4 diagnostic steps to address these issues.

Return in this format:
**DTC Analysis:**
- P0301: [explanation and common causes]
- P0420: [explanation and common causes]

**Diagnostic Steps:**
1. [Step Title] - [Description] - Expected: [what to observe]
2. [Step Title] - [Description] - Expected: [what to observe]
...

Keep steps safe, generic, and under 100 words each. No OEM-specific procedures.
```

---

## 5) Static Data Requirements

### Vehicle Database (JSON) - Optional
```json
{
  "2018": {
    "Honda": {
      "Civic": {
        "engines": ["1.5L Turbo", "2.0L"]
      }
    }
  }
}
```

### DTC Validation (Simple)
```dart
// No database needed - just format validation
List<String> validateDTCs(String input) {
  return input
    .split(',')
    .map((code) => code.trim().toUpperCase())
    .where((code) => RegExp(r'^[PCBU][0-9]{4}$').hasMatch(code))
    .toList();
}
```

---

## 6) Acceptance Checklist

- [ ] Unified input screen with VIN, DTC, and symptoms entry
- [ ] Real-time VIN validation with auto-formatting
- [ ] DTC text input with comma-separated format validation (P0301, P0420, etc.)
- [ ] Vehicle data auto-populates from VIN decode
- [ ] Symptoms text input with character limits and voice input option
- [ ] Single submission sends all data to AI service
- [ ] AI explains DTCs and generates 3-4 diagnostic steps consistently
- [ ] Stepper UI allows pass/fail/skip with notes
- [ ] Sessions save to local SQLite database
- [ ] History view shows previous sessions
- [ ] App works offline after initial setup
- [ ] No crashes on invalid input or API failures

---

## 7) Day-1 Seeds (Prepare Before Coding)

- [ ] Vehicle database (2015-2024, major makes/models) - Optional
- [ ] 10 golden test cases with various DTC combinations
- [ ] DTC format validation regex patterns
- [ ] Safe prompt guidelines and examples
- [ ] Test cases for invalid DTC input handling

---

## 8) Known Limitations (Phase 1)

- Manual data entry only (no camera scanning)
- No voice interface
- Simple DTC format validation only
- No real-time data sync
- Basic AI prompting (no RAG or context)
- iOS/iPad only initially

---

## 9) Future Enhancement Roadmap

### Phase 2 (Month 2)
- Add camera OCR for VIN scanning
- Add DTC code suggestions/autocomplete
- Add basic text-to-speech for step readout

### Phase 3 (Month 3-4)
- Voice controls and speech-to-text
- Cloud sync and backup
- Android tablet support

### Phase 4 (Month 5-6)
- Web scraping and RAG system
- Advanced AI reasoning
- Shop integration APIs

---

## 10) Development Environment

### Required Tools
- Flutter SDK (3.19+)
- Dart SDK (3.3+)
- SQLite (flutter_sqflite)
- HTTP client (dio)
- State management (riverpod)
- Navigation (go_router)

### Dependencies
```yaml
dependencies:
  flutter:
    sdk: flutter
  riverpod: ^2.4.0
  go_router: ^12.0.0
  sqflite: ^2.3.0
  dio: ^5.3.0
  uuid: ^4.0.0
  path: ^1.8.0
```




