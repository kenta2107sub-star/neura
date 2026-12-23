import Foundation
import Testing
@testable import NeuraCore

// MARK: - 保存

@Test func savesAndReadsBackEveryKindOfFile() throws {
    try withStore { store, directory in
        try store.save(digestData("2026-12-22"), as: "2026-12-22_19", etag: "a")
        try store.save(digestData("2026-12-23"), as: "2026-12-23_19", etag: nil)
        try store.save(indexData(["2026-12-23_19"]), as: "index.json", etag: "i")
        try store.save(termsData(["RAG"]), as: "terms.json", etag: "t")

        #expect(store.digests().map(\.date.description) == ["2026-12-22", "2026-12-23"])
        #expect(store.terms().map(\.name) == ["RAG"])
        #expect(store.digestFiles() == ["2026-12-22_19", "2026-12-23_19"])
        #expect(store.etag(for: "2026-12-22_19") == "a")
        #expect(store.etag(for: "2026-12-23_19") == nil)
        #expect(store.etag(for: "index.json") == "i")
        #expect(store.etag(for: "terms.json") == "t")
        #expect(try contents(directory) == ["digests", "etags.json", "index.json", "terms.json"])
        #expect(try contents(directory.appendingPathComponent("digests"))
            == ["2026-12-22_19.json", "2026-12-23_19.json"])
        // 別の値からも同じ内容が読める
        #expect(ContentStore(directory: directory).etag(for: "2026-12-22_19") == "a")
    }
}

@Test func emptyStoreReadsNothing() throws {
    try withStore { store, _ in
        #expect(store.digests() == [])
        #expect(store.terms() == [])
        #expect(store.digestFiles() == [])
        #expect(store.etag(for: "index.json") == nil)
        #expect(store.lastUpdated == nil)
    }
}

@Test(arguments: [
    "../x", "x", "", "2026-12-23_19.json", "2026-12-23", "2026-12-23_1", "2026-12-23_190", "../../2026-12-23_19",
    "2026/12/23_19", "２０２６-12-23_19", "etags.json", "Index.json",
])
func saveRejectsOtherNames(name: String) throws {
    try withStore { store, directory in
        #expect(throws: (any Error).self) { try store.save(digestData("2026-12-23"), as: name, etag: "a") }
        #expect(store.etag(for: name) == nil)
        #expect(!FileManager.default.fileExists(atPath: directory.path))
    }
}

