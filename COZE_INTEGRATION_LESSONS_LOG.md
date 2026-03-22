# Coze Integration Lessons Log

Last updated: 2026-03-22

## Non-negotiable rules

1. Follow Coze official event semantics exactly.
`conversation.message.delta` is incremental preview data. `conversation.message.completed` with `role=assistant` and `type=answer` is the authoritative final answer. Do not invent a custom interpretation.

2. Do not mix assistant event types into the final answer.
`verbose`, `follow_up`, `tool_output` and other non-`answer` payloads must not be merged into the user-visible final answer or workout-plan parsing input unless the official docs explicitly require it.

3. Workout-plan parsing must only use the final completed answer.
`[PLAN]...[/PLAN]` extraction and `WorkoutPlanParser.tryParse()` must use the completed assistant answer as the primary source of truth. Do not parse partially streamed delta text as if it were final data.

4. UI display and plan persistence must be separated.
Natural-language preview can stream first. Fake loading card can show while the plan is still being parsed and saved. The real workout-plan card must only appear after plan save succeeds.

5. Do not “improve” the protocol by ad hoc buffering logic unless there is hard evidence.
If Coze already documents the event model, use that model. Do not add speculative line-based stitching, mixed-source content merging, or custom fallback behavior without verifying against the official protocol and a captured real trace.

6. Always verify with real device traces before changing stream logic.
For chat-stream changes, capture real device logs, chat records, and workout-plan DB state first. Do not guess from symptoms alone.

7. Prefer minimal, reversible changes on hot paths.
For homepage chat flow, keep changes small and isolated. Make a backup before edits that touch stream handling, card insertion, or input-area layout.

8. Treat homepage fixed input-area visuals as a stability-sensitive zone.
Do not introduce oversized animated assets, custom overflow tricks, or aggressive adaptive sizing in the fixed bottom input area unless they are verified on a real device. If a visual enhancement causes layout instability, roll it back to a finite static version first, then optimize safely.

## What went wrong in this project

- We previously let streamed content and final plan parsing share the same ambiguous source, which made the fake plan card and real plan state diverge.
- We also changed homepage stream behavior before fully aligning with Coze official docs, which increased instability and debugging cost.
- A separate display bug showed “all rest” even though `workout_plan.db` already contained the correct sessions. That proved the bug was in frontend refresh/state sync, not in Coze plan content.

## Required debugging checklist for future Coze changes

1. Read the official Coze event documentation first.
2. Capture one real stream trace from device before editing.
3. Check both chat persistence and `workout_plan.db` after reproduction.
4. Confirm whether the bug is protocol, parsing, persistence, or UI refresh.
5. Only then patch the narrowest layer that is actually wrong.

## Current resolved decisions

- Natural language should appear first.
- Workout-plan loading placeholder can appear while plan save is pending.
- Real workout-plan card appears only after save succeeds.
- Workout-plan page must actively refresh when entered.
- `savePlan()` must reload plan and related logs after persistence.

## Additional UI lesson

- The homepage `BOTTOM OVERFLOWED BY Infinity PIXELS` bug was isolated to the bottom input area's action-scan visual path. Reverting that widget to a conservative static finite-size version removed the overflow on a real device. Keep fixed-area visuals boring first, then add effects only after device validation.
