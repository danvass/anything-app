import XCTest

@testable import Composer

private struct Fake: Inference {
  let data: Data
  func send(provider: Provider, body: Data, key: String) async throws -> Data { data }
}

final class ComposerTests: XCTestCase {
  func draft(_ example: Example, _ state: Snapshot) throws -> Draft {
    try Context(state, allowing: []).compile(example.plan())
  }

  func testPreviewAndPersistence() async throws {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: path) }
    let store = try Store(path: path.path)
    let initial = try await store.snapshot()
    let plan = try draft(.home, initial)
    XCTAssertEqual(try plan.preview(over: initial).collections.count, 2)
    let before = try await store.snapshot()
    XCTAssertNil(before.current)
    let saved = try await store.apply(plan)
    let reopened = try await Store(path: path.path).snapshot()
    XCTAssertEqual(saved.history, reopened.history)
    XCTAssertEqual(saved.collections, reopened.collections)
  }

  func testConcurrentDraftAndRecordValidation() async throws {
    let store = try Store(path: ":memory:")
    let initial = try await store.snapshot()
    let state = try await store.apply(draft(.score, initial))
    do {
      _ = try await store.apply(draft(.travel, initial))
      XCTFail("Stale draft accepted")
    } catch Issue.stale {}
    let spec = state.collections[0]
    let bad = Entry(collection: spec.id, values: ["A", "oops"])
    do {
      _ = try await store.save(bad, version: state.version)
      XCTFail("Invalid row accepted")
    } catch Issue.invalid {}
    let after = try await store.snapshot()
    XCTAssertEqual(after.version, state.version)
    XCTAssertTrue(after.entries.isEmpty)
    XCTAssertEqual(after.collections.count, 1)
  }

  func testLocalActions() async throws {
    let store = try Store(path: ":memory:")
    for example in [Example.score, .home] {
      let d = try draft(example, await store.snapshot())
      let spec = d.changes[0]
      let entry = Entry(collection: spec.id, values: ["Sam"])
      let action = d.screen.panels[0].layout
      let once = try spec.perform(action, on: entry)
      let twice = try spec.perform(action, on: once)
      XCTAssertEqual(twice.values.last, example == .score ? "2" : "false")
    }
  }

  func testProviderAndRestoration() async throws {
    let store = try Store(path: ":memory:")
    let state = try await store.apply(draft(.travel, store.snapshot()))
    let id = state.collections[0].id
    let row = Entry(collection: id, values: ["Private route", "2028-02-29", "SECRET-123"])
    let filled = try await store.save(row, version: state.version)
    let context = Context(filled, allowing: [id])
    let request = try Request(
      provider: .openAI, model: "test", prompt: "Use a grid", context: context)
    let body = String(decoding: request.body, as: UTF8.self)
    for secret in ["Private route", "SECRET-123", "Booking", id.uuidString, "Flights", "Travel"] {
      XCTAssertFalse(body.contains(secret))
    }
    let args = """
      {"title":"Trip","sections":[{"heading":"Journey","source":"c0","style":"grid",
      "action":"detail","target":0,"additions":[{"label":"Gate","kind":"text"}]}]}
      """
    let call: [String: Any] = [
      "type": "function", "function": ["name": "propose_screen", "arguments": args],
    ]
    let data = try JSONSerialization.data(withJSONObject: [
      "choices": [["message": ["tool_calls": [call]]]]
    ])
    let draft = try await request.generate(using: Fake(data: data), key: "fake")
    let applied = try await store.apply(draft)
    XCTAssertEqual(applied.collections.count, 1)
    var updated = applied.collections[0].padded(row)
    updated.values[3] = "A12"
    let latest = try await store.save(updated, version: applied.version)
    let restored = try await store.restore(state.current!.id, version: latest.version)
    XCTAssertEqual(restored.current?.title, "Travel")
    XCTAssertEqual(restored.entries, [updated])
    XCTAssertEqual(restored.collections[0].fields.count, 4)
  }

  func testUnknownToolAndOversizedResponse() async throws {
    let context = Context(try await Store(path: ":memory:").snapshot(), allowing: [])
    let request = try Request(provider: .mistral, model: "test", prompt: "Plan", context: context)
    let invalid =
      #"{"choices":[{"message":{"tool_calls":[{"type":"function","function":{"name":"save","arguments":"{}"}}]}}]}"#
    for data in [Data(invalid.utf8), Data(count: 131073), Data()] {
      do {
        _ = try await request.generate(using: Fake(data: data), key: "fake")
        XCTFail("Invalid response accepted")
      } catch let issue as Issue { XCTAssertTrue([Issue.response, .limit].contains(issue)) }
    }
  }

  func testRejectUnknownAliasAndIncompatibleAction() async throws {
    let store = try Store(path: ":memory:")
    let state = try await store.apply(draft(.home, store.snapshot()))
    let context = Context(state, allowing: [])
    for source in ["c0", "new"] {
      let section = SectionPlan(
        heading: "A", source: source,
        additions: [Field(label: "name", kind: .text)], style: .cards,
        action: source == "new" ? .increment : .detail, target: 0)
      XCTAssertThrowsError(try context.compile(Proposal(title: "test", sections: [section])))
    }
  }

  func testOfflineReflowKeepsRecordsAndScope() async throws {
    let store = try Store(path: ":memory:")
    let home = try await store.apply(draft(.home, store.snapshot()))
    let id = home.collections[0].id
    let row = Entry(collection: id, values: ["Bills", "2028-02-29", "false"])
    let saved = try await store.save(row, version: home.version)
    let context = Context(saved, allowing: [id])
    let changed = try await store.apply(context.reflow(.grid))
    XCTAssertEqual(changed.current?.panels.map(\.collection), [id])
    XCTAssertEqual(changed.collections, home.collections)
    XCTAssertEqual(changed.entries, [row])
    XCTAssertEqual(changed.current?.panels.first?.layout.style, .grid)
  }

  func testConcurrentApprovalsHaveOneWinner() async throws {
    let store = try Store(path: ":memory:")
    let initial = try await store.snapshot()
    let a = try draft(.score, initial)
    let b = try draft(.travel, initial)
    async let left = try? store.apply(a)
    async let right = try? store.apply(b)
    let results = await [left, right]
    XCTAssertEqual(results.compactMap { $0 }.count, 1)
    let final = try await store.snapshot()
    XCTAssertEqual(final.history.count, 1)
    XCTAssertEqual(final.collections.count, 1)
  }
}
