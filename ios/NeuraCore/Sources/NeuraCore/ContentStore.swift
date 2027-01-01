import Foundation

/// 取得した内容の端末内保存。個人の記録は持たない。
///
/// `directory` の下に `index.json`、`terms.json`、`digests/<名前>.json`、`etags.json` を置く。
/// 名前は `index.json`、`terms.json`、配信の `YYYY-MM-DD_HH` だけを扱う。
///
/// 書き込むのは `ContentSync` だけ（`etags.json` を読んでから書き直すため）。アプリは読むだけ。
public struct ContentStore: Sendable {
    static let indexName = "index.json"
    static let termsName = "terms.json"

    private let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// 配信の名前として使える形か。パスを組み立てる前に必ず調べる。
    static func isDigestName(_ name: String) -> Bool {
        let pattern = "0000-00-00_00".utf8
        return name.utf8.count == pattern.count && zip(name.utf8, pattern).allSatisfy { byte, expected in
            expected == UInt8(ascii: "0")
                ? (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
                : byte == expected
        }
    }

    // MARK: - 読み込み

    /// 古い順。読めないファイルは飛ばす。
    public func digests() -> [Digest] {
        storedDigestNames().compactMap(digest)
    }

    /// ないときと壊れているときは空。
    public func terms() -> [Term] {
        data(Self.termsName).flatMap { try? ContentDecoder.terms($0) } ?? []
    }

    /// 保存済みで読める配信の名前。
    public func digestFiles() -> Set<String> {
        Set(storedDigestNames().filter { digest($0) != nil })
    }

    func index() -> [DigestEntry]? {
        data(Self.indexName).flatMap { try? ContentDecoder.index($0) }
    }

    /// 内容を読めないファイルの `ETag` は返さない。304 で内容がないままにならないようにする。
    public func etag(for name: String) -> String? {
        guard isReadable(name) else { return nil }
        return state().etags[name]
    }

    /// 一覧を最後に取得できた日時。
    public var lastUpdated: Date? { state().lastUpdated }

    func isReadable(_ name: String) -> Bool {
        guard let data = data(name) else { return false }
        return (try? validate(data, as: name)) != nil
    }

    // MARK: - 書き込み

    /// 内容を読み込めることを確かめてから置き換える。
    func save(_ data: Data, as name: String, etag: String?) throws {
        let url = try fileURL(name)
        try validate(data, as: name)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // 古い `ETag` を先に消す。途中で終了しても、新旧の内容と `ETag` が食い違わない
        var state = state()
        if state.etags.removeValue(forKey: name) != nil { try write(state) }
        try data.write(to: url, options: .atomic)
        guard let etag else { return }
        state.etags[name] = etag
        // 書けなくても内容は保存できている。次回に取り直すだけ
        try? write(state)
    }

    func setLastUpdated(_ date: Date) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var state = state()
        state.lastUpdated = date
        try write(state)
    }

    // MARK: - ファイル

    private struct State: Codable {
        var etags: [String: String] = [:]
        var lastUpdated: Date?
    }

    private struct InvalidContent: Error {}

    /// 要素の数だけを調べる。
    private struct Arrays: Decodable { let digests, terms, articles: [Skipped]? }
    private struct Skipped: Decodable { init(from decoder: any Decoder) {} }

    private var stateURL: URL { directory.appendingPathComponent("etags.json") }
    private var digestDirectory: URL { directory.appendingPathComponent("digests") }

    private func state() -> State {
        (try? JSONDecoder().decode(State.self, from: Data(contentsOf: stateURL))) ?? State()
    }

    private func write(_ state: State) throws {
        try JSONEncoder().encode(state).write(to: stateURL, options: .atomic)
    }

    private func fileURL(_ name: String) throws -> URL {
        if name == Self.indexName || name == Self.termsName { return directory.appendingPathComponent(name) }
        guard Self.isDigestName(name) else { throw InvalidContent() }
        return digestDirectory.appendingPathComponent("\(name).json")
    }

    private func data(_ name: String) -> Data? {
        guard let url = try? fileURL(name) else { return nil }
        return try? Data(contentsOf: url)
    }

    private func validate(_ data: Data, as name: String) throws {
        switch name {
        case Self.termsName:
            try requireSomeElement(try ContentDecoder.terms(data).count, of: \.terms, in: data)
        case Self.indexName:
            try requireSomeElement(try ContentDecoder.index(data).count, of: \.digests, in: data)
        default:
            _ = try digest(data, named: name)
        }
    }

    /// 配信は、中の日付がファイル名と合うものだけ。
    private func digest(_ data: Data, named name: String) throws -> Digest {
        let digest = try ContentDecoder.digest(data)
        guard digest.date.description == name.prefix(10) else { throw InvalidContent() }
        try requireSomeElement(digest.articles.count, of: \.articles, in: data)
        return digest
    }

    /// 配列に要素があるのに1件も読めないものは、空の内容として扱わない。
    private func requireSomeElement(_ readable: Int, of array: KeyPath<Arrays, [Skipped]?>, in data: Data) throws {
        guard readable == 0 else { return }
        guard try JSONDecoder().decode(Arrays.self, from: data)[keyPath: array]?.isEmpty == true else {
            throw InvalidContent()
        }
    }

    /// 書き込み中の一時ファイルは、名前の形が合わないので含まれない。
    private func storedDigestNames() -> [String] {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: digestDirectory.path)) ?? []
        return files.filter { $0.hasSuffix(".json") }
            .map { String($0.dropLast(5)) }
            .filter(Self.isDigestName)
            .sorted()
    }

    private func digest(_ name: String) -> Digest? {
        data(name).flatMap { try? digest($0, named: name) }
    }
}
