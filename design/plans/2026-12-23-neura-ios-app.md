# Neura iOS アプリ Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Neura の記事と用語を読み、1日1語を覚えて復習できる iPhone アプリを作る。

**Architecture:** 計算とデータ取得は、画面に依存しない Swift パッケージ `NeuraCore` に置き、Linux のコンテナでもテストする。アプリ本体は SwiftUI で画面を作り、個人の記録だけを SwiftData に保存する。GitHub の JSON は端末内のファイルに保存し、記録とは分ける。

**Tech Stack:** Swift 6、SwiftUI、SwiftData、UserNotifications、Swift Testing、XCUITest、GitHub Actions（`macos-26`）

**Spec:** `design/neura_ios_design.md`（8章、9章、7-11）

## Global Constraints

- iOS 17 以降、iPhone の縦向き。外部ライブラリは使わない。
- `NeuraCore` は `Foundation` だけを使う。
- 取得元は `https://raw.githubusercontent.com/kenta2107sub-star/neura/main/docs/data/`。
- アプリから GitHub への書き込みと、AI の API の呼び出しをしない。
- チーム ID と署名の情報をコミットしない。
- 個人の記録は、取得した内容の更新や削除で変えない。
- 画面の文言は設計書 8章の表記に合わせる。
- 色だけで状態を区別しない。標準の文字サイズ設定、ライトとダーク、VoiceOver に対応する。
- push とブランチの公開は、ユーザーの承認後だけ行う。

**`NeuraCore` のテストの実行方法**（リポジトリの直下で実行）

```bash
docker run --rm -v "$PWD:/repo" -w /repo/ios/NeuraCore swift:6.2 swift test
```

**アプリのテスト**は GitHub Actions の `ios.yml` で行う。そのため Task 7 以降は、GitHub 連携と push の承認が前提になる。

## Review Focus

1. 本文が約21万字ある記事（実データに存在）→ 開いても画面が固まらない（Task 5、Task 8）
2. 最初の同期で一部のファイルだけ取得に失敗する → 取得できた分を使え、次回は残りだけを取得する（Task 6）
3. 端末の日付が前に戻る、または海外でタイムゾーンが変わる → 今日の用語が変わらず、復習の予定も壊れない（Task 3、Task 4）
4. 復習中の用語が `terms.json` から消える、または後で戻る → 出題だけ止まり、記録は残って再開できる（Task 4、Task 7）
5. 保存の途中でアプリが終了する → 壊れたファイルを読まず、前の内容を使う（Task 6）

## ファイル構成

```
ios/
├── NeuraCore/
│   ├── Package.swift
│   ├── Sources/NeuraCore/
│   │   ├── Models.swift            配信、記事、OSS、用語の型と読み込み
│   │   ├── DayKey.swift            年月日の計算
│   │   ├── ArticleLibrary.swift    重複の除去、絞り込み、検索、今日の記事
│   │   ├── TermMatcher.swift       記事に出る用語の照合
│   │   ├── TermPicker.swift        今日の用語の選択
│   │   ├── ReviewScheduler.swift   復習の日付と出題
│   │   ├── MarkdownParser.swift    本文を表示用の部品に分ける
│   │   ├── ContentStore.swift      取得した内容の端末内保存
│   │   └── ContentSync.swift       取得する対象の決定と更新
│   └── Tests/NeuraCoreTests/
├── Neura.xcodeproj
├── Neura/
│   ├── App/        起動、タブ、画面全体で使う状態（AppModel）
│   ├── Records/    SwiftData の記録（RecordStore）
│   ├── Today/  Review/  Articles/  Terms/  Settings/
│   └── Components/ 本文表示、分類、空の状態
├── NeuraTests/  NeuraUITests/
├── Config/Base.xcconfig
└── README.md       Mac での入れ方
.github/workflows/ios.yml
```

---

## 段階A：画面に依存しない処理（この環境で完結）

### Task 1: データの型と読み込み

**Files:** Create `ios/NeuraCore/Package.swift`, `Models.swift`, `DayKey.swift`, `Tests/NeuraCoreTests/ModelsTests.swift`

