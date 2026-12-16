# Composer · the agent and its tools

[Plan](../PLAN.md) · [Architecture](Architecture.md) · [Acceptance tests](Validation.md)

## Implementation checkpoint

The [local pilot](../README.md) implements a narrow subset of this design. One typed proposal replaces separate model calls for schema, layout and row actions. A user chooses input collections explicitly. The host compiles and validates a proposed screen against that immutable scope. The model has no commit or read-record capability. Preview, approval, conflict checks, recovery and local actions are deterministic host operations. The multi-step agent below remains a roadmap. Add new calls only where a task demonstrably needs another observation or capability.

## Two kinds of requests through one button

“Build us a weekly planner” produces a persistent experience. “Find us a free evening this week and split the admin before then” runs a workflow and proposes specific actions. A request may combine both. The agent can start with an empty space. It can also assemble existing information without duplicating it. A shared experience has a common versioned screen and behaviour definition that both people can adopt, with optional local overrides. Opening it does not replace either home.

## Proposed implementation

Build a small native Swift actor called ComposerSession. Use URLSession with a provider adapter for structured tool calls and a Codable tool catalogue with JSON Schema descriptions. Start with one provider supporting custom function calls, strict structured results and user-supplied mobile credentials. Prefer an OpenAI-compatible Chat Completions adapter if supported by the chosen provider. Test its actual schema support. No hosted agent, general shell, MCP dependency or embedded API key. An adapter converts provider responses to the same internal operations. Use a fake adapter for repeatable tests.

1. The host records the active screen, authenticated person, scope, granted capabilities and current revisions. Keep these local. Ask a clarifying question only when ambiguity affects the outcome, such as which calendar to write to.
2. Create an expiring draft and per-request aliases. Send the approved instruction, tool descriptions and relevant abstract structure. The model proposes calls. The phone checks argument types, references, roles, scope, resource budgets and data sensitivity on every call.
3. Execute read tools locally. Return only permitted summaries or opaque handles to the provider. A handle can refer to a local query result without revealing its rows. Raw results remain on the phone. Show outbound content and require approval for new disclosures. Reuse only the preapproved structural context and sanitised tool status within the run. Never submit imported text, database errors or calendar titles as instructions.
4. Apply edits to the draft only. Compile and test locally, return bounded issue codes such as UNKNOWN_FIELD and let the model repair the draft. Initial limits are eight model turns, two repairs and a user-set spend ceiling. Stop on repeated failures, cancellation or stale permissions. A failed run leaves the current app usable.
5. Present an interactive preview or an action review showing recipients, affected records, external writes and conflicts. Recheck revisions, grants and current availability. Only the native host can commit after user confirmation. Save local changes and queue sync atomically. External writes use a separate, retry-safe operation log. Never imply a calendar entry was saved before confirmation. Undoing a layout does not undo an external event.
6. Keep approved workflows as typed plans that execute locally. A game tap, score update, task completion or calendar overlap calculation requires no model call. The AI can revise rules later. Pin active sessions to their original rules until both participants accept a restart or migration.

## Tool catalogue for the first build

| Tool group | Examples | Boundary |
|---|---|---|
| Discover | inspectScreen, listCapabilities, describeSpace, findCompatibleFields | Scope-limited aliases, types, supported operations and dependencies |
| Model data | draftCollection, draftField, draftRelation, proposeMigration | Optional additions first, local conversion report for type changes |
| Use information | buildQuery, intersectAvailability, groupByOwner, rankCandidates | Local execution, opaque result handles, no general SQL |
| Design | composeScreen, bindView, setRoot, defineNavigation, addSharedView | Patch a versioned graph, enforce recovery and accessibility |
| Behaviour | defineState, defineTransition, setRule, bindAction, defineRecurrence | Metered operations over permitted state, no arbitrary native calls |
| Collaboration | proposeRound, proposePlan, proposeTask, proposeCalendarEvent | Drafts only, no silent invitations, assignments or writes |
| Verify | compileDraft, simulateEvents, validateBindings, previewDiff | Synthetic fixtures and local preview, no live side effects |

If a primitive is missing, say so and offer a supported alternative. A new scoring rule can be composed from existing operations. Access to a new iOS sensor needs a native adapter, permissions and a new build.

## New data without new builds

SQLite and CloudKit have a fixed envelope for definitions, objects, relationships, experience definitions, sessions and actions. Store versioned payloads as encoded data in generic records. Use local indexes for approved queryable fields. A field definition is itself a row with stable ID, owner scope, type, constraints, optionality and version. A new relationship references stable object IDs. A new collection needs zero SQL DDL and zero CloudKit schema deployment. New primitive types still need engine support.

Distinguish three cases. A board and a calendar can project the same task differently. A calendar requiring an absent start time can offer an optional field and an unscheduled section. A new game can create its own session data with no task dependency. Use typed lists, records and references for compound values. Keep large assets separate. Do not infer a destructive conversion from a display request. Validate remote definitions before using them, fetch missing dependencies and keep unknown versions intact.

## Three end-to-end examples

**A standalone card game.** “Invent a short game where we take turns claiming cards to get closest to 21.” Draft a session with a shuffled deck, visible cards, current player, totals, phase and rules version. A native shuffle runs once. Actions draw or hold. The rules reject out-of-turn moves, handle ties and an exhausted deck, and end the session. Use an expected revision and unique move ID on a single CloudKit session record. Resolve competing moves by conditional server save, revalidate stale moves and show unconfirmed turns as pending. Start with open cards and asynchronous play. Hidden hands need separate privacy design. Low-latency simultaneous play needs another transport.

**Plan a date together.** Each phone requests EventKit calendar read access independently, computes free windows locally and offers to share only selected windows for a bounded time. Offer manual availability if access is denied. Time ranges can reveal routines. Show the exact windows before sharing and expire them. Intersect locally, filter saved activities by duration and budget, and present proposals. For example, 18–21 and 19–22 overlap for two hours. If no ideas exist, the model can propose general activities from approved constraints. Both accept a plan. Recheck availability and show a native event editor on each phone for personal copies or designate one writer for an existing shared calendar. Track changes, cancellations and calendar identifiers locally. Never write the same shared event twice.

**Household admin.** Create tasks, owners, due dates, recurrence and completion history when first requested. Offer “mine”, “ours” and “unassigned” over the same tasks. A weekly review groups overdue items, proposes a fair split using local counts and suggests free time for an errand before a date. A proposed owner can decline. Give recurring instances stable IDs derived from series and occurrence so two phones do not duplicate them. No autonomous messages or purchases.
