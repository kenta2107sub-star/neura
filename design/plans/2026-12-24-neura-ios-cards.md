# 絵柄カードと記事の読み方 実装計画

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** アプリの見た目を、分野ごとの色と絵柄を持つカードに変え、記事の本文を章で区切って続けて読めるようにする。

**Architecture:** 本文の区切り、用語の最初の出現、数値の強調、分野の判定は `NeuraCore`（Foundation だけ）に置き、Linux でテストする。アプリ側は色、絵柄、カードの部品を `Components/Cards/` にまとめ、各画面はその部品を使う。データの形、保存、通信、復習の計算は変えない。

**Tech Stack:** Swift 5.9 / SwiftUI（iOS 17.2 SDK）、NeuraCore のテストは Swift Testing（Swift 6.2、Linux）。

**Spec:** `design/neura_ios_design.md` の 3、8-1〜8-4、8-8、9、11（2026-12-24 承認）

## Global Constraints

- iOS 17 以降、iPhone 縦向き。Xcode 15.2（Swift 5.9、iOS 17.2 SDK）と新しい Xcode の両方でビルドできる。iOS 18 以降の API は使わない。
- 外部ライブラリ、画像ファイル、外部のアイコン集は使わない。記号は SF Symbols、絵柄は図形で描く。
- `View`、`ViewModifier`、`ButtonStyle`、`App` の型には、必ず `@MainActor` を明示する。
- 今ある `accessibilityIdentifier` は名前を変えずに残す（UI テストが使う）。
- コメントは日本語で、理由だけを短く書く。1ファイル200行を超えたら分ける。
- 本文の文字は、元の題名の行と章の番号のほかは減らさない。言い換えない。
- 本文は約21万字になることがある。見えている行だけを作り、解析は画面の処理と分ける。
- 押せる場所は 44pt 以上。文字は iOS の文字サイズ設定に合わせる（`Font` の標準の種類か `@ScaledMetric` を使う）。
- 色だけで状態を区別しない。
- 公開リポジトリなので、チーム ID、識別名、API キー、個人情報、ほかのアプリ名を書かない。push しない。
- ファイルを足したら `python3 ios/tools/generate_project.py` で `project.pbxproj` を作り直し、同じコミットに入れる。

確認のコマンド（`$S` は代用品の置き場所）:

```bash
docker run --rm -v "$PWD/ios/NeuraCore:/w/ios/NeuraCore" -v "$PWD/docs:/w/docs:ro" -w /w/ios/NeuraCore swift:6.2 swift test --scratch-path /tmp/b
bash $S/check.sh . && bash $S/check.sh . --swift59
python3 ios/tools/generate_project.py --check
```

## Review Focus

1. 見出しのない長い記事（11月以前の約半分）：章の帯を出さず、段落の区切りだけで読める → Task 1
2. 「1. 手順」「2. 手順」と続く番号付きリスト：章にしない → Task 1
3. 用語名がコードやリンクの中に出る記事：コードとリンクを壊さない → Task 2、Task 5
4. 復習で「覚えた」を続けて押す：次の用語の答えが一瞬も見えず、次の用語に回答が入らない → Task 4
5. 一番大きい文字の設定と長い用語名（「グラフDB・ベクトルDB・RDB・NoSQL」）：文字が切れず、ボタンが画面に残る → Task 3、4、6

---

### Task 1: 本文を章に分ける（NeuraCore）

**Files:**
- Create: `ios/NeuraCore/Sources/NeuraCore/PlainHeadings.swift`（記号のない見出しを Markdown の見出しに直す）
- Create: `ios/NeuraCore/Sources/NeuraCore/SentenceSplitter.swift`
- Create: `ios/NeuraCore/Sources/NeuraCore/ReadingRow.swift`（章、行、進み具合）
- Test: `PlainHeadingsTests.swift`、`SentenceSplitterTests.swift`、`ReadingRowTests.swift`、`PerformanceTests.swift` に追加

