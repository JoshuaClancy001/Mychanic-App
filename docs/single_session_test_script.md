# Single Session — Full Coverage Test Script

This script exercises every screen, button, and branch in one continuous session.
Use the **Mock AI service** for deterministic results.

> **How mock results map to outcomes:**
> - Selecting the **1st result** on any test → **Continue Testing**
> - Selecting the **2nd result** on any test → **Pivot**
> - Selecting the **3rd result** on any test → **Ready for Diagnosis**

---

## 1. Start Session

1. From the home screen, tap **New Diagnosic** from the bottom navbar
2. Click **Scan VIN with Camera** and scan the vin
3. Enter DTC codes in the box
4. Enter the symptoms in the box
5. Click **Done Entering Car Info**
6. Choose the **Interactive Dynamic Mode** option

---

## 2. Follow-Up Questions

6. Answer all 3 follow-up questions (any answers)
7. Verify the **Generate Hypotheses** button is active
8. **Before submitting** — tap the **back arrow**
9. Verify you return to the Start Diagnostic Session screen
10. Tap **Interactive Dynamic Mode** again, answer the questions again
11. Tap **Generate Hypotheses**
12. Verify a loading state appears, then the Hypothesis Selection screen loads

---

## 3. Hypothesis Selection

13. Verify 3 hypotheses are shown with confidence percentages
14. Tap the **car icon** in the app bar → verify Vehicle Info dialog shows correct details → tap **Close**
15. Tap the **⋮ overflow menu** → tap **Ask AI**
16. Verify the chat sheet opens with the placeholder text
17. Type `What does P0101 mean?` → tap **Send**
18. Verify an AI response bubble appears
19. Type a follow-up: `What should I check first?` → tap **Send**
20. Verify the AI responds again (conversation continues)
21. Close the chat sheet
22. Tap **⋮** → tap **View TSBs**
23. Verify a list of TSBs loads with titles and numbers → close the sheet
24. Select the **first hypothesis** (highest confidence)

---

## 4. Test 1 — Triggers "Continue Testing"

25. Verify a test loads with instruction, details, tools required, safety warnings, and 3 possible results
26. Tap **⋮** → tap **View Tree** → verify the tree shows nodes visited so far → go back
27. Select the **1st possible result**
28. Tap **Submit Result**
29. Verify a loading state appears (AI analyzing)
30. Verify the Recommendation screen appears showing **"Continue Testing"** with reasoning
31. Tap **Continue Testing**

---

## 5. Test 2 — Triggers "Pivot"

32. Verify a new test is generated (different instruction from Test 1)
33. Select the **2nd possible result**
34. Tap **Submit Result**
35. Verify the Recommendation screen appears showing **"Pivot"** with reasoning
36. Tap **Explore New Hypotheses**

---

## 6. Pivot Hypothesis Selection

37. Verify 3 new alternative hypotheses appear (different from the originals)
38. Tap the **back arrow**
39. Verify you return to the previous test/recommendation screen
40. Tap **Explore New Hypotheses** again
41. Select the **first alternative hypothesis**

---

## 7. Pivot Test — Triggers "Ready for Diagnosis"

42. Verify a new test is generated for the alternative hypothesis
43. Select the **3rd possible result**
44. Tap **Submit Result**
45. Verify the Recommendation screen appears showing **"Ready for Diagnosis"** with reasoning
46. **Before confirming** — tap the **back arrow** (device back or app bar)
47. Verify the **Unsaved Changes** dialog appears
48. Tap **X** (close icon) on the dialog — verify you stay on the Recommendation screen
49. Tap the **back arrow** again → dialog appears → tap **Don't Save**
50. Verify you exit to the home screen and no session appears as saved
51. *(The session is now abandoned — restart from Step 1 and replay steps 1–45 to reach this screen again)*
52. Tap **Confirm Diagnosis**

---

## 8. Diagnosis Result

53. Verify the diagnosis screen shows:
    - Diagnosis name
    - Confidence percentage
    - Reasoning list
    - Repair recommendation paragraph
    - Numbered repair steps with time estimates
    - Cost estimate (parts range + labor)
54. Tap **Mark Repair Complete** — verify the checkbox toggles on
55. Tap **Mark Repair Complete** again — verify it toggles off
56. Toggle it back **on**
57. Tap **⋮** → tap **Save & Exit**
58. Verify you are navigated to the Sessions screen and the session appears in the list

---

## 9. Unsaved Changes Guard — "Save & Exit" path

59. Start a new session and progress to the Test Execution screen (steps 1–25)
60. Do **not** submit a result
61. Tap the **back arrow**
62. Verify the Unsaved Changes dialog appears
63. Tap **Save & Exit**
64. Verify the session is saved and you return to the home screen

---

## Checklist — Every Feature Covered

| Feature | Step(s) |
|---|---|
| Start session | 1–5 |
| Back from follow-up questions | 8–10 |
| Follow-up questions submit | 11 |
| Hypothesis selection | 13, 24 |
| Vehicle info dialog | 14 |
| Ask AI chat — first message | 17 |
| Ask AI chat — follow-up message | 19 |
| View TSBs | 22–23 |
| View Tree | 26 |
| Test execution + result selection | 27, 33, 43 |
| Continue Testing outcome | 30–31 |
| Pivot outcome | 35–36 |
| Pivot hypothesis selection | 37–41 |
| Ready for Diagnosis outcome | 45 |
| Unsaved changes — dismiss (X) | 47–48 |
| Unsaved changes — Don't Save | 49–50 |
| Confirm Diagnosis | 52 |
| Diagnosis result screen | 53 |
| Mark Repair Complete toggle | 54–56 |
| Save & Exit (menu) | 57 |
| Unsaved changes — Save & Exit | 59–64 |
