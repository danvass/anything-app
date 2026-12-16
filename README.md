# Anything · local iPhone pilot

Open **Anything.xcodeproj** with Xcode 16 or later on macOS. Choose the Anything scheme, select an iOS 17+ iPhone simulator, and run. For a physical phone, select your team and a unique bundle ID in Signing & Capabilities. No API key, CloudKit entitlement or third-party SDK is required for the offline path. Run `./checks/mac.sh` on a Mac to test the package and compile the simulator target. Use `swift test` for the core alone (Linux requires the SQLite development headers).

## First five minutes

1. Tap the sparkle button, select **Our week** and apply the preview. This creates two local collections.
2. Add a task and a date idea. Tap the circle to complete the task.
3. Open the sparkle sheet, select Household, choose **Preview grid** and apply. The task persists. Add another task.
4. Choose **Undo last layout change** and restore. Verify both tasks remain. Inspect the fields and rows under **Settings & data**.
5. Try **Scoreboard**, add two player names and tap + to score. Select an earlier screen in Library to return to it. Each offline example creates fresh collections. Use the selection controls to reuse existing data.

## Optional inference

In Settings choose OpenAI or Mistral, enter an available model ID supporting Chat Completions function calls and save a revocable development key. Each provider has its own Keychain item. Use a small spend limit. The hosted adapters have been tested with simulated responses only. No hosted request was made during development.

Try “Make a packing checklist with an item, date and packed toggle.” Review the exact JSON before sending. To use existing data select collections and refer to local aliases, for example “Use c0 in cards with a check action on field 2.” Fields are zero-indexed. The request sends the typed prompt, model ID, generic instructions, tool definition and selected field types. Provider authentication uses a separate header. Do not include personal details in the prompt. Records, stored labels and keys are excluded from the model context. The provider still receives network metadata and may retain requests under its terms.

## Scope of this build

One validated tool, `propose_screen`, returns a complete local screen with up to six sections. The provider can append fields and create collections. The host resolves aliases, validates types, shows a read-only preview and commits only on Apply. No arbitrary code, automatic retries, background model calls or direct write tool. Saved layouts work offline. Screen restoration changes the layout while retaining records and added fields. The prototype uses append-only field positions and a single local workspace. It loads the local snapshot into memory and is intended for small datasets.

Use synthetic data. Local files are excluded from backup. There is no export, CloudKit sync, real shared game, calendar access, widget or full migration system yet. Deleting the app can lose records. The current SwiftUI host has been syntax-checked on Linux and needs Xcode compilation and device verification. The earlier HTML mockup uses simulated scenarios and a different navigation bar.

[Product plan](PLAN.md) · [Architecture](docs/Architecture.md) · [Planned agent](docs/Composer.md) · [Validation](docs/Validation.md) · [HTML concept](index.html)