**Interfaces:**
- Consumes: `MarkdownParser.parse(_:)`、`MarkdownRow.rows(of:)` の分け方（大きな部品を分ける処理は再利用し、作り直さない）
- Produces:

```swift
enum PlainHeadings {
    /// 元の題名の行を省き、記号のない見出しに `#` を付ける。コードの中は変えない。
    static func normalized(_ source: String) -> String
}
enum SentenceSplitter {
    /// 句点で分け、約 limit 字ずつにまとめる。かっこと行内コードの中では分けない。つなぐと元の文字に戻る（前後の空白を除く）。
    public static func paragraphs(_ text: String, limit: Int = 95) -> [String]
}
public struct ReadingListItem: Equatable, Sendable { let indent: Int; let number: Int?; let title: String?; let text: String }
public struct ReadingRow: Identifiable, Equatable, Sendable {
    public enum Content: Equatable, Sendable {
        case chapter(number: Int, title: String)
        case subheading(String)
        case paragraph(String)
        case list([ReadingListItem])
        case quote(String)
        case code(language: String?, text: String, copyText: String?)
        case table(header: [String], rows: [[String]])
        case divider
    }
    public let id: Int
    public let content: Content
    /// 1から始まる章の番号。章が1つ以下の本文では nil。
    public let chapter: Int?
    /// この行の始まりまでに読んだ割合。0…1。文字数で数える。
    public let progress: Double
}
public struct Reading: Equatable, Sendable {
    public let rows: [ReadingRow]
    public let chapterTitles: [String]   // 章が1つ以下なら空
    public init(body: String)
}
```

規則は設計書 8-3「本文の区切り方」の1〜8。実装で迷う点の決定:
- `#` の見出しの一番上の段が1つだけで、ほかにも見出しがあるなら、次の段を章にする。
- 記号のない見出しは、章と同じ段として扱う。「4.1 …」「4-1 …」の形だけ小見出し。
- 「1. 課題」の番号は、`PlainHeadings` が見出しと判断したときだけ外す。`#` の見出しに付いた「1. 」も外す。
- 中身のない章を次とつなげる文字は「：」。
- リストの項目の見出し（`title`）は、`**…**` で始まる2〜60字か、「3〜44字＋。＋空白＋続き」のとき。`title` には記号と句点を含めない。
- 参考の試作（Python、動作確認済み）: 作業場所の `mock/struct_.py`。Swift では、すでにある `MarkdownParser` を使い、行の書き換えだけを新しく作る。

- [ ] **Step 1: 失敗するテストを書く**。少なくとも次を、値を固定して確かめる:

```swift
// 実際の記事と同じ形。題名の行、番号付きの見出し、小見出し
let body = """
メーター読み取り、専用OCRじゃなくLLMでいい？ 比べた

TL;DR
- 精度は LLM が上。 上4桁の一致は90%

1. 課題：検針の転記を、写真で自動化したい
分電盤を記録しています。

6. 考察
6.1 LLM が優位と考えられる
場面が3つあります。
- 桁をどうみなすか
- 何台目のものか
"""
#expect(Reading(body: body).chapterTitles == ["TL;DR", "課題：検針の転記を、写真で自動化したい", "考察"])
// 「6.1 …」は .subheading("LLM が優位と考えられる")、題名の行はどの行にも出ない
// 「- 精度は LLM が上。 上4桁…」は title "精度は LLM が上"、text "上4桁の一致は90%"
```

  そのほか: 番号付きリスト（`1. a` `2. b`）は章にしない／`## A` だけの章は `A：B` につなぐ／最後の見出しに中身がなければ小見出しとして残る／最初の見出しより前の文は「はじめに」／章が1つ以下なら `chapterTitles` は空で `.chapter` を出さない／「こんな困りごとはありませんか。」や「です」で終わる行は見出しにしない／コードの中の `1. 見出し` は変えない／改行が失われた本文（120字を超える `##` の行）の文字が残る／かっこの中の句点で分けない／`progress` は0から始まり増え続ける。
