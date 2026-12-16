import Composer
import SwiftUI

@main
struct AnythingApp: App {
  @StateObject private var app = Workspace()
  var body: some Scene {
    WindowGroup {
      Root().environmentObject(app).task { await app.open() }
    }
  }
}

@MainActor
final class Workspace: ObservableObject {
  @Published var state: Snapshot?
  @Published var failure: String?
  private var store: Store?

  func open() async {
    guard state == nil else { return }
    do {
      var folder = URL.applicationSupportDirectory.appending(
        path: "Anything", directoryHint: .isDirectory)
      try FileManager.default.createDirectory(
        at: folder, withIntermediateDirectories: true,
        attributes: [.protectionKey: FileProtectionType.complete])
      var attributes = URLResourceValues()
      attributes.isExcludedFromBackup = true
      try folder.setResourceValues(attributes)
      let database = try Store(path: folder.appending(path: "workspace.sqlite").path)
      store = database
      state = try await database.snapshot()
    } catch { failure = Issue.storage.rawValue }
  }

  func write(_ operation: (Store) async throws -> Snapshot) async throws {
    guard let store else { throw Issue.storage }
    do { state = try await operation(store) } catch {
      state = try await store.snapshot()
      throw error
    }
  }
}

struct Root: View {
  @EnvironmentObject var app: Workspace
  @State private var showing = false
  @State private var selection: Entry?
  @Environment(\.scenePhase) var phase
  var body: some View {
    ZStack(alignment: .bottomTrailing) {
      Color(uiColor: .systemGroupedBackground).ignoresSafeArea()
      if let state = app.state {
        if state.current != nil {
          CanvasView(state: state, edit: { selection = $0 }) { entry in
            Task {
              do { try await app.write { try await $0.save(entry, version: state.version) } } catch
              { app.failure = error.localizedDescription }
            }
          }
        } else {
          VStack(alignment: .leading, spacing: 20) {
            Text("Anything").font(.system(.largeTitle, design: .serif))
            Text("What would make today easier?").font(.title2)
            Text("Describe a screen or try an offline example. Your records stay on this iPhone.")
              .foregroundStyle(.secondary)
            Button("Create my first screen") { showing = true }.buttonStyle(.borderedProminent)
          }.padding(32).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      } else if let failure = app.failure {
        ContentUnavailableView(
          "Storage unavailable", systemImage: "lock", description: Text(failure))
      } else {
        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
      }
      Button {
        showing = true
      } label: {
        Image(systemName: "sparkles").font(.title2).frame(width: 58, height: 58)
          .background(.regularMaterial, in: Circle()).shadow(color: .black.opacity(0.13), radius: 9)
      }.accessibilityLabel("Change app or open Settings").padding(22)
    }
    .sheet(isPresented: $showing) {
      if let state = app.state {
        Editor(state: state)
      } else {
        Button("Retry opening data") {
          showing = false
          Task { await app.open() }
        }
      }
    }
    .sheet(item: $selection) { row in
      if let state = app.state, let spec = state.schema(row.collection) {
        EntryForm(state: state, spec: spec, row: spec.padded(row))
      }
    }
    .alert(
      "Unable to save",
      isPresented: Binding(
        get: { app.failure != nil && app.state != nil },
        set: { if !$0 { app.failure = nil } })
    ) {
      Button("OK") {}
    } message: {
      Text(app.failure ?? "")
    }
    .privacySensitive()
    .overlay { if phase != .active { Color(uiColor: .systemBackground).ignoresSafeArea() } }
  }
}

struct CanvasView: View {
  let state: Snapshot
  let edit: (Entry) -> Void
  let quick: (Entry) -> Void
  @Environment(\.dynamicTypeSize) private var size
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        Text(Date.now, format: .dateTime.weekday(.wide).month().day())
          .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
        Text(verbatim: state.current?.title ?? "").font(.system(.largeTitle, design: .serif))
        ForEach(state.current?.panels ?? [], id: \.collection) { panel in
          if let spec = state.schema(panel.collection) {
            section(spec, panel.layout)
          }
        }
      }.padding(22).padding(.bottom, 85)
    }
  }
  @ViewBuilder func section(_ spec: CollectionSpec, _ layout: SectionPlan) -> some View {
    let rows = state.rows(spec.id)
    let add = Entry(collection: spec.id, values: Array(repeating: "", count: spec.fields.count))
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(verbatim: layout.heading).font(.title3.weight(.semibold))
        Spacer()
        Button {
          edit(add)
        } label: {
          Image(systemName: "plus.circle.fill").font(.title2).frame(width: 44, height: 44)
        }.accessibilityLabel("Add to " + layout.heading)
      }
      if rows.isEmpty {
        Button {
          edit(add)
        } label: {
          VStack(alignment: .leading, spacing: 6) {
            Label("Add first entry", systemImage: "plus")
            Text(verbatim: spec.fields.map(\.label).joined(separator: " · ")).font(.footnote)
              .foregroundStyle(.secondary)
          }.frame(maxWidth: .infinity, alignment: .leading).padding()
            .background(.background, in: RoundedRectangle(cornerRadius: 18))
        }
      } else {
        let columns = layout.style == .grid && !size.isAccessibilitySize ? 2 : 1
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: columns)) {
          ForEach(rows) { raw in
            let row = spec.padded(raw)
            HStack {
              Button {
                edit(row)
              } label: {
                VStack(alignment: .leading, spacing: 6) {
                  Text(verbatim: row.values.first.flatMap { $0.isEmpty ? nil : $0 } ?? "Untitled")
                    .font(layout.style == .cards ? .system(.title2, design: .serif) : .headline)
                  ForEach(1..<spec.fields.count, id: \.self) { i in
                    if !row.values[i].isEmpty {
                      Text(verbatim: spec.fields[i].label + " · " + row.values[i])
                        .font(.subheadline).foregroundStyle(.secondary)
                    }
                  }
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
              }.buttonStyle(.plain)
              if layout.action != .detail, row.values.indices.contains(layout.target) {
                let increment = layout.action == .increment
                Button {
                  if let updated = try? spec.perform(layout, on: row) {
                    quick(updated)
                  } else {
                    edit(row)
                  }
                } label: {
                  Image(
                    systemName: increment
                      ? "plus.circle"
                      : (row.values[layout.target] == "true" ? "checkmark.circle.fill" : "circle")
                  )
                  .font(.title2).frame(width: 44, height: 44)
                }.accessibilityLabel(increment ? "Add one" : "Toggle")
              }
            }.padding(layout.style == .cards ? 22 : 12)
              .background(.background, in: RoundedRectangle(cornerRadius: 18))
          }
        }
      }
    }
  }
}

