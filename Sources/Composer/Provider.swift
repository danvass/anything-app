import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public enum Provider: String, CaseIterable {
  case openAI = "https://api.openai.com/v1/chat/completions"
  case mistral = "https://api.mistral.ai/v1/chat/completions"
}
private func object(_ fields: [String: Any]) -> [String: Any] {
  [
    "type": "object", "properties": fields, "required": fields.keys.sorted(),
    "additionalProperties": false,
  ]
}
private func choice(_ values: [String]) -> [String: Any] {
  ["type": "string", "enum": values]
}
private func tool(_ sources: [String]) -> [String: Any] {
  let string = ["type": "string"]
  let field = object(["label": string, "kind": choice(Kind.allCases.map(\.rawValue))])
  let section = object([
    "heading": string, "source": choice(["new"] + sources),
    "additions": ["type": "array", "items": field],
    "style": choice(Style.allCases.map(\.rawValue)),
    "action": choice(Interaction.allCases.map(\.rawValue)), "target": ["type": "integer"],
  ])
  return [
    "type": "function",
    "function": [
      "name": "propose_screen", "description": "Stage a local screen for user review.",
      "parameters": object(["title": string, "sections": ["type": "array", "items": section]]),
    ],
  ]
}

public protocol Inference {
  func send(provider: Provider, body: Data, key: String) async throws -> Data
}

public struct Request {
  public let provider: Provider
  public let body: Data
  private let context: Context

  public init(provider: Provider, model: String, prompt: String, context: Context) throws {
    guard !model.isEmpty, model.count <= 120, !prompt.isEmpty, prompt.utf8.count <= 4000,
      context.aliases.count <= 6
    else { throw Issue.limit }
    self.provider = provider
    self.context = context
    let aliases = try JSONSerialization.data(withJSONObject: context.aliases, options: .sortedKeys)
    let instructions = """
      Only call propose_screen once. Design a local record manager with 1-6 sections.
      Existing sources with ordered field kinds: \(String(decoding: aliases, as: UTF8.self)).
      Use each existing source at most once. Preserve its fields, additions only append.
      For source new supply 1-12 fields. Labels must be unique within a source.
      Target is a zero-based field index after additions. check targets toggle, increment
      targets number, detail targets any field. Dates use YYYY-MM-DD. No external actions,
      sharing, live calendar, game engine or networking. If unsupported, explain without a tool.
      """
    let payload: [String: Any] = [
      "model": model, "tools": [tool(context.aliases.keys.sorted())],
      "messages": [
        ["role": "system", "content": instructions], ["role": "user", "content": prompt],
      ],
      "max_completion_tokens": 2500,
    ]
    var adapted = payload
    if provider == .mistral {
      adapted["max_tokens"] = adapted.removeValue(forKey: "max_completion_tokens")
    }
    body = try JSONSerialization.data(
      withJSONObject: adapted, options: [.sortedKeys, .prettyPrinted])
  }

  public func generate(using client: Inference, key: String) async throws -> Draft {
    try Task.checkCancellation()
    let data = try await client.send(provider: provider, body: body, key: key)
    try Task.checkCancellation()
    guard data.count <= 131072 else { throw Issue.limit }
    struct Reply: Decodable {
      struct Choice: Decodable {
        struct Message: Decodable {
          struct Call: Decodable {
            struct Function: Decodable {
              let name: String
              let arguments: String
            }
            let type: String
            let function: Function
          }
          let tool_calls: [Call]
        }
        let message: Message
      }
      let choices: [Choice]
    }
    guard let reply = try? JSONDecoder().decode(Reply.self, from: data), reply.choices.count == 1,
      let calls = reply.choices.first?.message.tool_calls, calls.count == 1,
      let call = calls.first, call.type == "function", call.function.name == "propose_screen",
      let plan = try? JSONDecoder().decode(Proposal.self, from: Data(call.function.arguments.utf8))
    else { throw Issue.response }
    return try context.compile(plan)
  }
}

public final class DirectClient: NSObject, Inference, URLSessionTaskDelegate {
  public func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    completionHandler(nil)
  }

  public func send(provider: Provider, body: Data, key: String) async throws -> Data {
    guard !key.isEmpty, !key.contains(where: { $0.isWhitespace || $0.isNewline }) else {
      throw Issue.provider
    }
    var request = URLRequest(url: URL(string: provider.rawValue)!, timeoutInterval: 45)
    request.httpMethod = "POST"
    request.httpBody = body
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
    let config = URLSessionConfiguration.ephemeral
    config.urlCache = nil
    config.httpCookieStorage = nil
    config.urlCredentialStorage = nil
    config.timeoutIntervalForResource = 60
    let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
    defer { session.invalidateAndCancel() }
    #if os(Linux)
      let (data, response) = try await session.data(for: request)
    #else
      let (bytes, response) = try await session.bytes(for: request)
      var data = Data()
      for try await byte in bytes {
        guard data.count < 131072 else { throw Issue.limit }
        data.append(byte)
      }
    #endif
    guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Issue.provider }
    return data
  }
}
