/// 用語の分野。並びは、一覧に分野を出す順。
public enum TermField: String, CaseIterable, Sendable {
    case basics = "AIの基礎", data = "RAG・データ", agents = "エージェント・開発ツール"
    case design = "設計・開発手法", materials = "製造・材料", robotics = "ロボット・現場"

    /// 知らない分野は `.basics`（設計書 8-8）。
    public init(field: String) {
        self = TermField(rawValue: field) ?? .basics
    }
}