**Interfaces — Produces:**
- `enum Category: String { case news = "ニュース", research = "研究", useCase = "活用事例", tool = "ツール" }`
- `struct Article: Codable, Sendable, Equatable`：`url: URL, title, summary, keyPoints: [String], body: String?, category: Category?, importance: Int, source: String, publishedAt: Date?, oss: OSSGuide?`
- `struct OSSGuide`：`repo, what, install: [String], examples: [OSSExample], license: String?, sourceURL: URL`
- `struct Digest`：`date: DayKey, time: String, articles: [Article]`、`struct DigestEntry`：`file: String, date: DayKey, time: String, count: Int`
- `struct Term: Identifiable`：`id, name, fullName: String?, aliases, field, kind: TermKind, origin: TermOrigin, order: Int?, short, detail, useCases, table: TermTable?, relatedIDs, sourceArticleURL: URL?, sources: [TermSource], addedAt: DayKey`
- `enum ContentDecoder { static func digest(_ data: Data) throws -> Digest; static func index(_ data: Data) throws -> [DigestEntry]; static func terms(_ data: Data) throws -> [Term] }`
- `struct DayKey: Hashable, Comparable, Codable, Sendable`：`init?(_ iso: String)`、`init(date: Date, timeZone: TimeZone)`、`adding(days: Int) -> DayKey`、`days(until: DayKey) -> Int`、`description` は `YYYY-MM-DD`

- [ ] **Step 1: 失敗するテストを書く**

```swift
@Test func decodesEveryRealDigest() throws {
    let files = try realDataFiles(prefix: "2")
    #expect(files.count >= 168)
    for file in files {
        let digest = try ContentDecoder.digest(Data(contentsOf: file))
        // 2026-06-29_23.json は記事が0件。元の件数と比べる
        #expect(try digest.articles.count == rawArticleCount(file), "\(file.lastPathComponent)")
    }
}
@Test func skipsOnlyTheBrokenArticle() throws {
    let json = #"{"date":"2026-12-23","time":"19:00","generated_at":"x","articles":[{"url":5},\#(validArticle)]}"#
    #expect(try ContentDecoder.digest(Data(json.utf8)).articles.count == 1)
}
@Test func unknownCategoryAndMissingKeyPointsAreAccepted() throws {
    let article = try decodeArticle(category: "その他", keyPoints: nil)
    #expect(article.category == nil && article.keyPoints.isEmpty)
}
@Test func rejectsUnsupportedSchemaVersion() {
    #expect(throws: (any Error).self) { try ContentDecoder.terms(Data(#"{"schema_version":2,"terms":[]}"#.utf8)) }
}
@Test func dayKeyCrossesMonthYearAndLeapDay() {
    #expect(DayKey("2026-12-31")!.adding(days: 1) == DayKey("2027-01-01")!)
    #expect(DayKey("2028-02-28")!.adding(days: 1) == DayKey("2028-02-29")!)
    #expect(DayKey("2026-02-30") == nil)
}
```

- [ ] **Step 2:** テストを実行 → 失敗
- [ ] **Step 3:** 実装する。JSON の項目名は設計書 7-2、7-6 と `scripts/schemas.py` に合わせる。`http` と `https` 以外の URL を持つ記事は飛ばす。空文字の本文は `nil` にする
- [ ] **Step 4:** テストを実行 → 成功
- [ ] **Step 5:** コミット `feat(ios): decode Neura content`

### Task 2: 記事の一覧と用語の照合

**Files:** Create `ArticleLibrary.swift`, `TermMatcher.swift` と、それぞれのテスト

**Interfaces — Consumes:** Task 1
**Produces:**
- `struct LibraryArticle: Identifiable`：`id: String`（正規化した URL）、`article: Article`、`deliveredOn: DayKey`、`time: String`
- `enum ArticleFilter { case all, category(Category), oss, favorites }`
- `struct ArticleLibrary`：`init(digests: [Digest])`、`articles: [LibraryArticle]`（新しい順）、`search(_ query: String, filter: ArticleFilter, favorites: Set<String>) -> [LibraryArticle]`、`today(jst: DayKey) -> (day: DayKey, isToday: Bool, articles: [LibraryArticle])?`、`static func key(for url: URL) -> String`
- `struct TermMatcher`：`init(terms: [Term])`、`terms(in article: Article) -> [Term]`、`articles(for term: Term, in library: ArticleLibrary, limit: Int = 10) -> [LibraryArticle]`

