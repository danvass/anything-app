# Technical architecture
[Product plan](../PLAN.md) · [Validation](Validation.md)

## Boundaries

```text
              User taps the permanent control
                           │
           Host editor and trusted permission UI
                           │
     Local intent mapping → outbound review → provider
                           │                     │
         read-only preview ← validator ← proposed patch
                           │
              approval + transaction
                           ↓
      versioned screen graph → SwiftUI renderer
                           │
            typed actions and subscriptions
                           ↓
       policy checks → domain commands → local SQLite
                                              │
                                   durable change queue
                                              ↕
                                 Apple CloudKit · Us
```

External inference runs through [Composer](Composer.md) only on request, for app changes and assistance with shared tasks. The renderer, scripts, imported documents, extensions and sync worker have no model credentials. “No server” means no custom backend. The inference service receives approved request content and network metadata. CloudKit receives the records designated for sharing. Airplane mode supports all previously installed views, manual edits, drafts and layout rollback. New AI requests wait for an explicit retry.

## Native modules

| Target or module | Owns | Keep out |
|---|---|---|
| AppHost | SwiftUI root, overlay, sheet, Library, settings, safe boot, accessibility | Provider-specific parsing |
| DefinitionKit | Versioned Codable graph, patch operations, compiler, resource budgets, compatibility | Storage and networking |
| NativeViews | Component catalogue, native navigation, reusable cards, forms, gestures, charts | Raw SQL, account credentials |
| Domain | Field types, capabilities, scope, commands, reducers, validation | SwiftUI and CloudKit types |
| LocalStore | SQLite transactions, migrations, history, snapshots, integrity, attachments | Arbitrary model queries |
| Sync | CloudKit mapping, shares, retry queue, conflicts and account transitions | Layouts, keys and local-only data |
| Composer | Context minimisation, provider adapters, proposed diffs, cost controls | Direct database and permission mutation |
| Runtime | Validated expressions, event handlers, optional experimental scripts | Dynamic framework calls, file and network access |

Use Swift concurrency. Keep UI updates on the main actor, serialize mutations through a store actor and execute inference, decoding and expensive transforms off the main actor. Start with one iOS target and local Swift packages where useful. Use a migration-capable SQLite wrapper such as GRDB pinned to a reviewed version. Isolate storage behind a repository so a wrapper can be changed. Keep a separate test host with fake time, in-memory storage, mock transport and two replicas.

## Durable data contract

Each installation has its own database in Application Support. Never upload a live SQLite file as the collaboration unit. Two offline writers produce incompatible file snapshots, SQLite may have committed pages in a WAL, and a file cannot enforce sharing per collection. Use a transactionally consistent SQLite backup for recovery only.

Keep the physical schema small and stable. A new user collection is metadata and typed records, so no generated DDL or CloudKit record type is needed per idea.

| Local entity | Essential fields and invariant |
|---|---|
| Space | stable ID, owner, account binding, scope, zone identity, state. Local-only is the default. |
| Collection and Field | immutable IDs, space, version, semantic type, constraints, mutable label, retired flag. Labels never form foreign keys. |
| Item | ID, collection, typed payload keyed by field ID, revision, tombstone. Validate all values at the command boundary. |
| Attachment | content ID, parent, scope, protected file path, checksum, sync state. Never reuse a private attachment in a share by reference. |
| Experience and Revision | local ID, graph, parent revision, required capabilities, component versions and active pointer. Preserve a bundled safe layout. |
| Binding | revision, collection ID, field ID and expected type. Permit many views of one field. Block cross-space writes. |
| Round and Decision | frozen ordered item IDs, rules version, participant, decision state. One response per participant and item per round. |
| PendingChange and ReplicaState | account, database, zone, record ID, mutation ID, base version, last server copy, dirty fields, retry state and engine checkpoint. |
| Conflict and Audit | affected IDs, compared versions and resolution status. Keep local values protected and log only event types outside the store. |

Money uses integer minor units and currency. Flights store departure and arrival instants plus each airport’s IANA time zone and source text for review. Use calendar dates for all-day activities. Foreign keys include scope where relevant. Validate IDs and types before accepting remote records, quarantine unknown versions, retain unknown fields on round trips and fetch dependencies before surfacing incomplete records.