- [ ] **Step 2: 実データの全記事で確かめるテストを書く**。`realDigests()` の全本文について、`Reading` の全文字（題名の行を除く）から記号・空白・数字を除いたものが、`MarkdownParser.parse` の全文字から同じものを除いたものと一致する。12月分の本文では、章が2つ以上の記事が40件以上。
- [ ] **Step 3: 時間の上限のテストを足す**（`PerformanceTests` と同じ形）。一番長い実データと、`"1. a\n\n"` を5万回、`"（"` を10万回続けた本文。
- [ ] **Step 4: 失敗を確かめる → 実装 → 全テスト成功を確かめる**
- [ ] **Step 5: コミット** `本文を章と短い段落に分ける`

### Task 2: 用語の最初の出現、数値、分野（NeuraCore）

**Files:**
- Create: `ios/NeuraCore/Sources/NeuraCore/TermField.swift`、`TextEmphasis.swift`、`TermMentions.swift`
- Modify: `TermGlossary.swift`（分野の順を `TermField` に置き換える）、`TermMatcher.swift`、`AppModel.swift`
- Test: 同名の `…Tests.swift`、`AppModelTests.swift` に追加

**Interfaces:**
- Produces:

```swift
public enum TermField: String, CaseIterable, Sendable {
    case basics = "AIの基礎", data = "RAG・データ", agents = "エージェント・開発ツール"
    case design = "設計・開発手法", materials = "製造・材料", robotics = "ロボット・現場"
    /// 知らない分野は `.basics`（設計書 8-8）。
    public init(field: String)
}
public enum TextEmphasis {
    /// 「40%」「$13」「11ポイント」「3倍」のような数値の位置。文字（Character）の番号で返す。
    public static func numberRanges(in text: String) -> [Range<Int>]
}
public struct TermMention: Equatable, Sendable { public let termID: String; public let range: Range<Int> } // Character の番号
extension TermMatcher {
    /// 行ごとの表示用の文字（Markdown の記号を除いたもの）を上から調べ、用語ごとに最初の出現だけを返す。結果の数は texts と同じ。
    /// 重なるときは長い名前を優先する。
    public func firstMentions(in texts: [String]) -> [[TermMention]]
}
extension AppModel { public var collectedCount: Int { get } }  // 「復習中」と「知っている」の用語で、用語集にあるものの数
```

- `numberRanges` の対象: `$` に続く数、または数に続く `%` `％` `倍` `ポイント`。数は半角・全角の数字、`,` `.` `〜` `~`。「13行」「2026年」は対象にしない。
- `firstMentions` の一致の決まりは `terms(in:)` と同じ（英数字は単語の区切り、略語は大文字小文字を区別、全角と半角の同一視）。範囲は元の文字の位置。

- [ ] **Step 1: 失敗するテストを書く**: `storage` と `RAG` を区別／同じ用語は最初の行だけ／「グラフRAG」と「RAG」が重なる文では「グラフRAG」だけ、次の行の「RAG」は別に見つかる／全角の `ＲＡＧ` の範囲が正しい／絵文字の後の範囲が正しい／`numberRanges("差は11ポイント、$1,300で43〜45%")` が3件で、文字を切り出すと `11ポイント` `$1,300` `43〜45%`／知らない分野は `.basics`／`collectedCount` は用語集から消えた用語を数えない／一番長い実データと60語で5秒以内。
- [ ] **Step 2: 失敗を確かめる → 実装 → 全テスト成功**
- [ ] **Step 3: コミット** `用語の最初の出現、数値の位置、分野の種類を加える`

### Task 3: 色、絵柄、カードの部品（アプリ）

**Files:**
- Create: `ios/Neura/Components/Cards/Palette.swift`、`FieldArt.swift`、`FieldArtShapes.swift`、`TermCardFrame.swift`、`MiniTermCard.swift`、`PillButtonStyle.swift`、`CategoryTile.swift`
- Modify: `AccentColor.colorset`（ダークを `#7FB0FF`）、`SectionTitle.swift`（`.title2` 太字）