- [ ] **Step 1: 失敗するテストを書く**
  - `emptyDigestIsIgnored`：記事が0件の配信は、一覧にも「最新の配信」にも使わない
  - `duplicateURLKeepsNewestDelivery`：末尾の `/` だけ違う URL は1件。クエリは残し、`item?id=1` と `item?id=2` は別の記事とする
  - `todayMergesTwoDeliveries` と `todayFallsBackToLatest`：当日の配信がなければ `isToday == false` で最新の日を返す
  - `searchRequiresAllWordsAndIgnoresWidthAndCase`：`ｃｌａｕｄｅ 動画` が、タイトルに `Claude`、本文に `動画` を含む記事に一致する
  - `searchAllRealArticlesUnderOneSecond`

```swift
@Test(arguments: [("RAGを使う", true), ("storageの話", false), ("GraphRAG", false), ("(RAG)", true), ("rag doll", false)])
func acronymNeedsWordBoundaryAndCase(text: String, expected: Bool) {
    #expect(matches("RAG", in: text) == expected)
}
@Test func mixedCaseNamesIgnoreCase() { #expect(matches("LangChain", in: "langchain入門")) }
@Test func japaneseNamesMatchInsideText() { #expect(matches("チャンク", in: "文書をチャンクに分ける")) }
```

- [ ] **Step 2:** テストを実行 → 失敗
- [ ] **Step 3:** 実装する。英数字の名前は、前後が英数字でない場合だけ一致とする。すべて大文字の名前は大文字と小文字を区別し、ほかは区別しない。照合の対象は、タイトル、要約、要点、本文と、用語の `name`、`fullName`、`aliases`
- [ ] **Step 4:** テストを実行 → 成功
- [ ] **Step 5:** コミット `feat(ios): add article library and term matching`

### Task 3: 今日の用語の選択

**Files:** Create `TermPicker.swift`, `TermPickerTests.swift`

**Interfaces — Consumes:** Task 1
**Produces:** `enum TermStatus: String, Codable { case unlearned, reviewing, known }`、`struct DailyPick: Codable, Equatable`：`day: DayKey, termID: String, origin: TermOrigin, isResolved: Bool`、`enum TermPicker { static func pick(today: DayKey, terms: [Term], status: [String: TermStatus], previous: DailyPick?) -> DailyPick? }`

- [ ] **Step 1: 失敗するテストを書く**

| テスト名 | 条件 | 結果 |
|---|---|---|
| `firstPickIsLowestBaseOrder` | 前回なし、基礎1・2と記事の用語あり | 基礎1 |
| `alternatesOrigins` | 前回が基礎で解決済み | 記事の用語（`addedAt` が最新のもの） |
| `fallsBackWhenOtherSideIsEmpty` | 前回が基礎、記事の用語なし | 次の基礎 |
| `skipsReviewingAndKnown` | 基礎1が復習中、基礎2が既知 | 基礎3 |
| `sameDayNeverChanges` | 同じ日で解決済み | 前回と同じ値 |
| `unresolvedCarriesOver` | 前日の用語が未解決 | 同じ用語、日付は今日 |
| `resolvedFromGlossaryIsNotCarried` | 前日は未解決だが、用語集で復習に追加済み | 次の用語 |
| `removedTermIsReplaced` | 前日の未解決の用語が `terms` にない | 次の用語 |
| `clockMovedBackKeepsPick` | `today` が前回の日より前 | 前回と同じ値 |
| `nothingLeftReturnsNil` | すべて復習中か既知 | `nil` |

- [ ] **Step 2:** テストを実行 → 失敗
- [ ] **Step 3:** 実装する。`addedAt` が同じ場合は `id` の順
- [ ] **Step 4:** テストを実行 → 成功
- [ ] **Step 5:** コミット `feat(ios): pick today's term`

### Task 4: 復習の予定

**Files:** Create `ReviewScheduler.swift`, `ReviewSchedulerTests.swift`

