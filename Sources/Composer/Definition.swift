import Foundation

public enum Issue: String, Error, LocalizedError {
  case invalid = "The draft has invalid fields or unsupported behaviour."
  case stale = "The app changed. Please generate a fresh preview."
  case storage = "Could not open or save the local data. Your existing data was not reset."
  case response = "Expected a single propose_screen call with a valid draft."
  case provider = "Request failed. Check the model, connection and provider key."
  case limit = "The request or response exceeds the size limit."
  public var errorDescription: String? { rawValue }
}

public enum Kind: String, Codable, CaseIterable { case text, number, toggle, date }
public enum Style: String, Codable, CaseIterable { case list, cards, grid }
public enum Interaction: String, Codable, CaseIterable { case detail, check, increment }
public struct Field: Codable, Equatable {
  public let label: String
  public let kind: Kind
}
public struct SectionPlan: Codable, Equatable {
  public let heading: String
  public let source: String
  public let additions: [Field]
  public let style: Style
  public let action: Interaction
  public let target: Int
}
public struct Proposal: Codable, Equatable {
  public let title: String
  public let sections: [SectionPlan]
}
public struct CollectionSpec: Codable, Equatable, Identifiable {
  public let id: UUID
  public let name: String
  public var fields: [Field]
}
public struct Panel: Codable, Equatable {
  public let collection: UUID
  public let layout: SectionPlan
}
public struct Screen: Codable, Identifiable, Equatable {
  public let id: UUID
  public let title: String
  public let panels: [Panel]
}
public struct Entry: Codable, Identifiable, Equatable {
  public let id: UUID
  public let collection: UUID
  public var values: [String]
  public init(collection: UUID, values: [String], id: UUID = UUID()) {
    self.collection = collection
    self.values = values
    self.id = id
  }
}
public struct Snapshot {
  public let version: String
  public let collections: [CollectionSpec]
  public let history: [Screen]
  public let entries: [Entry]
  public var current: Screen? { history.last }
  public func schema(_ id: UUID) -> CollectionSpec? { collections.first { $0.id == id } }
  public func rows(_ id: UUID) -> [Entry] { entries.filter { $0.collection == id } }
}

// This is the only schema information the provider is allowed to see.
// Aliases and field positions are scoped to one request. Fields are append-only.
public struct Context {
  let version: String
  let sources: [CollectionSpec]
  public init(_ state: Snapshot, allowing ids: Set<UUID>) {
    version = state.version
    sources = state.collections.filter { ids.contains($0.id) }
  }
  public var aliases: [String: [String]] {
    Dictionary(
      uniqueKeysWithValues: sources.enumerated().map { i, s in
        ("c\(i)", s.fields.map { $0.kind.rawValue })
      })
  }
  public func compile(_ proposal: Proposal) throws -> Draft {
    guard valid(proposal.title), (1...6).contains(proposal.sections.count) else {
      throw Issue.invalid
    }
    var updates = [CollectionSpec]()
    var panels = [Panel]()
    for part in proposal.sections {
      guard valid(part.heading) else { throw Issue.invalid }
      var spec: CollectionSpec
      if part.source == "new" {
        spec = CollectionSpec(id: UUID(), name: part.heading, fields: [])
      } else {
        guard let i = sources.indices.first(where: { part.source == "c\($0)" }) else {
          throw Issue.invalid
        }
        spec = sources[i]
      }
      guard !updates.contains(where: { $0.id == spec.id }) else { throw Issue.invalid }
      spec.fields += part.additions
      let labels = spec.fields.map { $0.label.lowercased() }
      guard (1...12).contains(labels.count), labels.allSatisfy(valid),
        Set(labels).count == labels.count, spec.fields.indices.contains(part.target)
      else { throw Issue.invalid }
      let kind = spec.fields[part.target].kind
      switch part.action {
      case .check where kind != .toggle, .increment where kind != .number: throw Issue.invalid
      default: break
      }
      updates.append(spec)
      panels.append(Panel(collection: spec.id, layout: part))
    }
    return Draft(
      version: version, changes: updates,
      screen: Screen(id: UUID(), title: proposal.title, panels: panels))
  }
}

private func valid(_ label: String) -> Bool {
  (1...70).contains(label.count) && label == label.trimmingCharacters(in: .whitespacesAndNewlines)
    && label.rangeOfCharacter(from: .controlCharacters) == nil
}

public struct Draft {
  let version: String
  public let changes: [CollectionSpec]
  public let screen: Screen
  public func preview(over state: Snapshot) throws -> Snapshot {
    guard version == state.version else { throw Issue.stale }
    return Snapshot(
      version: version,
      collections: state.collections.filter { old in
        !changes.contains(where: { $0.id == old.id })
      } + changes, history: state.history + [screen], entries: state.entries)
  }
}

extension CollectionSpec {
  public func validate(_ entry: Entry) throws {
    guard entry.collection == id, entry.values.count == fields.count else { throw Issue.invalid }
    for (field, value) in zip(fields, entry.values) {
      guard value.utf8.count <= 4096 else { throw Issue.limit }
      if value.isEmpty { continue }
      switch field.kind {
      case .number: guard Int(value) != nil else { throw Issue.invalid }
      case .toggle: guard ["true", "false"].contains(value) else { throw Issue.invalid }
      case .date:
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: value), formatter.string(from: date) == value else {
          throw Issue.invalid
        }
      case .text: break
      }
    }
  }
  public func padded(_ entry: Entry) -> Entry {
    var result = entry
    result.values += Array(repeating: "", count: max(0, fields.count - entry.values.count))
    return result
  }
  public func perform(_ layout: SectionPlan, on entry: Entry) throws -> Entry {
    var result = padded(entry)
    try validate(result)
    let i = layout.target
    guard fields.indices.contains(i) else { throw Issue.invalid }
    switch layout.action {
    case .check where fields[i].kind == .toggle:
      result.values[i] = result.values[i] == "true" ? "false" : "true"
    case .increment where fields[i].kind == .number:
      let n = Int(result.values[i]) ?? 0
      guard n < Int.max else { throw Issue.invalid }
      result.values[i] = String(n + 1)
    default: throw Issue.invalid
    }
    return result
  }
}
