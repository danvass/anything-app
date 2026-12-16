import Composer
import Security
import SwiftUI

private enum Vault {
  static func query(_ provider: Provider) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "Anything.inference",
      kSecAttrAccount as String: provider.rawValue,
    ]
  }
  static func key(_ provider: Provider) throws -> String {
    var q = query(provider)
    q[kSecReturnData as String] = true
    var value: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &value) == errSecSuccess,
      let data = value as? Data,
      let key = String(data: data, encoding: .utf8)
    else { throw Issue.provider }
    return key
  }
  static func write(_ key: String, for provider: Provider) throws {
    var q = query(provider)
    if key.isEmpty {
      let code = SecItemDelete(q as CFDictionary)
      guard code == errSecSuccess || code == errSecItemNotFound else { throw Issue.storage }
      return
    }
    let values: [String: Any] = [
      kSecValueData as String: Data(key.utf8),
      kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
    ]
    let result = SecItemUpdate(q as CFDictionary, values as CFDictionary)
    if result == errSecItemNotFound {
      q.merge(values) { _, value in value }
      guard SecItemAdd(q as CFDictionary, nil) == errSecSuccess else { throw Issue.storage }
    } else if result != errSecSuccess {
      throw Issue.storage
    }
  }
}

struct Editor: View {
  let state: Snapshot
  @EnvironmentObject var app: Workspace
  @Environment(\.dismiss) var dismiss
  @State private var prompt = ""
  @State private var chosen = Set<UUID>()
  @State private var errorText = ""
  @State private var draft: Draft?
  @State private var request: Request?
  @State private var active: Task<Void, Never>?
  @AppStorage("provider") private var provider: Provider = .openAI
  @AppStorage("model") private var model = ""
  @State private var restore: Screen?
  private var context: Context { Context(state, allowing: chosen) }

  var body: some View {
    NavigationStack {
      Group {
        if let draft, let snapshot = try? draft.preview(over: state) {
          VStack {
            CanvasView(state: snapshot, edit: { _ in }, quick: { _ in }).disabled(true)
            Text("Read-only preview · Layout changes on this phone only").font(.caption)
            ForEach(draft.changes) { change in
              let original = state.schema(change.id)
              Text(
                original == nil
                  ? "New collection · " + change.name
                  : "Reuse " + change.name + " · Add "
                    + String(change.fields.count - (original?.fields.count ?? 0)) + " fields"
              )
              .font(.footnote)
            }
            Button("Apply screen") { apply(draft) }.buttonStyle(.borderedProminent)
            Button("Discard draft") { self.draft = nil }
          }.padding(.bottom)
        } else if let request {
          ScrollView {
            VStack(alignment: .leading, spacing: 14) {
              Text(verbatim: request.provider.rawValue).font(.caption)
              Text(
                "Check the exact body below. Your prompt will leave this phone. The key travels in the authorization header. One request may incur provider charges."
              )
              Text(verbatim: String(decoding: request.body, as: UTF8.self))
                .font(.caption.monospaced()).textSelection(.enabled)
            }.padding()
          }
          if active == nil {
            Button("Send once") { generate(request) }.buttonStyle(.borderedProminent)
          } else {
            ProgressView("Preparing preview")
          }
          Button("Cancel") { cancel() }.padding()
        } else {
          controls
        }
      }
      .onDisappear { active?.cancel() }
      .navigationTitle(
        draft != nil ? "Preview" : request != nil ? "Review request" : "Change anything"
      )
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Close") {
            cancel()
            dismiss()
          }
        }
      }
      .alert(
        "Couldn’t complete change",
        isPresented: Binding(
          get: { !errorText.isEmpty },
          set: { if !$0 { errorText = "" } })
      ) {
        Button("OK") {}
      } message: {
        Text(errorText)
      }
      .confirmationDialog(
        "Restore layout and keep all records?",
        isPresented:
          Binding(get: { restore != nil }, set: { if !$0 { restore = nil } }), presenting: restore
      ) { screen in
        Button("Restore " + screen.title) {
          Task {
            do {
              try await app.write { try await $0.restore(screen.id, version: state.version) }
              dismiss()
            } catch { errorText = error.localizedDescription }
          }
        }
      }
    }
  }

  private var controls: some View {
    Form {
      Section("Describe a new home screen") {
        TextField("Make a checklist with due dates…", text: $prompt, axis: .vertical).lineLimit(
          3...6)
        Button("Review AI request") {
          do {
            request = try Request(
              provider: provider, model: model, prompt: prompt, context: context)
          } catch { errorText = error.localizedDescription }
        }.disabled(prompt.isEmpty || model.isEmpty)
        if model.isEmpty { Text("Choose a model and save a key in Settings first.").font(.caption) }
      }
      if !state.collections.isEmpty {
        Section("Allow field types only · Up to six") {
          ForEach(state.collections) { spec in
            Toggle(
              spec.name,
              isOn: Binding(
                get: { chosen.contains(spec.id) },
                set: {
                  if $0 { chosen.insert(spec.id) } else { chosen.remove(spec.id) }
                })
            ).disabled(!chosen.contains(spec.id) && chosen.count >= 6)
          }
          ForEach(state.collections.filter { chosen.contains($0.id) }) { spec in
            let index =
              state.collections.filter { chosen.contains($0.id) }.firstIndex(of: spec) ?? 0
            Text(
              "c\(index) · " + spec.name + " · " + spec.fields.map(\.label).joined(separator: ", ")
            ).font(.caption)
          }
        }
      }
      if !chosen.isEmpty {
        Section("Rearrange selected data offline") {
          ForEach(Style.allCases, id: \.rawValue) { style in
            Button("Preview " + style.rawValue) {
              do { draft = try context.reflow(style) } catch {
                errorText = error.localizedDescription
              }
            }
          }
        }
      }
      Section("Offline examples · New collections") {
        ForEach(Example.allCases, id: \.self) { example in
          Button(example.rawValue) {
            do { draft = try context.compile(example.plan()) } catch {
              errorText = error.localizedDescription
            }
          }
        }
      }
      Section {
        NavigationLink("Settings & data") {
          SettingsView(state: state, provider: $provider, model: $model)
        }
        if state.history.count > 1 {
          Button("Undo last layout change") { restore = state.history.dropLast().last }
        }
      }
      Section("Library · Layout history") {
        ForEach(Array(state.history.reversed())) { screen in
          Button {
            restore = screen
          } label: {
            HStack {
              Text(verbatim: screen.title)
              Spacer()
              if state.current?.id == screen.id { Image(systemName: "checkmark") }
            }
          }.disabled(state.current?.id == screen.id)
        }
      }
    }
  }

  private func generate(_ request: Request) {
    active = Task { @MainActor in
      do {
        let key = try Vault.key(request.provider)
        let result = try await request.generate(using: DirectClient(), key: key)
        try Task.checkCancellation()
        draft = result
        self.request = nil
      } catch {
        if !Task.isCancelled { errorText = (error as? Issue ?? .provider).rawValue }
      }
      if !Task.isCancelled { active = nil }
    }
  }
  private func cancel() {
    active?.cancel()
    active = nil
    request = nil
  }
  private func apply(_ draft: Draft) {
    Task {
      do {
        try await app.write { try await $0.apply(draft) }
        dismiss()
      } catch { errorText = error.localizedDescription }
    }
  }
}