**Example.** The shared item I7 has a title under field F2. The two local layouts bind F2 to a list label and a card title. Renaming F2 changes the label only. Adding optional rating F9 leaves I7 unrated. Reverting the card layout changes one active revision pointer. I7, F2, F9 and later votes survive. Shared items never include a backlink containing a private booking identifier.

### Migrations and repair

- Keep three versions separate — SQLite format, shared collection schema, and screen/runtime format. Test upgrades from every released fixture. A future unsupported schema opens read-only with an explanation.
- Personal layout changes append a revision and switch the active pointer atomically. Recheck the base revision and schema at Apply. Preview uses snapshots and a fake action sink. Reject stale plans or regenerate the diff.
- Shared schema changes are owner-coordinated. Begin with additive optional fields. For a type change create a successor field, dry-run conversion, show affected counts and failures, retain original values and allow old clients to read the original. Defer destructive drops. A local undo never rewinds a shared database.
- Enable foreign keys on every connection. On migrations and explicit checks run integrity and foreign-key checks, validate typed payloads, references, attachments, duplicate logical IDs and queue consistency. Report the affected scope and last known good revision. Never silently reset a damaged database.
- Before migration or import create a verified backup with the SQLite backup API and a manifest of attachments, versions and hashes. Protect local files with iOS Data Protection, including sidecars. Exclude local-only sensitive files from automatic backup if promising device-only storage. Explain loss on device loss and offer encrypted, user-directed export with a separately recoverable secret. Exclude the API key, CloudKit tokens and revoked shares. Test wrong passwords and corrupted archives.
- Restore to a staging store, validate and show a diff before switching. Reconcile shared records with current server state and access before replaying any edits. Never overwrite a partner’s newer data by restoring an old snapshot. Sync is not a backup.

## CloudKit for two iCloud accounts

Use a custom record zone dedicated to Us in the owner’s private database. Create a zone-wide CKShare, disallow public access and invite only the second iCloud account with read/write permission. Use Apple’s sharing UI and accept the invitation into the participant’s shared database. Verify the accepted zone ID, owner and permissions. Never place private records in this zone. Use opaque record names and minimal share metadata.

Use fixed CloudKit types for collection definitions, items, attachments, shared definitions, sessions, actions, relationships, rounds and responses. Keep app schema versions in their payloads. Use supported encrypted fields from the initial CloudKit schema for sensitive values, keep names and metadata minimal, and verify compatibility on a shared zone before promising protection. No blanket claim of end-to-end encryption. If the privacy requirement includes hiding contents from the cloud operator, make application-layer encryption, authenticated key exchange, recovery and rotation a separate prerequisite before real shared data.

1. Commit each local edit and pending mutation in the same transaction. Show “Saved on this iPhone” until confirmed. Sync only allowed record types in the bound zone.
2. Use CKSyncEngine with separate state per account, database and environment. Register pending changes from the durable queue, persist serialized state and server system fields, and reconcile unacknowledged work after restart. Apply fetched batches idempotently. Only acknowledge the mutation actually saved, preserving newer local changes.
3. Merge disjoint fields against a known base. If the same field changed differently, preserve both candidates and ask the user. A deletion competing with an edit becomes a recoverable conflict. Use tombstones until safe compaction. Handle repeated deliveries by stable record and mutation ID. Respect retry-after, distinguish quota from connectivity, and offer foreground refresh. Push timing is never guaranteed.
4. On account switch stop workers, hide the prior account’s store and open a separate namespace. On confirmed revocation invalidate grants, remove cached shared data and derived previews, and stop queued sends. Offline revocation cannot erase an offline copy instantly. Explain this and require revalidation before sensitive exports. Rebuild an expired checkpoint by refetching and reconciling pending edits.
5. The owner controls the share. CloudKit share permissions do not provide field-level secrecy between participants. App-level rules guide trusted clients. Validate how owner deletion, participant departure and reinvitation affect retained copies.

**Matching game privacy.** In the first version keep draft votes local, then submit each completed ballot on explicit confirmation. A trusted native reducer displays only the intersection after both submit. Never expose raw ballots to generated views or scripts. Shared records may be readable by the other participant at the storage level. This is a casual game with hidden UI, not cryptographic secrecy. If both require secret nonmatches, defer storing ballots in the shared zone and design a reviewed private matching protocol. Freeze item IDs at round creation, ignore later additions and explicitly mark removed items unavailable.