**Interfaces — Consumes:** Task 1
**Produces:** `enum ReviewAnswer { case remembered, unsure, forgot }`、`struct ReviewState: Codable, Equatable`：`stage: Int, due: DayKey, lastReviewed: DayKey?`、`enum ReviewScheduler`：`intervals = [1, 3, 7, 14, 30, 60]`、`dailyLimit = 20`、`start(on: DayKey) -> ReviewState`、`apply(_: ReviewAnswer, to: ReviewState, on: DayKey) -> ReviewState`、`queue(states: [String: ReviewState], available: Set<String>, on: DayKey) -> [String]`、`nextDue(states:available:after:) -> DayKey?`

- [ ] **Step 1: 失敗するテストを書く**

```swift
@Test func rememberedFollowsIntervals() {
    var state = ReviewScheduler.start(on: day0)
    #expect(state.due == day0.adding(days: 1))
    for days in [3, 7, 14, 30, 60, 60] {
        let on = state.due
        state = ReviewScheduler.apply(.remembered, to: state, on: on)
        #expect(state.due == on.adding(days: days))
    }
}
@Test func unsureRepeatsIntervalAndForgotRestarts() {
    let state = ReviewState(stage: 2, due: day0, lastReviewed: nil)
    #expect(ReviewScheduler.apply(.unsure, to: state, on: day0) == ReviewState(stage: 2, due: day0.adding(days: 7), lastReviewed: day0))
    #expect(ReviewScheduler.apply(.forgot, to: state, on: day0) == ReviewState(stage: 0, due: day0.adding(days: 1), lastReviewed: day0))
}
```

  - `queueIsOldestFirstAndLimitedPerDay`：期限切れ25語、その日に回答済み5語 → 残りの上限は15語。同じ期限なら `id` の順
  - `overdueCountsFromAnswerDay`：10日遅れて回答しても、次の日付は回答した日から数える
  - `missingTermIsNotQueuedButStateRemains`
  - `clockMovedBackDoesNotRequeueAnsweredTerm`
- [ ] **Step 2:** テストを実行 → 失敗
- [ ] **Step 3:** 実装する。回答済みの数は `lastReviewed == on` の件数で数える
- [ ] **Step 4:** テストを実行 → 成功
- [ ] **Step 5:** コミット `feat(ios): schedule spaced reviews`

### Task 5: 本文の表示用の変換

**Files:** Create `MarkdownParser.swift`, `MarkdownParserTests.swift`

**Interfaces — Produces:** `enum MarkdownBlock: Equatable, Sendable { case heading(level: Int, text: String), paragraph(String), list(ordered: Bool, items: [MarkdownListItem]), quote(String), code(language: String?, text: String), table(header: [String], rows: [[String]]), divider }`、`struct MarkdownListItem`：`indent: Int, text: String`、`enum MarkdownParser { static func parse(_ source: String) -> [MarkdownBlock] }`

- [ ] **Step 1: 失敗するテストを書く**
  - `parsesEachBlock`：見出し、段落、2段のリスト、番号付きリスト、引用、言語名付きのコード、表、区切り線を1つの文章に入れ、期待する配列と一致する
  - `rawHTMLStaysText`：`<script>alert(1)</script>` が段落の文字として残る
  - `imagesAreRemoved`：`![図](https://x/y.png)` の前後の文だけが残る
  - `unclosedCodeFenceKeepsText` と `raggedTableRowsArePadded`
  - `longestRealBodyParsesUnderOneSecond`：実データで最も長い本文
  - `everyRealBodyKeepsNonEmptyOutput`
- [ ] **Step 2:** テストを実行 → 失敗
- [ ] **Step 3:** 行ごとに読む処理として実装する。太字、行内コード、リンクは文字のまま残し、画面側で `AttributedString(markdown:)` に渡す。3000字を超える段落は、文の区切りで分ける
- [ ] **Step 4:** テストを実行 → 成功
- [ ] **Step 5:** コミット `feat(ios): parse article markdown`

### Task 6: 取得と端末内の保存

**Files:** Create `ContentStore.swift`, `ContentSync.swift` と、それぞれのテスト

