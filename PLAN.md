# Anything for two
## Product and engineering plan · 01

**Us is a shared workspace.** Either person can ask AI to create a new activity from scratch, change a shared interface or help carry out a plan. Support a standalone card game, joint scheduling, planning dates and recurring household admin. Experiences can combine these functions while each person retains a personal home. See [the AI harness, tools and worked examples](docs/Composer.md).

**First proof.** Save a place together, see it in two different interfaces, turn the list into a game, then put one phone in Travel mode. Add a place from the other phone. Undo the redesign. Both people should still have all their places, only one should see the booking, and neither should need to understand databases to check what happened.

This is a proposed engineering plan. [The current demo](index.html) is a visual reference with simulated data. Its permanent bottom bar is superseded by the single control below. [Technical design](docs/Architecture.md) · [Build and validation](docs/Validation.md) · [Executable data checks](checks/contract.py)

## The experience

**One small, always available button.** Place a system sparkle symbol above the bottom trailing safe area with an accessible label “Change app or open Settings”. One tap opens a native sheet, focused on the current screen, with a prompt, change history, Library and Settings. Long press offers direct shortcuts. Give it a 44 pt minimum target, move it above the keyboard, and keep it reachable in every generated presentation. The host owns presentation, so a generated full-screen game cannot obscure it. A launch recovery option opens the same tools if a layout fails.

The entire surface behind that control is yours to change, including the root screen, navigation, tabs or absence of tabs, hierarchy, actions, type treatments and theme. Today is a starting design. Library is a way back to previous experiences and can also be placed on any screen. Changes happen only when requested. Nothing promotes a trip automatically.

**Visual direction.** Keep the [editorial travel](Travel.png) and [shared activity](Us.png) compositions. Use SwiftUI navigation, system materials, semantic colours, grouped lists, native sheets, SF Symbols, a rounded photo crop, a serif system title and system body type. Prefer standard controls with system appearance on the installed OS. Never fix text sizes to match a screenshot. Allow expressive game layouts, including reduced motion and labelled button alternatives to swipes.

### What changing the app feels like

| What you ask | What happens on the phone | What remains untouched |
|---|---|---|
| “Show our places as cards, newest first.” | Preview cards over the existing collection. Apply to my phone. | Partner’s layout, item identifiers, permissions |
| “Make this a game where we both choose.” | Propose a round over a snapshot of the items. Invite the other person to join from Us. Each can choose cards or a list. | Original list, unrelated spaces, partner’s home |
| “Make Travel take over. Lose the tabs.” | Preview a full-screen itinerary with one-tap booking access and a link to shared places. | Flights stay private, Us stays shared |
| “Let us rate ideas out of five.” | Preview the new field, who can see it and what existing rows will show. Require separate confirmation for shared schema changes. | Existing entries remain unrated, never silently scored zero |
| “Go back to how it was before Paris.” | Restore the earlier layout using today’s data. Show missing bindings before applying. | All intervening edits, new fields, game results |

**Apply is a local decision.** Show the actual preview, affected data, audience, new permissions and any unavailable capability. Let the person edit, cancel, apply or undo. The default scope is “My screen”. Sharing data, inviting someone and changing the meaning of shared fields are distinct actions. A partner can use a shared feature without accepting someone else’s layout or paying for AI.

### Data in Settings

Start with a human-readable overview. An illustrative view might read as follows.

```text
Data & Sync                              Check now
On this iPhone
  Travel                     3 flights · Only me
  Layout history                      8 versions
Shared with my partner
  Us                       24 ideas · 1 pending
  Date match                         1 open round

Last confirmed sync                    3 min ago
Needs attention                  1 edit conflict
  Review changes                  Compare values
  Recovery                     Export or restore
  AI privacy                Review sent requests
```

Tap a collection to see its owner, participants, storage location, last successful sync per scope, unsent changes, records, fields and types, attachments and which screens depend on it. Tap a field to see its stable ID, label history and sample values locally. Advanced details show schema version, duplicate IDs, invalid references and recovery actions. A change to the layout must never remove this inspector. Hide sensitive content until unlocked. Show outbound request summaries by default, with the exact request available before sending. Avoid retaining raw prompts in history.

## Decisions to carry into implementation

| Decision | Reason | Revisit when |
|---|---|---|
| SwiftUI host and a versioned description of screens, data bindings and actions | Native behaviour and reliable rollback while allowing the whole screen to change | A real use case needs a new primitive |
| Programmable behaviour via a bounded expression language first, then evaluate JavaScriptCore | Functions, scoring, branching and custom workflows can be validated before execution | The runtime passes the isolation and resource tests in the build plan |
| Local SQLite on each phone, shared records through CloudKit | Fast offline reads and independent edits to different records | Collaboration requires low-latency presence or authoritative game logic |
| Private travel on the device by default, one invite-only shared space | Minimise accidental disclosure and support the two known people | Explicit request for cross-device private backup or more members |
| External model for design, chosen by each user, direct from the phone | No model server to run, no inference needed during normal use | A provider requires a confidential server credential, or distribution grows |
| No developer-operated backend for v1 | Apple handles sharing and the provider handles inference | Always-on inbox processing, stronger multiplayer guarantees or central billing become necessary |
| Personal signed builds first | Validate daily use before optimising for distribution | A public release needs separate review of generated software, privacy, moderation and payments |

## Build order and definition of success

1. Prove the risky assumptions on two devices with synthetic data. Verify real CloudKit sharing, a provider request containing no stored values, and a full-screen interface that cannot hide recovery.
2. Build local persistence, the inspector, backup and recovery. Seed private travel and shared ideas. Make a second renderer read the same IDs.
3. Add the native editor and working previews. Run recorded model responses before connecting live inference. Ship one real prompt to change the whole home screen.
4. Complete two-way offline sync, conflicts and revocation. Build shared experiences on this foundation. Test a standalone game from an empty space and a weekly planner combining date ideas, availability and household admin. Add private travel import and offline booking detail.
5. Test generality with unseen requests, pilot for two weeks and decide whether broader scripting is worth its risk. Add a widget only after the underlying data and privacy checks pass.

The product succeeds if both people independently use it for a real decision, either can change their own layout without help, and they trust what is private and what is shared. The engineering gates and proposed thresholds are in [the verification plan](docs/Validation.md). Do not treat a good-looking demo as evidence for sync, data safety or open-ended generation.
