import NeuraCore
import Testing

@Test func fieldsKeepTheDisplayOrder() {
    #expect(TermField.allCases.map(\.rawValue) == [
        "AIの基礎", "RAG・データ", "エージェント・開発ツール", "設計・開発手法", "製造・材料", "ロボット・現場",
    ])
    for field in TermField.allCases { #expect(TermField(field: field.rawValue) == field) }
}

@Test(arguments: ["分野", ""])
func unknownFieldsAreBasics(field: String) {
    #expect(TermField(field: field) == .basics)
}