private struct SettingsView: View {
  let state: Snapshot
  @Binding var provider: Provider
  @Binding var model: String
  @State private var secret = ""
  @State private var status = ""
  var body: some View {
    Form {
      Section("Inference") {
        Picker("Provider", selection: $provider) {
          Text("OpenAI").tag(Provider.openAI)
          Text("Mistral").tag(Provider.mistral)
        }.onChange(of: provider) { _, _ in
          secret = ""
          status = ""
          model = ""
        }
        TextField("Model ID supporting tool calls", text: $model).textInputAutocapitalization(
          .never
        ).autocorrectionDisabled()
        SecureField("API key", text: $secret).textInputAutocapitalization(.never)
          .autocorrectionDisabled()
        Button("Save key to this iPhone") { update(secret) }.disabled(
          secret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        Button("Remove provider key", role: .destructive) { update("") }
        if !status.isEmpty { Text(status) }
      }
      Section("Data · Only on this iPhone") {
        Text("Local pilot. No sharing, sync or backup. Removing the app can erase all records.")
        ForEach(state.collections) { spec in
          NavigationLink {
            List {
              Section("Fields") {
                ForEach(spec.fields.indices, id: \.self) { i in
                  LabeledContent(spec.fields[i].label, value: spec.fields[i].kind.rawValue)
                }
              }
              Section("Records") {
                ForEach(state.rows(spec.id)) { row in
                  VStack(alignment: .leading) {
                    ForEach(row.values.indices, id: \.self) { i in
                      Text(verbatim: spec.fields[i].label + " · " + row.values[i])
                    }
                  }
                }
              }
            }.navigationTitle(spec.name)
          } label: {
            LabeledContent(spec.name, value: String(state.rows(spec.id).count))
          }
        }
      }
    }.navigationTitle("Settings & data")
  }
  private func update(_ value: String) {
    do {
      try Vault.write(value.trimmingCharacters(in: .whitespacesAndNewlines), for: provider)
      secret = ""
      status = value.isEmpty ? "Key removed" : "Key saved"
    } catch { status = "Keychain unavailable" }
  }
}
