# Interactive Diagnostic System Overview

## Core Architecture

The interactive diagnostic system is built on a **decision tree model** where each node represents a step in the diagnostic process. The system guides users through a structured flow of hypothesis generation, testing, and diagnosis confirmation.

---

## Decision Node Types (9 Total)

### 1. RootNode

- Starting point of a diagnostic session
- Marks the beginning of the decision tree
- Non-branching node

### 2. InitialQuestionsNode

- Shown at the start of a session
- Gathers additional context before hypothesis generation
- Users can answer all, some, or skip questions
- Non-branching (leads to HypothesisOptionsNode)

### 3. HypothesisOptionsNode ⭐ (Key branching point)

- Presents 3-5 possible causes (hypotheses) ranked by confidence
- Each hypothesis includes:
  - **Name**: Issue description
  - **Confidence**: 0-100 percentage
  - **Reasoning**: Why this is likely
  - **Difficulty Level**: easy/moderate/complex
  - **Estimated Time**: minutes to diagnose
- **Source**: aiInitial, aiPivot, or userPromptResponse
- **Branching**: Yes (user selects one hypothesis)

### 4. HypothesisSelectedNode

- Records which hypothesis was selected
- Tracks the user's choice in the tree
- Non-branching

### 5. TestNode ⭐ (Primary diagnostic action)

- Contains a specific diagnostic test to validate/refute the hypothesis
- Includes:
  - **Instruction**: What to do
  - **Details**: Technical explanation
  - **Tools Required**: List of tools needed
  - **Safety Warnings**: Critical safety info
  - **Possible Results**: 2-5 possible test outcomes
  - **Estimated Time**: Time to perform test
- **State Tracking**:
  - `startedAt`: When test was started
  - `completedAt`: When test was completed
  - `skipped`: Whether user skipped it
  - `skipReason`: Why it was skipped
- **Branching**: Yes (leads to TestResultNode)

### 6. TestResultNode ⭐

- Records the actual test result selected by user
- Contains:
  - `testNodeId`: Reference to parent test
  - `selectedResultId`: Which outcome was selected
  - `selectedText`: The actual result text
  - `interpretation`: AI's interpretation (optional)
  - `notes`: User's notes (optional)
- Non-branching

### 7. DiagnosisNode ⭐ (Terminal node)

- Final confirmed diagnosis
- Contains:
  - **Diagnosis**: The identified issue
  - **Confidence**: 0-100%
  - **Reasoning**: List of supporting reasons
  - **Repair Recommendation**: What needs to be fixed
  - **Repair Steps**: Ordered list of repair actions (each with time estimate)
  - **Cost Estimate**: Breakdown of parts and labor costs
  - **Status Flags**:
    - `confirmed`: User confirmed the diagnosis
    - `repairCompleted`: Repair work completed
- **Branching**: Yes (can branch to more tests if needed)

### 8. UserPromptNode

- Presents a custom question to the user
- Non-branching
- Collects user input for follow-up context

### 9. AIGeneratedOptionsNode

- AI-generated multiple choice options
- Used for flexible decision points
- Branching node

---

## Request Models (11 Total)

### BaseRequest (AIRequest)

- Abstract base for all AI requests
- Contains:
  - `model`: AI model to use (e.g., gpt-4o)
  - `temperature`: 0.0-1.0 (creativity/randomness)
  - `maxTokens`: Response length limit
  - `systemPrompt`: AI role/behavior instruction
  - `userPrompt`: Actual user request

### Initial Hypotheses Request

- Sent at session start
- Input: Vehicle info, DTC codes, symptoms, optional context
- Output: List of possible causes
- Temperature: 0.6 (balanced)

### Generate Test Request

- Sent when hypothesis is selected
- Input: Vehicle, DTC codes, symptoms, selected hypothesis, prior tests
- Output: Next diagnostic test to perform
- Temperature: 0.5 (focused)

### Test Analysis Request

- Sent after test result is recorded
- Input: Vehicle, DTC, selected hypothesis, test result, prior analysis
- Output: Analysis and next step recommendation
- Temperature: 0.4 (precise)

### Generate Pivot Hypothesis Request

- Sent when test contradicts current hypothesis
- Input: Vehicle, DTC, current hypothesis, test result
- Output: New set of hypotheses to try
- Temperature: 0.7 (creative)

### Generate Diagnosis Request

- Sent when hypothesis confidence is high
- Input: Vehicle, DTC, hypothesis, all prior tests
- Output: Detailed diagnosis with repair steps and cost
- Temperature: 0.3 (precise)

### Generate Pivot Test Request

- Sent to generate new test for pivot hypothesis
- Similar to Generate Test Request but for new hypothesis

### Follow-up Questions Request

- Generates context questions at session start
- Input: Vehicle, DTC codes, symptoms
- Output: 3-5 questions to ask user

### TSB Request (Technical Service Bulletins)