@Test func saveRejectsContentThatCannotBeRead() throws {
    try withStore { store, _ in
        try store.save(digestData("2026-12-23"), as: "2026-12-23_19", etag: "old")
        try store.save(termsData(["RAG"]), as: "terms.json", etag: "t")
        for (data, name) in [
            (Data("{".utf8), "2026-12-23_19"),
            // 中の日付がファイル名と違う
            (digestData("2026-12-22"), "2026-12-23_19"),
            (Data(#"{"schema_version":2,"terms":[]}"#.utf8), "terms.json"),
            (Data("[]".utf8), "index.json"),
        ] {
            #expect(throws: (any Error).self) { try store.save(data, as: name, etag: "new") }
        }
        #expect(store.digests().map(\.date.description) == ["2026-12-23"])
        #expect(store.terms().map(\.name) == ["RAG"])
        #expect(store.etag(for: "2026-12-23_19") == "old")
        #expect(store.etag(for: "terms.json") == "t")
    }
}

@Test func contentWithNoReadableElementDoesNotReplaceGoodContent() throws {
    try withStore { store, _ in
        try store.save(digestData("2026-12-23"), as: "2026-12-23_19", etag: "d")
        try store.save(indexData(["2026-12-23_19"]), as: "index.json", etag: "i")
        try store.save(termsData(["RAG"]), as: "terms.json", etag: "t")
        for (json, name) in [
            (#"{"date":"2026-12-23","time":"19:00","articles":[{"url":5},null]}"#, "2026-12-23_19"),
            (#"{"digests":[{"file":1}]}"#, "index.json"),
            (#"{"schema_version":1,"terms":[{"id":1},"x"]}"#, "terms.json"),
        ] {
            #expect(throws: (any Error).self) { try store.save(Data(json.utf8), as: name, etag: "new") }
        }
        #expect(store.etag(for: "2026-12-23_19") == "d")
        #expect(store.etag(for: "index.json") == "i")
        #expect(store.terms().map(\.name) == ["RAG"])
    }
}

@Test func reallyEmptyArraysAreValid() throws {
    try withStore { store, _ in
        try store.save(digestData("2026-12-23"), as: "2026-12-23_19", etag: nil)
        try store.save(indexData([]), as: "index.json", etag: nil)
        try store.save(termsData([]), as: "terms.json", etag: nil)
        #expect(store.digestFiles() == ["2026-12-23_19"])
    }
}

@Test func brokenFilesAreNotCachedAndSendNoETag() throws {
    try withStore { store, directory in
        try store.save(digestData("2026-12-22"), as: "2026-12-22_19", etag: "a")
        try store.save(digestData("2026-12-23"), as: "2026-12-23_19", etag: "b")
        try store.save(termsData(["RAG"]), as: "terms.json", etag: "t")
        try Data("{".utf8).write(to: directory.appendingPathComponent("digests/2026-12-23_19.json"))
        try Data("{".utf8).write(to: directory.appendingPathComponent("terms.json"))

        #expect(store.digests().map(\.date.description) == ["2026-12-22"])
        #expect(store.digestFiles() == ["2026-12-22_19"])
        #expect(store.terms() == [])
        #expect(store.etag(for: "2026-12-23_19") == nil)
        #expect(store.etag(for: "terms.json") == nil)

        try FileManager.default.removeItem(at: directory.appendingPathComponent("digests/2026-12-22_19.json"))
        #expect(store.etag(for: "2026-12-22_19") == nil)
    }
}

@Test func brokenETagFileOnlyLosesTheETags() throws {
    try withStore { store, directory in
        try store.save(digestData("2026-12-23"), as: "2026-12-23_19", etag: "a")
        try Data("{".utf8).write(to: directory.appendingPathComponent("etags.json"))
        #expect(store.etag(for: "2026-12-23_19") == nil)
        #expect(store.digestFiles() == ["2026-12-23_19"])
        try store.save(digestData("2026-12-23"), as: "2026-12-23_19", etag: "b")
        #expect(store.etag(for: "2026-12-23_19") == "b")
    }
}

@Test func deletedDirectoryIsCreatedAgain() throws {
    try withStore { store, directory in
        try store.save(digestData("2026-12-23"), as: "2026-12-23_19", etag: "a")
        try FileManager.default.removeItem(at: directory)
        #expect(store.digests() == [])
        #expect(store.etag(for: "2026-12-23_19") == nil)
        try store.save(digestData("2026-12-23"), as: "2026-12-23_19", etag: "b")
        #expect(store.digestFiles() == ["2026-12-23_19"])
        #expect(store.etag(for: "2026-12-23_19") == "b")
    }
}

@Test func atomicWriteNeverLeavesPartialFile() throws {
    try withStore { store, directory in
        try store.save(digestData("2026-12-23"), as: "2026-12-23_19", etag: "a")
        let digests = directory.appendingPathComponent("digests")
        // 書き込みの途中で終了したときに残りうるファイル。中身が完全でも読まない
        for name in ["2026-12-22_19.json.tmp", ".dat.nosync1234.abc", "2026-12-21_19.json~"] {
            try digestData("2026-12-22").write(to: digests.appendingPathComponent(name))
        }
        #expect(store.digests().map(\.date.description) == ["2026-12-23"])
        #expect(store.digestFiles() == ["2026-12-23_19"])
        // 上書きの後に、一時ファイルは残らない
        let before = try contents(digests)
        try store.save(digestData("2026-12-23"), as: "2026-12-23_19", etag: "b")
        #expect(try contents(digests) == before)
    }
}

private func contents(_ directory: URL) throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
}

@Test func acceptsEveryRealFile() throws {
    try withStore { store, _ in
        let files = try realDataFiles(prefix: "2")
        for file in files {
            try store.save(Data(contentsOf: file), as: file.deletingPathExtension().lastPathComponent, etag: nil)
        }
        try store.save(
            Data(contentsOf: dataDirectory.appendingPathComponent("index.json")), as: "index.json", etag: nil)
        #expect(store.digestFiles().count == files.count)
    }
}
