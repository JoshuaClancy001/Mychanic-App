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

1. Answer all 3 follow-up questions (any answers)
2. Verify the **Generate Hypotheses** button is active
3. **Before submitting** — tap the **back arrow**
4. Verify you return to the Start Diagnostic Session screen
5. Tap **Interactive Dynamic Mode** again, answer the questions again
6. Tap **Generate Hypotheses**
7. Verify a loading state appears, then the Hypothesis Selection screen loads

---

## 3. Check Car Info Modals 

1. Tap the **car icon** in the app bar → verify Vehicle Info dialog shows correct details → tap **Close**
2. Tap the **⋮ overflow menu** → tap **Ask AI**
3. Verify the chat sheet opens with the placeholder text
4. Type `What does P0101 mean?` → tap **Send**
5. Verify an AI response bubble appears
6. Type a follow-up: `What should I check first?` → tap **Send**
7. Verify the AI responds again (conversation continues)
8. Close the chat sheet
9. Tap **⋮** → tap **View TSBs**
10. Verify a list of TSBs loads with titles and numbers → close the sheet

## 4. Hypotheses Generate New Options

1. Tap the **Genereate New Options** button
2. Enter this into the box **I Think The Problem is with the Catalytic Converter** and tap **Submit Response**
3. Verify 3 new Hypotheses are generated and the top one relates to a catalytic converter issue


## 5. Hypothesis Selection

1. Verify 3 hypotheses are shown with confidence percentages
2. Verify that there are short descriptions and estimated time it will take
3. Select the **first hypothesis** (highest confidence)


## 6. Test Generate New Test

1. Verify there was a test to do when loaded
2. Tap **Generate New Test** 
3. Type **I think the problem is actually with the MAF sensor** into the box
4. Tap **Submit & Generate Test**
5. Verify a new test was given relating to the MAF sensor


## 7. Test Triggers New Hypotheses

1. Select **Record Findings**
2. Tap the option that says everything is normal
3. Verify it brings you to a new set of Hypotheses
4. Choose the top option again


## 8. Test Triggers More Testing

1. Select **Record Findings**
2. Tap the option that says needs more testing
3. Verify it brings you to a new test

## 9. Test Triggers Diagnostic Completion

1. Select **Record Findings**
2. Tap the option that says this is the issue
3. Verify it brings you to the **Confirm Diagnosis Screen** 
4. Choose **Keep Testing** and verify it brings you to a new test
5. Choose **New Hypotheses** and verify it brings you to more hypothesis options


## 10. Mark as Completed

1. Choose **Mark as Completed**
2. Verify there is 
    - Confidence on evidence pill
    - Recommended repair explanation
    - Reasoning
    - Repair Steps
3. Tap **Save & Close Session**
4. Tap **Cancel** Verify it closes Modal
5. Tap **Save & Close Session**
6. Tap **Save & Close**
7. Verify you can go back to the session history and can go back into the session and see the diagnosis summary 