- Retrieves manufacturer TSB documents
- Input: Vehicle, DTC codes
- Output: List of relevant TSBs from manufacturer

### AI General Question Request

- Sent when user asks custom question via "Ask a Question" button
- Input: User's question, session context
- Output: AI's answer

---

## Response Models (11 Total)

### Base Responses (AIResponse)

- Abstract base for all AI responses
- Contains:
  - `rawContent`: Raw AI output
  - `generatedAt`: Timestamp
  - `error`: Error message if any

### Initial Hypotheses Response

- Returns `List<Hypothesis>` objects
- Sorted by confidence (highest first)
- Each hypothesis ready for display

### Generate Test Response

- Returns a single `TestNode`-compatible test object
- Ready to be executed

### Test Analysis Response ⭐

- Key decision point response
- Contains **TestAnalysisDecision** enum:
  - `continueTesting`: Results support hypothesis, run another test
  - `readyForDiagnosis`: Confidence high enough to diagnose
  - `pivot`: Results contradict hypothesis, try new ones
- Includes:
  - `reasoning`: Explanation of analysis
  - `confidenceAdjustment`: +/- adjustment to hypothesis confidence
  - `nextStepSuggestion`: Recommended next action

### Generate Diagnosis Response

- Returns diagnosis with repair steps and costs
- Full `DiagnosisNode`-compatible object

### Generate Pivot Hypothesis Response

- Similar to Initial Hypotheses Response
- New set of hypotheses based on test contradiction

### TSB Response

- List of relevant TSB documents with links

### AI General Question Response

- Simple text response to user's question

### Generate Pivot Test Response

- Test for the pivot hypothesis

### Follow-up Questions Response

- List of context questions to ask user

---

## AI Service Modes

### Mock Mode (Default/Development)

- Returns hardcoded example data
- No API calls, instant responses
- Used for testing and development
- Set in `StartDiagnosticSessionScreen.initState()`

### Real Mode (Production)

- Calls actual OpenAI API (gpt-4o)
- Costs money per request
- Currently not implemented in UI
- Can be switched with `DiagnosticAIProvider.setMode(DiagnosticAIMode.real)`

---

## Session State Management (Riverpod)

### DiagnosticSessionState (Provider)

```
sessionId          - Unique session identifier
vehicle            - Vehicle being diagnosed
dtcCodes           - List of error codes
symptoms           - User's symptom description
currentNode        - Current position in decision tree
rootNode           - Tree root for navigation
navigationHistory  - Stack of visited nodes
followUpAnswers    - Answers to initial questions
isLoading          - Loading state
error              - Error messages
tsbResponse        - Cached TSB data
```

---

## Diagnostic Flow Summary

### 1. Session Initialization

- Create `DiagnosticSessionState`
- Generate initial questions node
- Start with `InitialQuestionsNode`

### 2. Context Gathering

- User answers optional follow-up questions
- Store answers in `followUpAnswers`

### 3. Initial Hypothesis Generation

- Call `InitialHypothesesRequest`
- Display `HypothesisOptionsNode`
- User selects most likely cause

### 4. Testing Loop

- Generate test with `GenerateTestRequest`
- Display `TestNode` with instructions
- User performs test, records result
- Create `TestResultNode`

### 5. Test Analysis

- Send `TestAnalysisRequest`
- Analyze result against hypothesis
- Three possible outcomes:
  - **Continue Testing** → Go to step 4 with new test
  - **Ready for Diagnosis** → Go to step 6
  - **Pivot** → Generate new hypotheses, return to step 3

### 6. Diagnosis Confirmation

- Generate detailed diagnosis with `GenerateTestRequest`
- Create `DiagnosisNode`
- User confirms or pivots
- Display repair steps and cost estimate

---

## Key Models & Structures

### Vehicle Model

```
vin, year, make, model, engine, mileage
```

### Hypothesis Structure

```
id, name, confidence (0-100), reasoning,
estimatedTimeMinutes, difficulty (easy/moderate/complex)
```

### RepairStep

```
step (number), description, estimatedTimeMinutes
```

### CostEstimate

```
partsMin/Max, laborHours, laborRate
Calculated properties: totalMin, totalMax
```

### TestResult

```
id, text (description), interpretation
```

---

## Screen Components

- **FollowUpQuestionsScreen**: Initial questions
- **HypothesisSelectionScreen**: Choose hypothesis
- **TestExecutionScreen**: Perform diagnostic test
- **DiagnosisResultScreen**: Final diagnosis
- **DiagnosisRecommendationScreen**: Repair steps & costs
- **AIOptionsScreen**: AI-generated options
- **UserPromptScreen**: Custom questions
- **DiagnosticSessionFlowScreen**: Main orchestrator
- **DiagnosticTreeViewScreen**: Visual tree navigation
- **SelectDiagnosticVersionScreen**: Chat vs Interactive choice

