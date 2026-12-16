import Foundation

public enum Example: String, CaseIterable {
  case home = "Our week"
  case travel = "Travel"
  case score = "Scoreboard"
  public func plan() throws -> Proposal {
    let json: String
    switch self {
    case .home:
      json = """
        {"title":"Our week","sections":[
          {"heading":"Household","source":"new","style":"list","action":"check","target":2,
           "additions":[{"label":"Task","kind":"text"},{"label":"Due","kind":"date"},{"label":"Done","kind":"toggle"}]},
          {"heading":"Date ideas","source":"new","style":"cards","action":"detail","target":0,
           "additions":[{"label":"Activity","kind":"text"},{"label":"Place","kind":"text"}]}]}
        """
    case .travel:
      json = """
        {"title":"Travel","sections":[
          {"heading":"Flights","source":"new","style":"cards","action":"detail","target":0,
           "additions":[{"label":"Route","kind":"text"},{"label":"Departure","kind":"date"},{"label":"Booking","kind":"text"}]}]}
        """
    case .score:
      json = """
        {"title":"Game night","sections":[
          {"heading":"Players","source":"new","style":"grid","action":"increment","target":1,
           "additions":[{"label":"Name","kind":"text"},{"label":"Points","kind":"number"}]}]}
        """
    }
    return try JSONDecoder().decode(Proposal.self, from: Data(json.utf8))
  }
}

extension Context {
  // Exercise the same alias resolution used by inference without sending a request.
  public func reflow(_ style: Style) throws -> Draft {
    guard (1...6).contains(sources.count) else { throw Issue.invalid }
    let plans = sources.enumerated().map { index, spec in
      let toggle = spec.fields.firstIndex { $0.kind == .toggle }
      return SectionPlan(
        heading: spec.name, source: "c\(index)", additions: [],
        style: style, action: toggle == nil ? .detail : .check, target: toggle ?? 0)
    }
    return try compile(Proposal(title: style.rawValue.capitalized, sections: plans))
  }
}
