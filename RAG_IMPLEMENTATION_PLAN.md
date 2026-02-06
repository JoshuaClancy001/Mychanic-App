# RAG Implementation for Mychanic Chat

## Overview
Implement efficient context management to reduce token usage while maintaining conversation quality.

## Phase 1: Smart Context Window (Implement Now)

### 1. Image Caching System
**Goal**: Send images to OpenAI only ONCE, then use text descriptions

**Implementation**:
```dart
// In ChatMessage model, add:
final String? imageAnalysis; // AI's analysis of the image

// When AI responds to message with image:
1. Extract AI's description of the image
2. Store in message metadata
3. Future references use description instead of re-sending image
```

**Example**:
```
Message 1 (User): [IMAGE: brake_pad.jpg] + "What do you think?"
→ Send full image to OpenAI (1500 tokens)
→ AI: "I see rusty brake pads with 2mm thickness..."
→ Store: imageAnalysis = "rusty brake pads, 2mm thickness, scored rotor"

Message 2 (User): "Should I replace them?"
→ Context: "User previously showed brake pads: rusty, 2mm thickness, scored rotor"
→ Don't resend image (saves 1500 tokens!)
```

### 2. Smart Context Window
**Goal**: Include relevant recent messages, not entire history

**Current**: Sends ALL messages (wasteful)
**New**: Sliding window of last 10 messages

**Implementation**:
```dart
// In _sendToOpenAIStream():
Future<void> _sendToOpenAIStream(String userMessage, int messageIndex, {List<String>? imageUrls}) async {
  final messages = <Map<String, dynamic>>[];
  
  // Get last 10 messages (or fewer if less exist)
  final recentMessages = _messages.length > 10 
      ? _messages.sublist(_messages.length - 10)
      : _messages;
  
  // Build context from recent messages only
  for (var msg in recentMessages) {
    if (msg.hasImages && msg.imageAnalysis != null) {
      // Use cached description instead of re-sending image
      messages.add({
        'role': msg.isUser ? 'user' : 'assistant',
        'content': msg.text + '\n[Previously shown: ${msg.imageAnalysis}]',
      });
    } else if (msg.hasImages && msg == _messages.last) {
      // First time seeing this image - send it
      messages.add({
        'role': 'user',
        'content': [
          {'type': 'text', 'text': msg.text},
          ...msg.imageUrls!.map((url) => {
            'type': 'image_url',
            'image_url': {'url': url},
          }),
        ],
      });
    } else {
      // Regular text message
      messages.add({
        'role': msg.isUser ? 'user' : 'assistant',
        'content': msg.text,
      });
    }
  }
}
```

### 3. Session Facts Extraction
**Goal**: Store structured data for quick context

**Add to DiagnosticSession model**:
```dart
class DiagnosticSession {
  // ... existing fields
  final String? extractedFacts; // JSON string of key findings
}

// Example extractedFacts:
{
  "symptoms": ["rough idle", "check engine light"],
  "dtc_codes": ["P0420", "P0171"],
  "components_mentioned": ["catalytic converter", "O2 sensor", "brake pads"],
  "visual_findings": ["rusty brake pads 2mm", "oil leak from valve cover"],
  "root_causes": ["clogged cat", "vacuum leak"],
  "recommendations": ["replace cat", "smoke test for vacuum leak"]
}
```

**How it works**:
1. After each AI response, extract key facts using a lightweight API call
2. Store in `diagnostic_sessions.extracted_facts` JSONB column
3. Include in system prompt for context

### 4. Migration: Add Required Columns

**SQL to run in Supabase**:
```sql
-- Add column for image analysis
-- (messages_data already exists, just update structure)

-- Add column for extracted session facts
ALTER TABLE diagnostic_sessions 
ADD COLUMN IF NOT EXISTS extracted_facts JSONB;

-- Add index for faster queries
CREATE INDEX IF NOT EXISTS idx_sessions_extracted_facts 
ON diagnostic_sessions USING gin(extracted_facts);

-- No changes needed for messages_data - it's already JSONB
```