struct EntryForm: View {
  let state: Snapshot
  let spec: CollectionSpec
  @State var row: Entry
  @EnvironmentObject var app: Workspace
  @Environment(\.dismiss) var dismiss
  @State private var message = ""
  var body: some View {
    NavigationStack {
      Form {
        ForEach(spec.fields.indices, id: \.self) { i in
          let field = spec.fields[i]
          if field.kind == .toggle {
            Toggle(
              field.label,
              isOn: Binding(
                get: { row.values[i] == "true" },
                set: { row.values[i] = String($0) }))
          } else {
            VStack(alignment: .leading) {
              Text(verbatim: field.label).font(.caption).foregroundStyle(.secondary)
              TextField(
                field.kind == .date ? "YYYY-MM-DD" : field.kind.rawValue, text: $row.values[i]
              )
              .keyboardType(field.kind == .number ? .numbersAndPunctuation : .default)
            }
          }
        }
        if !message.isEmpty { Text(message).foregroundStyle(.red) }
      }.navigationTitle(spec.name).toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") {
            Task {
              do {
                try spec.validate(row)
                try await app.write { try await $0.save(row, version: state.version) }
                dismiss()
              } catch {
                message = "Check the dates and whole numbers. " + error.localizedDescription
              }
            }
          }
        }
      }
    }
  }
}