**Interfaces — Consumes:** Task 1
**Produces:**
- `struct HTTPResult: Sendable`：`status: Int, data: Data, etag: String?`、`protocol HTTPClient: Sendable { func get(_ url: URL, etag: String?) async throws -> HTTPResult }`
- `struct ContentStore: Sendable`：`init(directory: URL)`、`digests() -> [Digest]`、`terms() -> [Term]`、`digestFiles() -> Set<String>`、`save(_ data: Data, as name: String, etag: String?) throws`、`etag(for: String) -> String?`、`lastUpdated: Date?`
- `enum SyncPlanner { static func files(index: [DigestEntry], cached: Set<String>, todayJST: DayKey) -> [String] }`
- `actor ContentSync`：`init(store:client:baseURL:)`、`run(now: Date) async -> SyncResult`、`struct SyncResult`：`updated: Int, failed: Int, indexFailed: Bool, termsFailed: Bool`

- [ ] **Step 1: 失敗するテストを書く**
  - `plansMissingNewestFirstPlusLastThreeDays`
  - `rejectsUnsafeFileNames`：一覧の `file` が `../x` なら取得も保存もしない。許す形は `YYYY-MM-DD_HH`
  - `partialFailureKeepsOthersAndRetriesOnlyMissing`：3件中1件が429 → 2件は読め、2回目は残りの1件と直近3日分だけを要求する
  - `brokenJSONKeepsOldFile`：200 で壊れた JSON → 前の内容が残り、`failed` に数える
  - `missingTermsFileKeepsArticlesWorking`：`terms.json` が404 → 記事は更新され、`termsFailed == true`
  - `notModifiedKeepsFile`：`ETag` を送り、304 なら保存済みを使う
  - `offlineReturnsFailureWithoutThrowing`
  - `atomicWriteNeverLeavesPartialFile`：書き込み中の一時ファイルがあっても読み込みの対象にしない
  - `runsAtMostFourRequestsAtOnce`
- [ ] **Step 2:** テストを実行 → 失敗
- [ ] **Step 3:** 実装する。内容を読み込めることを確かめてから、一時ファイルを経由して置き換える
- [ ] **Step 4:** テストを実行 → 成功
- [ ] **Step 5:** コミット `feat(ios): sync and cache content`

---

## 段階B：アプリ（GitHub 連携と push の承認後）

### Task 7: アプリの土台、記録の保存、macOS でのビルド

**Files:** Create `ios/Neura.xcodeproj`, `ios/Config/Base.xcconfig`, `ios/Neura/App/`, `ios/Neura/Records/`, `ios/NeuraTests/RecordStoreTests.swift`, `.github/workflows/ios.yml` / Modify `.gitignore`

**Interfaces — Consumes:** Task 1〜6
**Produces:**
- `@MainActor final class RecordStore`：`init(container: ModelContainer)`、`status(of: String) -> TermStatus`、`statuses`、`reviewStates`、`startReview(_:on:)`、`markKnown(_:)`、`removeFromReview(_:)`、`answer(_:for:on:)`、`dailyPick`（読み書き）、`isRead(_:)`、`markRead(_:)`、`isFavorite(_:)`、`toggleFavorite(_:)`、`favorites: Set<String>`
- `enum RecordSchemaV1: VersionedSchema` と `RecordMigrationPlan`
- `@MainActor @Observable final class AppModel`：`library`、`terms`、`matcher`、`todayPick`、`reviewQueue`、`lastUpdated`、`refresh(force: Bool) async`、`dayChanged()`。時刻は `init(now: @escaping () -> Date)` で差し替えられる

- [ ] **Step 1: 失敗するテストを書く**
  - `recordsSurviveReopen`：ファイルに保存した記録が、別の `ModelContainer` で開いても残る
  - `contentReplacementDoesNotTouchRecords`：用語が消えて戻った後、復習の段が同じ
  - `answerIsSavedImmediately`
  - `removeFromReviewReturnsToUnlearned`
  - `refreshSkipsWithinFifteenMinutesUnlessForced`
  - `dayChangeUpdatesPickAndQueue`
