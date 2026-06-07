import Foundation

public enum OllamaError: LocalizedError {
    case invalidEndpoint
    case unavailable
    case httpStatus(Int)
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .invalidEndpoint: "The Ollama endpoint is invalid."
        case .unavailable: "Ollama is not running or the configured model is unavailable."
        case .httpStatus(let status): "Ollama returned HTTP \(status)."
        case .invalidResponse: "Ollama returned an invalid structured response."
        }
    }
}

public struct OllamaSummarizationProvider: SummarizationProvider {
    private let endpoint: URL
    private let model: String
    private let session: URLSession

    public init(
        endpoint: URL = URL(string: "http://localhost:11434")!,
        model: String = "gemma3:4b",
        session: URLSession = .shared
    ) {
        self.endpoint = endpoint
        self.model = model
        self.session = session
    }

    public func summarize(_ input: SummaryInput) async throws -> SummaryResult {
        let url = endpoint.appending(path: "api/chat")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 90
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "stream": false,
            "messages": [
                [
                    "role": "system",
                    "content": Self.systemPrompt
                ],
                [
                    "role": "user",
                    "content": """
                    Source: \(input.sourceName)
                    Category: \(input.category.rawValue)
                    Deterministic score: \(input.score)
                    Title: \(input.title)
                    Feed excerpt:
                    \(String(input.excerpt.prefix(4_000)))
                    """
                ]
            ],
            "options": [
                "temperature": 0.1,
                "num_predict": 350
            ],
            "format": Self.makeResponseSchema()
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw OllamaError.unavailable
        }
        guard (200..<300).contains(response.statusCode) else {
            throw OllamaError.httpStatus(response.statusCode)
        }

        let envelope = try JSONDecoder().decode(ChatEnvelope.self, from: data)
        guard let content = envelope.message.content.data(using: .utf8) else {
            throw OllamaError.invalidResponse
        }

        var result = try JSONDecoder().decode(SummaryResult.self, from: content)
        result.confidence = min(max(result.confidence, 0), 1)
        result.title = result.title.radarCollapsedWhitespace
        result.whyItMatters = String(result.whyItMatters.radarCollapsedWhitespace.prefix(220))
        result.summary = String(result.summary.radarCollapsedWhitespace.prefix(500))
        return result
    }

    private struct ChatEnvelope: Decodable {
        struct Message: Decodable {
            var content: String
        }

        var message: Message
    }

    private static let systemPrompt = """
    You are Radar, a high-precision intelligence filter for a technical founder.
    Return only data matching the supplied JSON schema.
    State facts supported by the title and excerpt. Do not invent details.
    Use no hype. Mark uncertainty through a lower confidence score.
    Keep why_it_matters under 30 words and summary under 60 words.
    If the item is weak, use low importance and the ignore action.
    """

    private static func makeResponseSchema() -> [String: Any] {
        [
            "type": "object",
            "properties": [
                "title": ["type": "string"],
                "importance": [
                    "type": "string",
                    "enum": Importance.allCases.map(\.rawValue)
                ],
                "why_it_matters": ["type": "string"],
                "action": [
                    "type": "string",
                    "enum": ActionType.allCases.map(\.rawValue)
                ],
                "summary": ["type": "string"],
                "keywords": [
                    "type": "array",
                    "items": ["type": "string"]
                ],
                "confidence": [
                    "type": "number",
                    "minimum": 0,
                    "maximum": 1
                ]
            ],
            "required": [
                "title",
                "importance",
                "why_it_matters",
                "action",
                "summary",
                "keywords",
                "confidence"
            ]
        ]
    }
}