## Model boundary and programmable interfaces

**Choose a provider once per phone.** Support one adapter initially with structured output, a fixed HTTPS endpoint, short timeouts, cancellation, token limits and documented retention settings. A user-supplied, revocable, spend-limited key goes into a non-synchronising Keychain item with when-unlocked, this-device-only access. Allow replacement, deletion and a synthetic connection test. No keys in preferences, exports, generated code, error reports or shared data. Refuse cross-host redirects. Evaluate provider policy before use. The partner needs a key only to generate changes herself.

**Default outgoing payload.** Send an approved design instruction, relevant component signatures, generic field types, temporary aliases and a minimal redacted view outline. Build it from an allowlist. Never serialize the live view tree, raw records, photos, custom labels, booking numbers, contacts, documents, location, prior chats or diagnostics. A typed prompt itself can disclose personal data. Offer local substitutions and an exact readable outbound preview including any repair request. If the user declines, send nothing. Hide confidential headers. Allow generic prompts with local binding selection after generation. No background inference or automatic retries containing new context.

An example proposed response for a full-screen redesign follows. The aliases are scoped to this request. The phone resolves them and computes the actual permissions.

```json
{
  "format": 1,
  "base": "v8",
  "operations": [
    {"op":"defineScreen","id":"s1","root":{
      "kind":"stack","children":[
        {"kind":"heading","text":"Next up"},
        {"kind":"list","source":"c1","orderBy":"f1","row":{
          "kind":"card","titleField":"f2","onTap":{"action":"openDetail","source":"currentRow"}
        }}
      ]
    }},
    {"op":"setHome","screen":"s1"}
  ]
}
```

Validate response size, syntax, allowed nodes, aliases, bindings, types, nesting, accessible labels, safe navigation, runtime cost, permissions and base version. Compute the diff locally. Preview with actual data on the device and simulate writes. Require approval, persist atomically, and monitor first render. On failure restore the last good revision. No generated response can give itself access, trigger a model request or modify the inspector.

**Approach 3 in stages.** Compile a small typed action language supporting filters, bounded maps, scoring, conditional transitions, forms and scoped commands. That allows new behaviour without generating a Swift binary. For example a round combines a sequence of item IDs, local yes/no actions, a completion condition and a trusted result query. Do not depend on a fixed set of complete app templates.

Prototype JavaScriptCore separately for pure transforms over bounded, already-authorised inputs. No JSExport of general-purpose native objects. Accept only validated values or proposed actions. A background thread and a timer alone cannot reliably stop runaway JavaScript or memory exhaustion. If the supported runtime cannot enforce execution and allocation limits, keep arbitrary generated JavaScript disabled. Continue using the metered evaluator. Revisit App Review Guidelines 2.5.2, 4.7 and 5.1 before distribution.

## Travel and widgets

Import a user-selected screenshot or PDF, extract text locally using Vision or PDFKit, and confirm critical fields against the source. Store a protected offline copy. Flag ambiguous dates, duplicate legs, cancellations and missing zones. Label booking information as imported, with a timestamp. Live status requires a separate provider. No mailbox access in v1.

A later WidgetKit extension reads only an approved, redacted snapshot in an App Group. Configure which experience to show, allow the user to add the widget and deep-link to the correct local view. No API key or full database in the group. Clear expired or revoked snapshots, mark freshness and respect system refresh budgets.

## Primary references

[CloudKit shares](https://developer.apple.com/documentation/cloudkit/ckshare/init(recordzoneid:)) · [Sharing sample](https://developer.apple.com/documentation/cloudkit/sharing-cloudkit-data-with-other-icloud-users) · [CKSyncEngine](https://developer.apple.com/documentation/cloudkit/cksyncengine-4b4w9) · [Encrypted values](https://developer.apple.com/documentation/cloudkit/ckrecord/encryptedvalues) · [Keychain accessibility](https://developer.apple.com/documentation/security/ksecattraccessiblewhenunlockedthisdeviceonly) · [JavaScriptCore](https://developer.apple.com/documentation/javascriptcore/jscontext) · [SQLite backup](https://www.sqlite.org/backup.html) · [Review guidelines](https://developer.apple.com/app-store/review/guidelines/)