- [ ] **Step 2:** プロジェクトを作る。フォルダと同期する形式（`PBXFileSystemSynchronizedRootGroup`）を使い、`NeuraCore` をローカルパッケージとして加える。`Base.xcconfig` は `IPHONEOS_DEPLOYMENT_TARGET = 17.0`、`PRODUCT_BUNDLE_IDENTIFIER = com.example.neura` を持ち、最後に `#include? "Local.xcconfig"` を置く。`ios/Config/Local.xcconfig` を `.gitignore` に加える
- [ ] **Step 3:** `ios.yml` を作る。`ios/**` の変更時と手動で動かし、権限は `contents: read`、アクションは既存と同じくコミット SHA で固定する。`swift test` と `xcodebuild test`（署名なし、利用できる iPhone シミュレーターを実行時に選ぶ）を別のジョブにし、結果を保存する
- [ ] **Step 4:** push し、`ios.yml` でテストが期待どおりに失敗することを確かめる。その後に実装する
- [ ] **Step 5:** `ios.yml` → 2つのジョブが成功
- [ ] **Step 6:** コミット `feat(ios): add app shell, records and CI`

### Task 8: 「記事」

**Files:** Create `ios/Neura/Articles/`, `ios/Neura/Components/MarkdownView.swift`, `ios/NeuraUITests/ArticlesUITests.swift`, `ios/NeuraUITests/Fixtures/`

**Interfaces — Consumes:** Task 7
**Produces:** `ArticleListView`、`ArticleDetailView(article: LibraryArticle)`、`ArticleRow`、`MarkdownView(source: String)`。起動引数 `-uiTesting <場面名>` で、固定のデータと日時を使う

- [ ] **Step 1: 失敗する UI テストを書く**
  - `filterSearchAndFavorite`：「活用事例」で絞り、検索し、お気に入りに加え、「お気に入り」に出る
  - `openingArticleMarksItRead`
  - `articleWithoutBodyShowsMessageAndLink`：「この記事には本文がありません」と元の記事のボタンがある
  - `ossGuideShowsUnknownLicenseAndCopies`：「ライセンス未確認」が出て、コマンドをコピーできる
  - `veryLongArticleOpensWithinThreeSeconds`：21万字の本文
  - `emptySearchShowsMessage`：「見つかりませんでした」
- [ ] **Step 2:** push → `ios.yml` で失敗
- [ ] **Step 3:** 設計書 8-3 の通りに実装する。本文の変換は画面の処理と別に行い、`LazyVStack` で表示する。リンクは `http` と `https` だけを開く
- [ ] **Step 4:** `ios.yml` → 成功
- [ ] **Step 5:** コミット `feat(ios): add article screens`

### Task 9: 「用語」

**Files:** Create `ios/Neura/Terms/`, `ios/NeuraUITests/TermsUITests.swift`

**Interfaces — Consumes:** Task 7、Task 8 の `ArticleRow`
**Produces:** `TermListView`、`TermDetailView(termID: String)`、`TermTableView(table: TermTable)`

- [ ] **Step 1: 失敗する UI テストを書く**
  - `searchByAliasFindsTerm`：「検索拡張生成」で RAG が出る
  - `detailShowsSectionsInOrder`：「一言で」「もう少し詳しく」「使われる場面」「関連する用語」「この用語が出た記事」「出典」の順。使われる場面に「AIが考えた例」、画面に「AIが出典をもとに作成」が出る
  - `comparisonShowsTable`
  - `addAndRemoveFromReviewUpdatesStatus`
  - `emptyGlossaryShowsMessage`：用語データがなくてもアプリが使える
- [ ] **Step 2:** push → 失敗
- [ ] **Step 3:** 実装する。関連する用語と記事がない場合は、その見出しを出さない。4列の表は横に動かせるようにする
- [ ] **Step 4:** `ios.yml` → 成功
- [ ] **Step 5:** コミット `feat(ios): add glossary screens`

### Task 10: 「今日」と復習

**Files:** Create `ios/Neura/Today/`, `ios/Neura/Review/`, `ios/NeuraUITests/TodayUITests.swift`

**Interfaces — Consumes:** Task 7〜9
**Produces:** `TodayView`、`ReviewSessionView`

