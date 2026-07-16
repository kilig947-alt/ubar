//
//  AIClientTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct AIClientTests {
    @Test
    func configuredClientRequiresReadyProvider() {
        let client = ConfiguredAIClient(environment: [:])
        let event = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Clipboard",
            summary: "hello"
        )

        #expect(throws: AIClientError.self) {
            try client.summarize(event: event, settings: AppSettings(watchedFolders: []))
        }
    }

    @Test
    func configuredClientRequiresCloudAPIKeyValue() {
        let client = ConfiguredAIClient(environment: [:])
        let event = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Clipboard",
            summary: "hello"
        )
        let settings = AppSettings(
            aiProvider: AIProviderConfiguration(
                provider: .openAI,
                modelName: "gpt-4.1-mini",
                apiKeyName: "OPENAI_API_KEY",
                isEnabled: true
            ),
            watchedFolders: []
        )

        #expect(throws: AIClientError.self) {
            try client.summarize(event: event, settings: settings)
        }
    }

    @Test
    func configuredClientCallsOpenAIResponsesEndpoint() throws {
        let transport = RecordingAITransport(response: #"{"output_text":"Check production approval."}"#)
        let client = ConfiguredAIClient(
            environment: ["OPENAI_API_KEY": "secret"],
            transport: transport
        )
        let event = IslandEvent(
            source: .mail,
            kind: .mail,
            title: "Production review",
            summary: "Needs approval"
        )
        let settings = AppSettings(
            aiProvider: AIProviderConfiguration(
                provider: .openAI,
                modelName: "gpt-4.1-mini",
                apiKeyName: "OPENAI_API_KEY",
                isEnabled: true
            ),
            watchedFolders: []
        )

        let summary = try client.summarize(event: event, settings: settings)

        let request = try #require(transport.requests.first)
        let body = try request.jsonBody()
        #expect(summary == "Check production approval.")
        #expect(request.url?.absoluteString == "https://api.openai.com/v1/responses")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer secret")
        #expect(body["model"] as? String == "gpt-4.1-mini")
        #expect((body["input"] as? String)?.contains("Production review") == true)
    }

    @Test
    func configuredClientCallsOpenAICompatibleLocalEndpoint() throws {
        let transport = RecordingAITransport(response: #"{"choices":[{"message":{"content":"Local summary."}}]}"#)
        let client = ConfiguredAIClient(transport: transport)
        let event = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Clipboard",
            summary: "hello"
        )
        let settings = AppSettings(
            aiProvider: AIProviderConfiguration(
                provider: .localServer,
                modelName: "llama",
                endpointURL: URL(string: "http://localhost:11434"),
                isEnabled: true
            ),
            watchedFolders: []
        )

        let summary = try client.summarize(event: event, settings: settings)

        let request = try #require(transport.requests.first)
        let body = try request.jsonBody()
        #expect(summary == "Local summary.")
        #expect(request.url?.absoluteString == "http://localhost:11434/v1/chat/completions")
        #expect(body["model"] as? String == "llama")
    }

    @Test
    func configuredClientCallsAnthropicMessagesEndpoint() throws {
        let transport = RecordingAITransport(response: #"{"content":[{"type":"text","text":"Anthropic summary."}]}"#)
        let client = ConfiguredAIClient(
            environment: ["ANTHROPIC_API_KEY": "secret"],
            transport: transport
        )
        let event = IslandEvent(
            source: .github,
            kind: .github,
            title: "Pull request review",
            summary: "fguby/BooBar · review_requested"
        )
        let settings = AppSettings(
            aiProvider: AIProviderConfiguration(
                provider: .anthropic,
                modelName: "claude-3-5-sonnet-latest",
                apiKeyName: "ANTHROPIC_API_KEY",
                isEnabled: true
            ),
            watchedFolders: []
        )

        let summary = try client.summarize(event: event, settings: settings)

        let request = try #require(transport.requests.first)
        let body = try request.jsonBody()
        #expect(summary == "Anthropic summary.")
        #expect(request.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(request.value(forHTTPHeaderField: "x-api-key") == "secret")
        #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
        #expect(body["model"] as? String == "claude-3-5-sonnet-latest")
        #expect(body["max_tokens"] as? Int == 160)
    }
}

private final class RecordingAITransport: AIHTTPTransporting {
    var requests: [URLRequest] = []
    let response: String

    init(response: String) {
        self.response = response
    }

    func data(for request: URLRequest) throws -> Data {
        requests.append(request)
        return Data(response.utf8)
    }
}

private extension URLRequest {
    func jsonBody() throws -> [String: Any] {
        let data = try #require(httpBody)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }
}
