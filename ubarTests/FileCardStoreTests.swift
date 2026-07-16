//
//  FileCardStoreTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct FileCardStoreTests {
    @Test
    func classifierSuggestsMetadataForCommonFileTypes() {
        let classifier = FileCardClassifier()

        let invoice = classifier.classify(
            sourceURL: URL(filePath: "/Users/me/Downloads/invoice-june.pdf"),
            title: "Finance document",
            summary: "Review or archive invoice-june.pdf · Downloads: 144 KB",
            fileSize: 144_000
        )
        let image = classifier.classify(
            sourceURL: URL(filePath: "/Users/me/Desktop/capture.png"),
            title: "Image ready",
            summary: "Inspect or organize capture.png · Desktop: 2 MB",
            fileSize: 2_000_000
        )
        let source = classifier.classify(
            sourceURL: URL(filePath: "/Users/me/project/App.swift"),
            title: "Code file changed",
            summary: "Review App.swift · project: 8 KB",
            fileSize: 8_192
        )

        #expect(invoice.kind == .finance)
        #expect(invoice.tags.contains("finance"))
        #expect(invoice.suggestedDestinationName == "Finance")
        #expect(image.kind == .image)
        #expect(image.suggestedDestinationName == "Images")
        #expect(source.kind == .code)
        #expect(source.suggestedDestinationName == "Code")
    }

    @Test
    func jsonStoreLoadsLegacyFileCardsWithMetadataDefaults() throws {
        let folder = try TemporaryFolder()
        let storeURL = folder.url.appending(path: "legacy-cards.json")
        let legacyJSON = """
        [
          {
            "id" : "00000000-0000-0000-0000-000000000001",
            "title" : "Quarterly report",
            "summary" : "Finance document",
            "sourceURL" : "file:///tmp/report.pdf",
            "tags" : ["finance", "pdf"],
            "createdAt" : 771120000,
            "updatedAt" : 771120000
          }
        ]
        """
        try Data(legacyJSON.utf8).write(to: storeURL)
        let store = JSONFileCardStore(fileURL: storeURL)

        let loaded = try store.load()

        let card = try #require(loaded.first)
        #expect(card.kind == .other)
        #expect(card.fileSize == nil)
        #expect(card.originalFolderName == "tmp")
        #expect(card.suggestedDestinationName == "Inbox")
    }

    @Test
    func jsonStoreFallsBackToOtherForUnknownKindValues() throws {
        let folder = try TemporaryFolder()
        let storeURL = folder.url.appending(path: "future-kind-cards.json")
        let futureJSON = """
        [
          {
            "id" : "00000000-0000-0000-0000-000000000002",
            "title" : "Quarterly report",
            "summary" : "Finance document",
            "sourceURL" : "file:///tmp/report.pdf",
            "tags" : ["finance", "pdf"],
            "kind" : "futureKind",
            "createdAt" : 771120000,
            "updatedAt" : 771120000
          }
        ]
        """
        try Data(futureJSON.utf8).write(to: storeURL)
        let store = JSONFileCardStore(fileURL: storeURL)

        let loaded = try store.load()

        let card = try #require(loaded.first)
        #expect(card.kind == .other)
    }

    @Test
    func jsonStoreRoundTripsFileCards() throws {
        let folder = try TemporaryFolder()
        let storeURL = folder.url.appending(path: "cards.json")
        let store = JSONFileCardStore(fileURL: storeURL)
        let card = FileCard(
            title: "Quarterly report",
            summary: "Finance document from Downloads",
            sourceURL: URL(filePath: "/tmp/report.pdf"),
            tags: ["finance", "pdf"]
        )

        try store.save([card])
        let loaded = try store.load()

        #expect(loaded == [card])
    }

    @Test
    func searchMatchesTitleSummaryPathAndTags() {
        let report = FileCard(
            title: "Quarterly report",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/report.pdf"),
            tags: ["finance", "pdf"],
            updatedAt: .now.addingTimeInterval(-10)
        )
        let screenshot = FileCard(
            title: "Image ready",
            summary: "Screenshot from Downloads",
            sourceURL: URL(filePath: "/tmp/capture.png"),
            tags: ["image", "png"],
            updatedAt: .now
        )

        #expect([report, screenshot].searched(by: "finance pdf").map(\.id) == [report.id])
        #expect([report, screenshot].searched(by: "capture").map(\.id) == [screenshot.id])
        #expect([report, screenshot].searched(by: "").map(\.id) == [screenshot.id, report.id])
    }

    @Test
    func searchExpandsNaturalLanguageAliases() {
        let report = FileCard(
            title: "Invoice PDF",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/invoice.pdf"),
            tags: ["pdf", "finance"]
        )
        let screenshot = FileCard(
            title: "Screen Capture",
            summary: "Image from Downloads",
            sourceURL: URL(filePath: "/tmp/capture.png"),
            tags: ["png", "image"]
        )

        #expect([report, screenshot].searched(by: "show my bills").map(\.id) == [report.id])
        #expect([report, screenshot].searched(by: "find screenshots").map(\.id) == [screenshot.id])
    }

    @Test
    func rankedSearchPrefersExactTitleThenRecentMatches() {
        let olderExact = FileCard(
            title: "Invoice June",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/invoice-june.pdf"),
            tags: ["finance", "pdf"],
            kind: .finance,
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        let recentSummary = FileCard(
            title: "Report",
            summary: "Invoice export",
            sourceURL: URL(filePath: "/tmp/report.pdf"),
            tags: ["finance", "pdf"],
            kind: .finance,
            updatedAt: Date(timeIntervalSince1970: 200)
        )
        let unrelated = FileCard(
            title: "Screenshot",
            summary: "Image",
            sourceURL: URL(filePath: "/tmp/capture.png"),
            tags: ["image", "png"],
            kind: .image,
            updatedAt: Date(timeIntervalSince1970: 300)
        )

        #expect([recentSummary, unrelated, olderExact].searched(by: "invoice").map(\.id) == [olderExact.id, recentSummary.id])
    }

    @Test
    func rankedSearchUsesDeterministicTieBreakersAfterTimestamp() {
        let updatedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let alphaLaterPath = FileCard(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!,
            title: "Alpha",
            summary: "Receipt archive",
            sourceURL: URL(filePath: "/tmp/zeta.txt"),
            updatedAt: updatedAt
        )
        let alphaEarlierPathLaterID = FileCard(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
            title: "Alpha",
            summary: "Receipt archive",
            sourceURL: URL(filePath: "/tmp/alpha.txt"),
            updatedAt: updatedAt
        )
        let alphaEarlierPathEarlierID = FileCard(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            title: "Alpha",
            summary: "Receipt archive",
            sourceURL: URL(filePath: "/tmp/alpha.txt"),
            updatedAt: updatedAt
        )
        let beta = FileCard(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!,
            title: "Beta",
            summary: "Receipt archive",
            sourceURL: URL(filePath: "/tmp/beta.txt"),
            updatedAt: updatedAt
        )

        let result = [beta, alphaLaterPath, alphaEarlierPathLaterID, alphaEarlierPathEarlierID].searched(by: "receipt")

        #expect(result.map(\.id) == [
            alphaEarlierPathEarlierID.id,
            alphaEarlierPathLaterID.id,
            alphaLaterPath.id,
            beta.id
        ])
    }

    @Test
    func rankedSearchRewardsMatchedMetadataFieldsBeforeSummaryMatches() {
        let updatedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let summaryMatch = FileCard(
            title: "Archive note",
            summary: "Downloads cleanup",
            sourceURL: URL(filePath: "/tmp/note.txt"),
            updatedAt: updatedAt
        )
        let destinationMatch = FileCard(
            title: "Receipt",
            summary: "Finance card",
            sourceURL: URL(filePath: "/tmp/receipt.txt"),
            suggestedDestinationName: "Downloads",
            updatedAt: updatedAt
        )
        let folderMatch = FileCard(
            title: "Receipt",
            summary: "Finance card",
            sourceURL: URL(filePath: "/Users/me/Downloads/receipt.txt"),
            originalFolderName: "Downloads",
            suggestedDestinationName: "Finance",
            updatedAt: updatedAt
        )
        let filenameMatch = FileCard(
            title: "Receipt",
            summary: "Finance card",
            sourceURL: URL(filePath: "/tmp/downloads-report.txt"),
            suggestedDestinationName: "Finance",
            updatedAt: updatedAt
        )

        let result = [summaryMatch, destinationMatch, folderMatch, filenameMatch].searched(by: "downloads")

        #expect(result.map(\.id) == [
            filenameMatch.id,
            folderMatch.id,
            destinationMatch.id,
            summaryMatch.id
        ])
    }

    @Test
    func rankedSearchRewardsKindDisplayNameAboveGenericPathMatches() {
        let updatedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let kindDisplayMatch = FileCard(
            title: "Receipt",
            summary: "Finance card",
            sourceURL: URL(filePath: "/tmp/receipt.pdf"),
            kind: .finance,
            updatedAt: updatedAt
        )
        let pathMatch = FileCard(
            title: "Receipt",
            summary: "Finance card",
            sourceURL: URL(filePath: "/Users/me/finance/receipt.pdf"),
            kind: .document,
            updatedAt: updatedAt
        )

        #expect([pathMatch, kindDisplayMatch].searched(by: "finance").map(\.id) == [kindDisplayMatch.id, pathMatch.id])
    }
}

private struct TemporaryFolder {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "ubar-file-card-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