**Interfaces:**
- Consumes: `TermField`、`AppModel.status(of:)`
- Produces:

```swift
struct FieldPalette { let fill, light, deep, tint, ground, title: Color; init(_ field: TermField) }
// fill/light/deep はモードで変わらない。tint、ground（背景）、title（用語名）はライトとダークで切り替わる
enum Palette { static let page, card, box, ink, onInk, navy, separator, remembered, forgotText, unsureText: Color }
struct FieldArt: View { let field: TermField }          // 368:250 の比。読み上げない。枠いっぱいに広げて切り抜く
struct UnknownArt: View { let field: TermField }         // 「？」の面
struct TermCardFrame<Content: View>: View { init(@ViewBuilder content: () -> Content) }  // 角丸26、余白10、影
struct MiniTermCard: View { let term: Term }             // AppRoute.term へのリンク。identifier は "term-<id>"
struct MiniTermCardRow: View { let terms: [Term] }       // 横に動かせる並び
struct PillButtonStyle: ButtonStyle { enum Kind { case primary, secondary, plain }; init(_ kind: Kind) }  // 高さ54以上、カプセル
struct CategoryTile: View { let category: ArticleCategory? }  // 48pt、紺の地、読み上げない
```

- 分野の色は設計書 8-8 の表の値。そのほかの色（ライト／ダーク）: page `#FFFFFF`/`#0C1020`、card `#FFFFFF`/`#1B2338`、box `#EEF0F5`/`#1B2338`、ink `#0C1020`/`#FFFFFF`、onInk `#FFFFFF`/`#0C1020`、navy `#1B2F66`/`#23396F`、補足の文字 `#5A6172`/`#AEB6CA`、remembered `#007E31`（白文字）、forgotText `#9C0069`/`#F1A5CA`、unsureText `#922E00`/`#F0AC80`。
- 絵柄の座標は、作業場所の `mock/b3.py` の `pic()` にある SVG（368×250）をそのまま `Path` に写す。6種類。
- 分類の記号（SF Symbols）: 活用事例 `briefcase`、研究 `flask`、ツール `wrench.and.screwdriver`、ニュース `newspaper`、なし `doc.text`。iOS 17 にある名前だけを使う。
- `MiniTermCard`: 復習中と「知っている」は絵柄と影、未学習は「？」と破線の枠。名前は `.footnote` 太字3行まで、下に状態の文字。読み上げは「名前、状態」（`row.label` に「未学習」「復習中」が入ること）。高さは固定せず、下限158pt（`@ScaledMetric`）。
- 絵柄と「？」は `accessibilityHidden(true)`。

- [ ] **Step 1: 部品を作る**。各ファイルに `#Preview` をライトとダークで付ける。
- [ ] **Step 2: 確かめる**: 代用品での型の確認（Swift 6.2 と 5.9）、`generate_project.py --check`。代用品にない API は、iOS 17.2 SDK の宣言どおりに代用品へ足し、足したものを報告に書く。
- [ ] **Step 3: コミット** `絵柄カードの色と部品を加える`

### Task 4: 「今日」と復習

**Files:** Modify: `Today/*.swift`、`Review/*.swift`、`Components/ContentStatusViews.swift`。Create: `Review/FlipCard.swift`、`Review/ReviewAnswerButtons.swift`

**Interfaces:** Consumes: Task 3 の部品、`ReviewSession`（変えない）