### 5. Token Savings Calculation

**Before (Current)**:
```
Session with 20 messages, 3 images:
- 20 text messages × 100 tokens = 2,000 tokens
- 3 images × 1,500 tokens each = 4,500 tokens
- Images re-sent in every subsequent message
- Total per message: 6,500 tokens
- Total for session: 130,000 tokens
```

**After (Optimized)**:
```
Session with 20 messages, 3 images:
- Last 10 text messages × 100 tokens = 1,000 tokens
- 3 images sent ONCE = 4,500 tokens (one-time)
- Image descriptions × 50 tokens = 150 tokens
- Extracted facts = 200 tokens
- Total per message: 1,350 tokens (after first)
- Total for session: ~30,000 tokens
```

**Savings: 77% reduction in token usage!**

---

## Phase 2: Vector Embeddings (Future Enhancement)

### When to Implement
- Sessions regularly exceed 50 messages
- Users frequently reference old messages
- Budget allows for embedding generation costs

### Implementation Overview
```sql
-- Enable pgvector extension
CREATE EXTENSION IF NOT EXISTS vector;

-- Add embeddings column
ALTER TABLE diagnostic_sessions 
ADD COLUMN messages_embeddings vector(1536)[];

-- Create index for similarity search
CREATE INDEX ON diagnostic_sessions 
USING ivfflat (messages_embeddings vector_cosine_ops);
```

### Usage Flow
```dart
// 1. Generate embedding for new message
final embedding = await generateEmbedding(userMessage);

// 2. Find similar past messages
final similarMessages = await supabase
  .rpc('find_similar_messages', {
    'session_id': sessionId,
    'query_embedding': embedding,
    'match_count': 3,
  });

// 3. Include in context
systemPrompt += '\n\nRelevant past context:\n';
for (var msg in similarMessages) {
  systemPrompt += '- ${msg['content']}\n';
}
```

---

## Implementation Steps (Phase 1)

### Step 1: Update ChatMessage Model
```dart
// lib/models/chat_message.dart
class ChatMessage {
  // ... existing fields
  final String? imageAnalysis; // Add this
  
  // Update constructors and serialization
}
```

### Step 2: Add SQL Migration
Run the SQL script above in Supabase SQL Editor.

### Step 3: Implement Smart Context Window
Update `_sendToOpenAIStream()` to use sliding window (last 10 messages).

### Step 4: Extract Image Analysis
After AI responds to image, parse and store the description.

### Step 5: Extract Session Facts
After each AI response, extract key facts and store in `extracted_facts`.

### Step 6: Include Facts in System Prompt
Add extracted facts to system prompt for context.

---

## Cost Analysis

### Current Cost (per 1000 messages):
- Input tokens: 6,500 per message × 1000 = 6.5M tokens
- Cost: $16.25 (at $2.50/M tokens)

### Optimized Cost (per 1000 messages):
- Input tokens: 1,350 per message × 1000 = 1.35M tokens
- Cost: $3.38 (at $2.50/M tokens)

### Savings: $12.87 per 1000 messages (79% reduction!)

---

## Industry Examples

1. **ChatGPT**: Uses sliding window + summarization + RAG
2. **Claude**: Context caching + smart window
3. **Perplexity**: Vector embeddings + hybrid search
4. **GitHub Copilot**: Semantic search + recent context

Our approach combines the best of all these strategies tailored for automotive diagnostics.

---

## Testing Plan

1. **Test image caching**: Send image, then reference it in later messages
2. **Test context window**: Session with 20+ messages should only send last 10
3. **Test facts extraction**: Verify key findings are captured
4. **Measure token usage**: Compare before/after metrics

---

## Next Steps

Ready to implement? I can:
1. ✅ Update ChatMessage model with `imageAnalysis` field
2. ✅ Add SQL migration for `extracted_facts` column
3. ✅ Implement smart context window (last 10 messages)
4. ✅ Add image caching logic
5. ✅ Create facts extraction after AI responses

Let me know if you want me to start implementation!

