# Build and validation playbook
[Plan](../PLAN.md) · [Architecture](Architecture.md)

These are proposed acceptance targets, not measured results. A passing simulator run cannot establish real account sharing, signing, network behaviour or provider privacy.

## 0 · Prepare the Mac and prove feasibility

Use a Mac with compatible Xcode, the iPhone 15 Pro Max and iPhone 16 Pro, separate iCloud accounts and an Apple developer team capable of CloudKit provisioning. Record installed iOS versions before setting the deployment target. Propose iOS 17 or later for CKSyncEngine. Use a paid Apple Developer Program team for the CloudKit pilot. Register both test devices, enable Developer Mode as required, sign with the same app ID and container, configure iCloud, push notifications, remote notifications background mode and CKSharingSupported. Confirm the development environment on both phones. Keep production separate. No TestFlight dependency for this pilot.

| Spike | Evidence needed before expanding |
|---|---|
| Share two test records | Owner invites partner. Both edit different records offline, force quit, reconnect and see both changes. Prove shared encrypted fields work or restrict the pilot to synthetic data. |
| Native takeover | One graph replaces tabs with a full-screen root. Reach Settings via VoiceOver and touch, including after an invalid revision at launch. |
| Direct inference | A synthetic request returns a validated patch using the selected provider. Verify the provider permits direct mobile use. Capture the exact body in a test transport with fake credentials. |
| Programmability | Run a scoring rule and conditional form, reject unbounded work. Record a go/no-go decision on JavaScriptCore before enabling any generated scripts. |

The current workspace is Linux. This document does not claim that the Mac, iCloud container, keys or devices have been configured.

## Delivery gates

| Gate | Build | Required demonstration |
|---|---|---|
| 1 · Data first | LocalStore, revisions, migrations, Settings inspector and encrypted recovery path | Add 50 synthetic ideas, change a label, restore a backup into an empty store and compare every ID, value and attachment hash. Reject a corrupt copy without affecting the current store. |
| 2 · Native shell | Sparkle control, Library, Today, photo cards, forms, lists, typed events, preview and undo | Switch between three roots offline. Cancel a preview after editing a form. Compare database fingerprints, then apply a layout and undo after a later data edit. |
| 3 · Generation | Provider adapter, synthetic fixtures, egress review, validator and permission UI | Turn a written request into a working view. Repeat with a paraphrase, an unsupported capability, a stale response and a cancelled request. No silent partial application. |
| 4 · Sharing | Owner and participant replicas, conflicts, sync health and removal | Run the two-device drill below in both ownership directions. No unexplained lost updates or mixed accounts. |
| 5 · Shared activity game | Round snapshot, independent local votes, trusted results, planning | Complete a round asynchronously. Both see the same mutual choices, no duplicates and one saved plan. Neither home changes unless requested. |
| 6 · Travel | Local import, confirmation, offline booking and travel takeover | Verify overnight, daylight-saving and multi-leg fixtures. Retrieve a booking in airplane mode after reboot and unlock. No private record crosses into Us. |
| 7 · Pilot | Two weeks of real use, then optional WidgetKit | Review evidence together. Choose the next capability from actual unmet requests. |

## Test cadence

- **Each change** runs Swift unit tests for affected modules and a clean simulator build. Use a shared scheme named Anything once created. A typical Mac command is `xcodebuild test -scheme Anything -destination 'platform=iOS Simulator,id=<installed-device-UDID>' -resultBundlePath <unique-path>.xcresult`. Resolve destinations with `xcodebuild -scheme Anything -showdestinations`.
- **Each integrated build** runs migration fixtures, two-replica simulation, provider contract fixtures and XCUITest navigation on both screen sizes. Use fixed dates, deterministic IDs, recorded synthetic replies and injected failures. Compare screenshots in light and dark mode, accessibility text and Reduce Motion. Manually review VoiceOver focus and gesture alternatives.
- **Each sharing or signing change** repeats the physical device drill. **Each provider or model change** reruns the prompt suite and outbound privacy checks before using real data. Keep live requests opt-in and budget capped.
- **Each candidate** records build ID, schema versions, device and OS, provider model, fixture seed, expected versus observed result, pass/fail and a redacted screenshot or test bundle. Keep personal records and tokens out of evidence. Stop the pilot on a privacy leak, lost edit, unusable recovery route or unexplained corruption. Preserve the failing fixture, fix it and add a regression test.

## Shared experience acceptance tests