- 「今日」: `List` をやめて `ScrollView` にする。引き下げての更新、更新失敗の通知、`NoContentView` は残す。上は今日の用語の分野の `ground`、用語がないときは `.basics`。題名は標準の大きい題名のまま。カードの中は絵柄、用語名（大きさは `@ScaledMetric` 60、3行まで、縮小は0.5まで）、分野、一言の説明、`AINote`、「解説を読む」（`today-term-detail`）。ボタンはカードの外。結果の文は `model.todayResultText`。
- 復習の行は `.basics` の `fill` の面に「N語を復習」「始める」（`start-review`。label に「N語」を含める）。終わりと、まだない場合の文は今と同じ。
- 記事は `ArticleRow` をそのまま使う（見た目は Task 5）。`List` の外で使うため、区切り線は「今日」側で付ける。
- 復習: 背景は用語の分野の `ground`。上に線（`total` 本、読み上げない）と `review-progress`。表は絵柄、用語名（`review-term`）、「意味を思い出してからめくる」。ボタンは「めくる」（今の「答えを見る」を置き換える）。裏は用語名の帯、`review-short`、表、`AINote`、`review-term-detail`。
- `FlipCard`: 0→180度、0.5秒。90度を境に表と裏を切り替える。裏の部品は `isRevealed` になるまで作らない。`accessibilityReduceMotion` では回さずに切り替える。表に戻る動きは作らず、用語が変わったら `.id(term.id)` で新しいカードにする。めくった後も、`review-term` は1つだけ見つかる。
- 3つのボタンは記号（`arrow.counterclockwise`、`approximately`→なければ `questionmark`、`checkmark`）、名前、次に出る日。読み上げの名前とヒント、文字が大きいときに縦に並べる動き、読み上げの位置の移動は今のまま残す。
- 「めくる」と回答のボタンは同じ場所に出る。続けて押しても回答にならないように、めくってから0.4秒は回答を受け付けない。答えた直後の「めくる」も同じ。
- 終わりの画面: 3枚のカードの絵（読み上げない）、「今日の復習は終わりました」、次の復習、「「今日」に戻る」。

- [ ] **Step 1: UI テストを直す**: `答えを見る` を `めくる` に変え、めくる前に `review-short`、「項目」、「AIが出典をもとに作成」がないことの確認は残す。
- [ ] **Step 2: 画面を作る → 型の確認（6.2 と 5.9）→ コミット** `「今日」と復習を絵柄カードにする`

### Task 5: 記事の一覧と、続けて読む画面

**Files:** Modify: `Articles/*.swift`、`Components/{MarkdownView,CodeBox,InlineText}.swift`、`App/NeuraApp.swift`（必要な場合だけ）。Create: `Articles/ReadingView.swift`、`Articles/ReadingRowView.swift`、`Articles/ReadingProgressBar.swift`、`Articles/TermPeekSheet.swift`。`MarkdownView` が使われなくなったら消し、`QuoteBlock` などの使う部品だけ移す。

**Interfaces:** Consumes: `Reading`、`TermMatcher.firstMentions(in:)`、`TextEmphasis.numberRanges(in:)`、Task 3 の部品

- 一覧の行: `CategoryTile`、題名、要約2行、「分類、既読」。お気に入りのボタンは今のまま。絞り込みは、選んだものを `ink` の地と `onInk` の文字にする。検索欄と `List(.plain)` は残す。
- 記事の順: 分類と重要度、題名（`article-title`）、配信元と日付（ここまで紺の地に白）、要点、要約（`SentenceSplitter`）、使い方、本文、用語、元の記事。ナビゲーションバーも紺にする（`toolbarBackground`、`toolbarColorScheme(.dark)`）。
- 本文は1つの `LazyVStack`。行は `ReadingRow` ごと。行間は段落18、行の高さは `lineSpacing(8)`。章の帯は端から端まで `box` の地、番号の丸、題名（`.title3` 太字、見出しとして読み上げる）。
- リスト: `title` がある項目が1つでもあれば項目ごとに囲み、なければ全体を1つの枠にする。番号と入れ子は残す。
- 進み具合: `scrollTargetLayout()` と `scrollPosition(id:)` で一番上の行を調べ、その行の `chapter` と `progress` を出す。章がない本文と、本文に入る前では出さない。帯は `safeAreaInset(edge: .top)` に置き、出し入れで本文の位置が動かないようにする。読み上げは「7章のうち2章目、課題…」。identifier は `reading-progress`。
- 用語: 表示用の文字（`InlineText.attributed` の `characters`）に対して `firstMentions` を調べ、行内コードとリンクの中は除いてから、内部のリンク `neura-term://<id>` と下線を付ける。`OpenURLAction` で受けて `TermPeekSheet` を出す。外からの URL としては登録しない。`Term.id` は URL に使えるように符号化する。`http`、`https` 以外を開かない決まりは残す。
- `TermPeekSheet`: `.presentationDetents([.medium])`。絵柄か「？」、名前、分野、状態、一言の説明、「解説を読む」、「閉じて続きを読む」。「解説を読む」は、シートを閉じてから解説の画面へ進む。
- 計算（`Reading`、出現、数値）は `Task.detached` の中で一度だけ行い、結果を `@State` に置く。
- 本文がない記事、使い方のコピー、`open-original` は今の動きのまま。