---

## File Locations

### Decision Tree Nodes

```
lib/models/decision_tree/
├── decision_node.dart (Base abstract class)
├── decision_root_node.dart
├── initial_questions_node.dart
├── hypothesis_options_node.dart
├── hypothesis_selected_node.dart
├── test_node.dart
├── test_result_node.dart
├── diagnosis_node.dart
├── user_prompt_node.dart
└── ai_generate_options_node.dart
```

### Request Models

```
lib/models/requests/
├── ai_request.dart (Base abstract class)
├── initial_hypotheses_request.dart
├── generate_test_request.dart
├── generate_pivot_test_request.dart
├── test_analysis_request.dart
├── generate_pivot_hypothesis_request.dart
├── generate_hypothesis_request.dart
├── generate_diagnosis_request.dart
├── follow_up_questions_request.dart
├── tsb_request.dart
├── ai_general_question_request.dart
└── ai_request.dart
```

### Response Models

```
lib/models/responses/
├── ai_response.dart (Base abstract class)
├── initial_hypotheses_response.dart
├── generate_test_response.dart
├── generate_pivot_test_response.dart
├── test_analysis_response.dart
├── generate_pivot_hypothesis_response.dart
├── generate_hypothesis_response.dart
├── generate_diagnosis_response.dart
├── follow_up_questions_response.dart
├── tsb_response.dart
├── ai_general_question_response.dart
└── ai_response.dart
```

### Services

```
lib/services/
├── diagnostic_ai_provider.dart (Strategy pattern - selects mock or real)
├── diagnostic_ai_service.dart (Base interface)
├── mock_diagnostic_ai_service.dart (Mock implementation)
└── real_diagnostic_ai_service.dart (OpenAI implementation)
```

### Screens

```
lib/screens/interactive_diagnostic_sessions/
├── diagnostic_session_flow_screen.dart (Main orchestrator)
├── follow_up_questions_screen.dart
├── hypothesis_selection_screen.dart
├── test_execution_screen.dart
├── diagnosis_result_screen.dart
├── diagnosis_recommendation_screen.dart
├── ai_options_screen.dart
├── user_prompt_screen.dart
├── diagnostic_tree_view_screen.dart
├── start_diagnostic_session_screen.dart
└── select_diagnostic_version_screen.dart
```

### Providers

```
lib/providers/
└── diagnostic_session_provider.dart (Riverpod state management)
```

---

## Architecture Patterns

### Pattern 1: Strategy Pattern

- `DiagnosticAIProvider` selects between Mock and Real AI services
- Allows easy switching without changing client code
- Used for testing vs production

### Pattern 2: Factory Pattern

- Base request/response classes with specializations
- `AIRequest` and `AIResponse` are abstract bases
- Each diagnostic operation has its own Request/Response pair

### Pattern 3: Decision Tree Pattern

- Node-based tree structure for adaptability
- Each node type represents a different decision point
- Can branch dynamically based on test results

### Pattern 4: Provider Pattern (Riverpod)

- `DiagnosticSessionState` managed globally
- Single source of truth for session state
- Auto-refresh on state changes

---

## Temperature Settings by Operation

Temperature controls creativity vs consistency in AI responses:

| Operation          | Temperature | Reason                                  |
| ------------------ | ----------- | --------------------------------------- |
| Initial Hypotheses | 0.6         | Balanced creativity for diverse options |
| Generate Test      | 0.5         | Focused on practical tests              |
| Test Analysis      | 0.4         | Precise analysis of results             |
| Pivot Hypothesis   | 0.7         | More creative for new directions        |
| Generate Diagnosis | 0.3         | Very precise, conservative              |

---

## Key Decision Points

### After Test Analysis:

1. **Continue Testing** - Current hypothesis still valid, run more tests
2. **Ready for Diagnosis** - Confidence high enough, generate final diagnosis
3. **Pivot** - Test contradicted hypothesis, generate new options

### At Diagnosis:

- User can confirm diagnosis → Session complete
- User can request more testing → Generates new tests
- User can pivot → Generates new hypotheses

---

## Testing & Development

### Mock Data Sources

- Hardcoded hypotheses
- Pre-generated tests
- Predetermined test outcomes
- Example diagnoses

### Switching Modes

```dart
// Development/Testing
DiagnosticAIProvider.setMode(DiagnosticAIMode.mock);

// Production
DiagnosticAIProvider.setMode(DiagnosticAIMode.real);
```

---

## Future Extensibility

The system is designed for easy extension:

1. **Add new node types**: Create new class extending `DecisionNode`
2. **Add new request/response pairs**: Create classes extending `AIRequest`/`AIResponse`
3. **Add new AI services**: Implement `DiagnosticAIService` interface
4. **Add new screens**: Follow pattern of existing screens
5. **Modify AI behavior**: Adjust temperature or prompts in request classes
