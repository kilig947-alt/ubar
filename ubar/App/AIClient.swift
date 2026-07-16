//
//  AIClient.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

protocol AIClienting: AnyObject {
    func summarize(event: IslandEvent, settings: AppSettings) throws -> String
}

protocol AIHTTPTransporting: AnyObject {
    func data(for request: URLRequest) throws -> Data
}

final class ConfiguredAIClient: AIClienting {
    private let environment: [String: String]
    private let transport: AIHTTPTransporting

    init(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        transport: AIHTTPTransporting = URLSessionAIHTTPTransport()
    ) {
        self.environment = environment
        self.transport = transport
    }

    func summarize(event: IslandEvent, settings: AppSettings) throws -> String {
        guard settings.aiProvider.isReady else {
            throw AIClientError.providerUnavailable(settings.aiProvider.readinessDescription)
        }

        switch settings.aiProvider.provider {
        case .disabled:
            throw AIClientError.providerUnavailable(settings.aiProvider.readinessDescription)
        case .openAI, .anthropic:
            guard environment[settings.aiProvider.apiKeyName]?.isEmpty == false else {
                throw AIClientError.missingAPIKey(settings.aiProvider.apiKeyName)
            }
            if settings.aiProvider.provider == .openAI {
                return try summarizeWithOpenAI(event: event, settings: settings)
            }
            return try summarizeWithAnthropic(event: event, settings: settings)
        case .localServer, .custom:
            return try summarizeWithOpenAICompatibleChat(event: event, settings: settings)
        }
    }

    private func summarizeWithOpenAI(event: IslandEvent, settings: AppSettings) throws -> String {
        let endpoint = settings.aiProvider.endpointURL ?? URL(string: "https://api.openai.com/v1/responses")!
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(try apiKey(for: settings))", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": settings.aiProvider.modelName,
            "instructions": "Summarize this UBar event in one concise operational sentence. Preserve concrete names, sender, source, and action needed.",
            "input": prompt(for: event)
        ])

        let data = try transport.data(for: request)
        return try parseAIText(data)
    }

    private func summarizeWithOpenAICompatibleChat(event: IslandEvent, settings: AppSettings) throws -> String {
        let endpoint = chatCompletionsEndpoint(from: try requiredEndpoint(settings.aiProvider.endpointURL))
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !settings.aiProvider.apiKeyName.isEmpty, let key = environment[settings.aiProvider.apiKeyName], !key.isEmpty {
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": settings.aiProvider.modelName,
            "messages": [
                [
                    "role": "system",
                    "content": "Summarize UBar events in one concise operational sentence."
                ],
                [
                    "role": "user",
                    "content": prompt(for: event)
                ]
            ],
            "stream": false
        ])

        let data = try transport.data(for: request)
        return try parseAIText(data)
    }

    private func summarizeWithAnthropic(event: IslandEvent, settings: AppSettings) throws -> String {
        let endpoint = settings.aiProvider.endpointURL ?? URL(string: "https://api.anthropic.com/v1/messages")!
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(try apiKey(for: settings), forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": settings.aiProvider.modelName,
            "max_tokens": 160,
            "system": "Summarize UBar events in one concise operational sentence.",
            "messages": [
                [
                    "role": "user",
                    "content": prompt(for: event)
                ]
            ]
        ])

        let data = try transport.data(for: request)
        return try parseAIText(data)
    }

    private func prompt(for event: IslandEvent) -> String {
        """
        Source: \(event.source.displayName)
        Kind: \(event.kind.rawValue)
        Title: \(event.title)
        Summary: \(event.summary)
        Priority: \(event.priority.displayName)
        URL: \(event.resourceURL?.absoluteString ?? "none")
        """
    }

    private func apiKey(for settings: AppSettings) throws -> String {
        guard let key = environment[settings.aiProvider.apiKeyName], !key.isEmpty else {
            throw AIClientError.missingAPIKey(settings.aiProvider.apiKeyName)
        }

        return key
    }

    private func requiredEndpoint(_ endpoint: URL?) throws -> URL {
        guard let endpoint else {
            throw AIClientError.providerUnavailable("Endpoint and model required")
        }

        return endpoint
    }

    private func chatCompletionsEndpoint(from endpoint: URL) -> URL {
        let path = endpoint.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard path.isEmpty else {
            return endpoint
        }

        return endpoint
            .appending(path: "v1", directoryHint: .isDirectory)
            .appending(path: "chat", directoryHint: .isDirectory)
            .appending(path: "completions")
    }

    private func parseAIText(_ data: Data) throws -> String {
        let object = try JSONSerialization.jsonObject(with: data)
        guard let json = object as? [String: Any] else {
            throw AIClientError.invalidResponse
        }

        if let outputText = json["output_text"] as? String, !outputText.isEmpty {
            return outputText
        }

        if let choices = json["choices"] as? [[String: Any]],
           let message = choices.first?["message"] as? [String: Any],
           let content = message["content"] as? String,
           !content.isEmpty {
            return content
        }

        if let output = json["output"] as? [[String: Any]] {
            for item in output {
                guard let content = item["content"] as? [[String: Any]] else {
                    continue
                }

                for part in content {
                    if let text = part["text"] as? String, !text.isEmpty {
                        return text
                    }
                }
            }
        }

        if let content = json["content"] as? [[String: Any]] {
            for part in content {
                if let text = part["text"] as? String, !text.isEmpty {
                    return text
                }
            }
        }

        throw AIClientError.invalidResponse
    }
}

final class URLSessionAIHTTPTransport: AIHTTPTransporting {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func data(for request: URLRequest) throws -> Data {
        let semaphore = DispatchSemaphore(value: 0)
        var result: Result<Data, Error> = .success(Data())

        let task = session.dataTask(with: request) { data, response, error in
            defer { semaphore.signal() }

            if let error {
                result = .failure(error)
                return
            }

            if let http = response as? HTTPURLResponse, !(200 ..< 300).contains(http.statusCode) {
                result = .failure(AIClientError.httpStatus(http.statusCode))
                return
            }

            result = .success(data ?? Data())
        }
        task.resume()
        semaphore.wait()

        return try result.get()
    }
}

enum AIClientError: LocalizedError, Equatable {
    case providerUnavailable(String)
    case missingAPIKey(String)
    case httpStatus(Int)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .providerUnavailable(let reason):
            "AI provider unavailable: \(reason)."
        case .missingAPIKey(let keyName):
            "Missing AI API key in \(keyName)."
        case .httpStatus(let statusCode):
            "AI provider returned HTTP \(statusCode)."
        case .invalidResponse:
            "AI provider response did not include summary text."
        }
    }
}