- [ ] **Step 1: テストを足す**: `NeuraTests` に、用語のリンクが行内コードと `https` のリンクの中に付かないこと、`javascript:` が開けないこと。UI テストに、章の帯と `reading-progress`、用語を押して「閉じて続きを読む」で戻ること（見本の記事に章と用語を足す。`AppFixturesTests` も合わせる）。21万字の記事が3秒以内に開くテストは残す。
- [ ] **Step 2: 画面を作る → `check.sh . --test` と 5.9 の型の確認 → コミット** `記事を章で区切って読めるようにする`

### Task 6: 用語、設定、通信できないとき

**Files:** Modify: `Terms/*.swift`、`Settings/*.swift`、`Components/{ContentStatusViews,TableBlock}.swift`。`TermRow` は使わなくなったら消し、`TermStatusLabel` は残す。

- 用語の一覧: `ScrollView` と `LazyVGrid`（3列。`isAccessibilitySize` では1列、`xxLarge` 以上では2列）。分野の見出しは `title` の色。上に「集まったカード \(collectedCount)枚 / \(terms.count)枚」。検索中は枚数を出さない。用語がない、取得に失敗、見つからない、引き下げての更新、検索中のキーボードを閉じる動きは今のまま。
- 用語の画面: `ScrollView`。上に分野の `ground` とカード（絵柄か「？」、`term-title`、正式名称、分野、状態）。以下の順は今と同じ: 一言で、もう少し詳しく、表、使われる場面、関連する用語（`MiniTermCardRow`）、出た記事、出典、この用語を見つけた記事、復習。`LazyVStack` にはしない（UI テストが順番を確かめるため）。出た記事は最大10件なので問題ない。
- 復習のボタンは `PillButtonStyle`。確認の表示は標準の `confirmationDialog` のまま。
- 設定は標準の `Form` のまま。見出しの大きさと地の色だけ合わせる。
- 通信できないとき: 「今日」では `ground` の上にカードを置いて出す。記事と用語では今の表示のまま、ボタンだけ `PillButtonStyle`。
- 表: 列の間を詰め（6pt）、右端まで使って、続きがあることが見えるようにする。

- [ ] **Step 1: UI テストを直す**（一覧の行は `app.buttons["term-…"]` のまま。「集まったカード 0枚 / 3枚」と、復習に加えた後に「1枚」になる確認を足す）
- [ ] **Step 2: 画面を作る → 型の確認 → コミット** `用語の一覧と画面を絵柄カードにする`

### Task 7: 仕上げ

**Files:** `ios/README.md`、`design/plans/2026-12-23-mac-handover.md`、`progress.md`

- [ ] **Step 1: 全体の確認**: NeuraCore の全テスト、代用品の型の確認（6.2 と 5.9）と `--test`、`generate_project.py --check`、Neura 側の pytest と Node のテスト。
- [ ] **Step 2: 文書の更新**: 画面の確認で見る点（設計書 9 の追加分）、アプリ本体が Xcode で未ビルドであること、確かめていないこと。
- [ ] **Step 3: コミットし、新しい引き継ぎファイルを作る。** 新しいクローンに取り込めることを確かめる。