- [ ] **Step 1: 失敗する UI テストを書く**
  - `learnTodaysTermThenReviewNextDay`：「覚える」を押し、翌日の日時で起動すると、復習に1語出る
  - `knownTermIsNotReviewed`
  - `reviewResumesAfterRelaunch`：3語のうち1語に答えて閉じ、開き直すと残り2語
  - `todayWithoutDeliveryShowsLatestWithDate`：「今日の記事はまだありません」と最新の日付
  - `finishedReviewShowsNextDate`：「今日の復習は終わりました」
  - `firstLaunchOfflineShowsRetry`：「通信できる場所で更新してください」
  - `updateFailureKeepsContentAndShowsLastUpdated`
- [ ] **Step 2:** push → 失敗
- [ ] **Step 3:** 設計書 8-1、8-2、8-7 の通りに実装する。復習の表には用語名だけを出し、「答えを見る」で裏を出す
- [ ] **Step 4:** `ios.yml` → 成功
- [ ] **Step 5:** コミット `feat(ios): add today and review`

### Task 11: 設定と通知

**Files:** Create `ios/Neura/Settings/`, `ios/NeuraTests/ReminderSchedulerTests.swift`

**Interfaces — Consumes:** Task 7
**Produces:** `protocol NotificationCenterProtocol`、`@MainActor final class ReminderScheduler`：`enable(hour: Int, minute: Int) async -> Bool`、`disable()`、`isEnabled`、`time`

- [ ] **Step 1: 失敗するテストを書く**
  - `defaultsToOffAt1930`
  - `enablingRequestsPermissionThenSchedulesOneRepeatingNotification`：予約は1件だけで毎日くり返し、文面は「今日の用語と記事を確認しましょう」
  - `changingTimeReplacesOldNotification`
  - `deniedPermissionTurnsOffAndShowsSettingsLink`
- [ ] **Step 2:** push → 失敗
- [ ] **Step 3:** 実装する。設定画面には、通知、時刻、最終更新、今すぐ更新、アプリの版を置く
- [ ] **Step 4:** `ios.yml` → 成功
- [ ] **Step 5:** コミット `feat(ios): add settings and daily reminder`

### Task 12: 見た目の確認と Mac での入れ方

**Files:** Create `ios/NeuraUITests/ScreenshotTests.swift`, `ios/README.md`, アプリのアイコン / Modify `README.md`, `design/neura_architecture.md`, `progress.md`

- [ ] **Step 1:** 今日、復習の表と裏、記事の一覧と詳細、用語の一覧と詳細、設定を、ライト、ダーク、最大の文字サイズで撮る。文字の欠けや重なりを直す
- [ ] **Step 2:** `performAccessibilityAudit()` を各画面で実行 → 指摘なし
- [ ] **Step 3:** `ios/README.md` に、必要な Xcode の版、`Local.xcconfig` の作り方（チーム ID とアプリの識別名）、iPhone への入れ方、更新のしかたを書く
- [ ] **Step 4:** 画像をユーザーに見せ、直す点を確認する
- [ ] **Step 5:** コミット `docs(ios): add install guide and screenshots test`

> **確認点4（ユーザー）**：Mac の Xcode から iPhone に入れて使う。確かめる内容は、記事の表示、「覚える」と翌日の復習、通知、通信なしでの表示。見つかった問題を直し、`main` への反映の承認を得る。

### Task 13: Web サイトと Discord の停止

**前提:** ユーザーがアプリの動作を確認し、停止を承認した後。
**Files:** Modify `.github/workflows/daily.yml`, `tests/test_learn.py`, `README.md`, `design/neura_*.md`, `progress.md`

- [ ] **Step 1: 失敗するテストを書く**：`test_discord_and_pages_steps_are_disabled` は、`daily.yml` の通知と Pages 再実行の手順が `if: ${{ false }}` で、収集、要約、保存、`learn.py` の手順は有効であることを確かめる
- [ ] **Step 2:** テストを実行 → 失敗。変更後 → 全テスト成功
- [ ] **Step 3:** README と設計書を、アプリ中心の説明に直す。設定の変更は `config/config.json` の編集で行うと書く
- [ ] **Step 4:** コミット `chore: stop Discord and website delivery`
- [ ] **Step 5:** `main` への反映の承認を得る。ユーザーに、cron-job.org のリマインドと週次まとめのジョブ、GitHub Pages を止めてもらう。毎日の配信のジョブは残す
- [ ] **Step 6:** 翌日の配信で、記事と用語が増え、Discord に通知が来ないことを確かめる