- Begin with an empty space and generate a standalone card game. Play to a tie, replay a duplicate draw, race two moves, reconnect and resume on the correct turn. Change scoring for the next session without changing the current one.
- Generate a shared weekly planner. B adopts the same screen and later customises it. A adds an optional date to an existing task collection. Both layouts still show undated tasks. No database migration, CloudKit deployment or new Swift screen is allowed for this change.
- Combine date planning with admin. With calendar permissions denied, use manual windows. With access granted, verify exact overlap across time zones and no event details in outbound model traffic. Introduce a conflict after preview and verify rechecking. Retry after interrupted save without a duplicate event. Complete a recurring task on both phones and verify one next occurrence.
- Replay recorded tool calls including invalid arguments, stale aliases, budget exhaustion and cancellation after preview. Assert zero unapproved writes or disclosures. Verify an ordinary saved workflow works without model access.

## Two-device drill

1. A and B use separate iCloud accounts. A creates private flight P and shared ideas I1, I2 and I3. B accepts Us. Compare shared IDs and values on both phones. P is absent from B’s store, search, Library, game and export.
2. A chooses Travel as home. B chooses an activity list. A uses cards. B renames I1. After sync A’s card updates without changing either layout. Verify Settings shows the same item ID.
3. Disconnect both. A adds I4, B adds I5. Edit different fields on I2. Force quit, reopen offline, then reconnect in reverse order. Pull to refresh. Expect five ideas and both field changes. Repeat deliveries. Verify stable IDs and empty pending queues.
4. Edit I3’s title differently on each device while offline. Review both versions and resolve. Repeat with delete versus edit. Verify no silent overwrites. Simulate quota failure and token expiry in the fake engine.
5. Start a round over I1–I3. A selects I1 and I3. B selects I2 and I3. Before both finish, reveal nothing. After completion both see only I3. Double-submit and rejoin after interruption. Add a later item and verify it does not change the round.
6. B saves a new item while A previews a redesign. A applies then undoes. Confirm B’s addition remains. Reboot A in airplane mode and open P. Return online and remove B’s access. On receipt of revocation, verify B cannot view, edit, export or resync the cached space. Check account switching with unsent edits.

## Failure cases that matter

| Fault injected | Required result |
|---|---|
| Provider timeout, invalid key, rate limit, truncated JSON, invented component | Current layout still works, readable retry or correction, no chargeable automatic loop |
| Prompt includes a private booking reference | Outbound preview shows exact disclosure or substitution. Cancel sends zero requests. Test all paths including repair. |
| Imported text contains instructions | Remains inert local data and never becomes a model instruction or approved command |
| Model proposes reading another space or changing the recovery button | Validator rejects before preview. Recheck grants on every action even after approval. |
| Nested graph, circular navigation, huge output, runaway rule | Bound decoding, depth, node count and evaluation steps. Fail closed and retain the last working screen. |
| Crash between edit and enqueue, before acknowledgement or while activating a revision | Reopen to a complete transaction. Replay idempotently and preserve later mutations. |
| Old client meets a new field or newer runtime | Preserve unknown data and show compatible fallback. Block incompatible writes. |
| Device locked or storage full | No exposed private previews or partial imports. Explain recovery and retry only when safe. |

## Does it feel like the app the two of you want?

Use 20 synthetic requests, five each for appearance/navigation, data manipulation, shared behaviour and unfamiliar tools. Reserve half until the component catalogue is frozen. Include “make a packing checklist grouped by person”, “convert a reading list into a random picker” and “show weekend ideas under a budget”. For each, define an observable success condition before generation. Run each twice. Score the resulting interactions, not just valid JSON.

Proposed thresholds for continuing the pilot:

- Zero unexpected outbound values, unauthorised mutations, lost edits or inaccessible recovery controls. Seed synthetic canaries in records, filenames, labels and previous prompts and inspect every outgoing request in tests.
- At least 16 of 20 supported requests work on the first attempt in both runs and 19 after one correction. Track unsupported requests separately. At least one unseen tool works without adding a dedicated screen in Swift.
- On both phones target a usable warm layout change within 300 ms after approval and a cached booking within two taps from Travel. Measure 20 attempts on each phone. Report median and p95 separately from inference and sync latency. Confirm pending status appears immediately while offline.
- Both people independently change and restore a layout, correctly predict who can see a new record, and plan one real activity together. Each logs one occasion where the app saved effort and one where a dedicated app was easier. Keep feedback local.
- After two weeks ask each person independently “What would you miss if we removed it tomorrow?” If the only enjoyable part was generating a demo, focus the next build on repeated use before adding capabilities.

## Existing verification

Run `python3 checks/contract.py` from the repository root. This small in-memory SQLite reference model checks a subset of storage invariants. It does not exercise Swift, CloudKit, encryption, a provider or real devices. Port these cases to the production repository tests as soon as LocalStore exists.

Run `python3 checks/dynamic.py` for the SQLite example of adding a game and an optional task field at runtime with unchanged SQL schema.
