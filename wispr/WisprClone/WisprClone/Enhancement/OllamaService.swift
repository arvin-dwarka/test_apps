import Foundation

/// HTTP client for Ollama's OpenAI-compatible API.
/// Handles health checks, model listing, and chat completions for text enhancement.
actor OllamaService {
    private let session = URLSession.shared

    // MARK: - Health Check

    /// Check if Ollama is running and reachable
    func isHealthy(settings: AppSettings) async -> Bool {
        guard let url = URL(string: settings.ollamaURL + Constants.ollamaHealthPath) else { return false }
        do {
            let (_, response) = try await session.data(from: url)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }

    // MARK: - Model Listing

    /// Fetch list of locally available Ollama models
    func fetchModels(settings: AppSettings) async -> [String] {
        guard let url = URL(string: settings.ollamaURL + Constants.ollamaModelsPath) else { return [] }
        do {
            let (data, _) = try await session.data(from: url)
            let response = try JSONDecoder().decode(OllamaModelsResponse.self, from: data)
            return response.models.map(\.name)
        } catch {
            print("Failed to fetch Ollama models: \(error)")
            return []
        }
    }

    // MARK: - Text Enhancement

    /// Clean up a transcription using the LLM
    func enhanceTranscription(
        text: String,
        contextPrompt: String?,
        dictionaryTerms: [(String, String)],
        settings: AppSettings
    ) async throws -> String {
        let systemPrompt = EnhancementPrompts.cleanupSystemPrompt(
            contextPrompt: contextPrompt,
            dictionaryTerms: dictionaryTerms
        )
        return try await chatCompletion(
            systemPrompt: systemPrompt,
            userMessage: text,
            settings: settings
        )
    }

    /// Apply a spoken command to selected text
    func enhanceCommand(
        command: String,
        selectedText: String,
        settings: AppSettings
    ) async throws -> String {
        let systemPrompt = EnhancementPrompts.commandSystemPrompt()
        let userMessage = EnhancementPrompts.commandUserPrompt(command: command, selectedText: selectedText)
        return try await chatCompletion(
            systemPrompt: systemPrompt,
            userMessage: userMessage,
            settings: settings
        )
    }

    // MARK: - Chat Completions API

    /// Call Ollama's OpenAI-compatible /v1/chat/completions endpoint
    private func chatCompletion(
        systemPrompt: String,
        userMessage: String,
        settings: AppSettings
    ) async throws -> String {
        guard let url = URL(string: settings.ollamaURL + Constants.ollamaCompletionsPath) else {
            throw OllamaError.invalidURL
        }

        let body = ChatCompletionRequest(
            model: settings.ollamaModel,
            messages: [
                .init(role: "system", content: systemPrompt),
                .init(role: "user", content: userMessage),
            ],
            temperature: 0.3,
            stream: false
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 10
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw OllamaError.invalidResponse
        }
        guard httpResponse.statusCode == 200 else {
            throw OllamaError.httpError(httpResponse.statusCode)
        }

        let result = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
        guard let content = result.choices.first?.message.content else {
            throw OllamaError.emptyResponse
        }

        return content.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Request/Response Models

private struct ChatCompletionRequest: Encodable {
    let model: String
    let messages: [ChatMessage]
    let temperature: Double
    let stream: Bool
}

private struct ChatMessage: Codable {
    let role: String
    let content: String
}

private struct ChatCompletionResponse: Decodable {
    let choices: [Choice]

    struct Choice: Decodable {
        let message: ChatMessage
    }
}

private struct OllamaModelsResponse: Decodable {
    let models: [OllamaModel]

    struct OllamaModel: Decodable {
        let name: String
    }
}

// MARK: - Errors

enum OllamaError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(Int)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .invalidURL: "Invalid Ollama URL"
        case .invalidResponse: "Invalid response from Ollama"
        case .httpError(let code): "Ollama HTTP error: \(code)"
        case .emptyResponse: "Empty response from Ollama"
        }
    }
}
