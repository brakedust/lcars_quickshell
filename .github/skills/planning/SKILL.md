---
name: planning
description: Create and maintain incremental plans with a checklist, ask clarifying questions, and require explicit user permission before implementation.
---

# Planning

Use this skill when the user asks to plan, scope, or break work into steps. Planning and implementation are separate phases: **never start implementing a plan without the user's explicit permission.**

As part of planning you are allowed to write plans and documentation in ./docs/plans.

## Plan first

1. Clarify the desired outcome, scope, constraints, and acceptance criteria. Ask focused questions when missing information could change the plan; do not silently make consequential assumptions.
2. Inspect relevant project context when available, and distinguish verified facts from assumptions.
3. Present a concise plan as an ordered checklist of small, independently verifiable increments:

   ```markdown
   - [ ] Increment 1 — outcome and completion check
   - [ ] Increment 2 — outcome and completion check
   ```

   Include dependencies, validation, and any decisions or risks that affect the work. Mark blocked or deferred items explicitly rather than treating them as complete.
4. If the user wants a persistent plan, use the requested location or an existing relevant plan file. If no location is clear, ask before creating a new file. Otherwise keep the checklist in the conversation.
5. Ask the user to confirm or revise the plan. **Plan confirmation is not permission to implement it.** Wait for a separate, explicit instruction to begin implementation.

## Permission gate

- Before explicit implementation permission, limit work to discussion and planning. Do not edit project files, run implementation steps, or make changes on the assumption that approval is implied.
- Treat approval of a plan, requests to save or revise it, and ambiguous replies as insufficient permission to implement.
- Begin only after a clear instruction to execute or implement the agreed plan. If the requested scope changes materially, pause and confirm the revised plan and permission.

## Execute from the checklist

After permission is given:

1. Use the checklist to choose the next increment: select the first unchecked item whose prerequisites are complete. Do not skip ahead or invent extra work.
2. Mark that item in progress before starting, if the checklist format supports it. Keep the checklist in the agreed location.
3. Complete and validate that increment, then update its status immediately. Record blockers, changed assumptions, and deferred work in the checklist.
4. Re-evaluate the checklist after each increment and use it to determine the next increment. Never report an item complete until its stated completion check passes.
5. If new information requires changing scope, dependencies, or acceptance criteria, update the checklist and ask for approval before doing work outside the agreed plan.
6. Stop when all approved items are complete, or report the blocker and the next unchecked item. Summarize completed work and validation.
