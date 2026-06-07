import Foundation

public enum Category: String, Codable, CaseIterable, Sendable {
    case aiModels
    case devTools
    case finance
    case cybersecurity
    case africaTech
    case rwanda
    case startups

    public var displayName: String {
        switch self {
        case .aiModels: "AI"
        case .devTools: "Developer Tools"
        case .finance: "Finance"
        case .cybersecurity: "Cybersecurity"
        case .africaTech: "Africa Tech"
        case .rwanda: "Rwanda"
        case .startups: "Startups"
        }
    }
}

public enum SourceType: String, Codable, Sendable {
    case rss
    case atom
}

public enum Importance: String, Codable, CaseIterable, Sendable {
    case low
    case medium
    case high
    case urgent

    public var rank: Int {
        switch self {
        case .low: 0
        case .medium: 1
        case .high: 2
        case .urgent: 3
        }
    }
}

public enum ActionType: String, Codable, CaseIterable, Sendable {
    case ignore
    case readLater
    case useToday
    case opportunity
    case financialWatch
    case toolUpdate
    case urgent

    public var displayName: String {
        switch self {
        case .ignore: "Ignore"
        case .readLater: "Read Later"
        case .useToday: "Use Today"
        case .opportunity: "Opportunity"
        case .financialWatch: "Financial Watch"
        case .toolUpdate: "Tool Update"
        case .urgent: "Urgent"
        }
    }
}

