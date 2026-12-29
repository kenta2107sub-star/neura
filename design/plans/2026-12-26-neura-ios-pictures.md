# 用語ごとの絵と、文字の少ない画面 実装計画

**目的：** 用語ごとに意味の分かる絵を付け、画面の文字を減らす。

**設計書：** `design/neura_ios_design.md` の 3、8-1〜8-4、8-7、8-8、9（2026-12-26 承認）

**構成：** 絵の対応表と図形のデータは `NeuraCore/Pictures/` に置く（画面の部品を使わないので、GitHub Actions で確かめられる）。描き方はアプリの `Components/Pictures/` に置く。各画面はその部品だけを使う。データの形、保存、通信、復習の計算、通知は変えない。

## 守ること

- Xcode 15.2（Swift 5.9、iOS 17.2 SDK）でビルドできる形にする。書き方の制限と確認の順序は `.claude/rules/ios.md` に従う
- 部品の絵は Lucide、ボタンやタブの記号は SF Symbols。絵は読み上げない
- 今ある `accessibilityIdentifier` は、名前を変えずに残す
- 押せる場所は 44pt 以上。文字は iOS の文字サイズの設定に合わせる。色だけで状態を区別しない
- 黄色（`#FFD24A`）は文字の色に使わない。例外は、ダークで選んでいるタブだけ
- 通知の文（8-5）は、今の一言の説明のまま変えない

## 確認

| 対象 | 方法 | 動かす人 |
|---|---|---|
| 対応表の絵の名前 | `python3 ios/tools/generate_glyphs.py --check` | Claude |
| 型 | `/bin/bash ios/tools/typecheck.sh app`、区切りで引数なし | Claude |
| 絵と画面の見た目 | `.local/visual-mock/` から PNG に書き出して見る | Claude |
| 絵と短い説明の意味 | 59語の一覧 | 本人 |
| 単体テスト、画面のテスト | `ios/tools/test-simulator.sh`、最後に `all` | 本人 |
| `NeuraCore` のテスト | GitHub Actions。枝を送るまで動かない | 未定 |

## 見落としやすい点

1. 絵のない用語（この後に記事から増える分と、テストのデータの `llm-slm`、`moe`）：分野の印の絵と、今の一言の説明を出す → 作業2、3
2. 復習の表に用語の絵を出さない。答えの手がかりになる → 作業5
3. 「グラフRAG」を含むタイトル：RAG ではなくグラフRAG の絵にする → 作業2
4. 記事の画面は、中の部品をいつもダークにしている。絵の描き方だけは、iPhone の設定に合わせる → 作業3
5. 一番大きい文字と長い用語名：文字が切れず、ボタンが画面に残る → 作業4〜7
6. 「覚える」の動きの間に、続けて押す、タブを変える、日付が変わる → 作業4

---

## 作業1：図形のデータ

**ファイル：** `ios/tools/generate_glyphs.py`、`NeuraCore/Pictures/GlyphShapes.swift`（作られる）

- 対応表に `g("…")`、`gs("…")` と書いた絵だけを、Lucide の SVG から Swift のデータにする。円弧などは、始点・直線・3次曲線・閉じる、の4種類に直す
- [x] 変換を書き、93個の絵を作る
- [x] 円弧402本を元の円と比べる（ずれの最大 0.0033。24の枠に対して）
- [x] アプリの側で読み、見本の絵と見比べる（作業3）

## 作業2：対応表

**ファイル：** `NeuraCore/Pictures/` の `PictureScene.swift`、`TermPictures.swift`、`ArticlePictures.swift`、`AppModel.swift`。テストは `PicturesTests.swift`

```swift
public enum PictureScene: Hashable, Sendable            // 場面の型。使う部品は `glyphs`
public struct TermPicture { id, short, scene, captions; static func of(_ termID: String) -> TermPicture? }
extension Term { public var brief: String }             // 短い説明。なければ今の一言の説明
extension TermField { public var glyph: Glyph; public var shortName: String }
public struct ArticlePictures { init(library:matcher:); func scene(for: LibraryArticle) -> PictureScene }
extension AppModel {
    public private(set) var articlePictures: ArticlePictures   // 読み込みのときに、画面の処理と分けて作る
    public var upcomingReviewTerms: [Term]                     // 次に復習がある日の用語
    public var reviewedToday: [Term]                           // 今日答えた用語
    public var showcaseTerm: Term?                             // 集めたカードから、日付で決まる1枚
    public func fieldProgress(_ field: TermField) -> (collected: Int, total: Int)
}
```

- `todayResultText` は「明日、復習に出ます」に変える
- テスト：公開中の全用語に絵がある／短い説明は24字以内／黄色の番号と言葉の数が部品と合う／すべての部品に図形がある／59枚がすべて違う／同じ日に同じ絵が並ばない／「グラフRAG」のタイトル／745件の割り当てが5秒以内
- [x] 対応表を書く。59語すべてにあり、短い説明は最長22字、平均18字（今は平均48字）
- [x] `AppModel` とテストを書く（テストは GitHub Actions でしか動かないので、まだ動かしていない）
- [x] 型の検査を通す

**見本から描き直す絵**

用語の解説の全文と照らして決めた。

サブエージェントの指摘で、下の表からさらに変えたもの：クローズドAIモデル（箱の中に脳）、LangGraph（戻る線を別に描く）、AI駆動と仕様駆動（人→**AI**→コード）、PoC（本番はロケット）、ベイズ最適化（旗をやめて**次の実験**）、予兆検知（この先の故障を点線）。ほかに、実験計画法（四隅と中央）、サロゲートモデル（時間のかかる計算と、**代わりの式**）、ファインチューニング（鍛えた後の**脳**）、Sim2Real（画面の中のロボット）、エッジAI、基本設計と詳細設計、自然言語、強化学習、マルチエージェント。種類を並べる絵は、1つだけを黄色にすると正解に見えるので、全部を黄色にした。

| 用語 | 前の見本の問題 | 新しい絵（太字が黄色） |
|---|---|---|
| トークン | 1つの文だったことが分からない | 上に1つの文、下に分けた言葉（**1つの言葉**） |
| LLM | 「大規模」が出ていない | たくさんの文書 → **脳** |
| オープンAIモデル | クローズドとほぼ同じ | 脳から3方向へ**ダウンロード** |
| クローズドAIモデル | オープンとほぼ同じ | 中の見えない箱と**鍵**。言葉だけが出入りする |
| ナレッジグラフ | 人が中心の図に見える | 種類の違う5つと、**関係の線** |
| Databricks | 層の図で、特徴が出ていない | 湖の上の**倉庫**（データレイクハウス） |
| データレイクとデータウェアハウス | しずくの絵が炎に見える | 水面の波と**倉庫** |
| LangGraph | AIエージェントに似ている | 枝分かれして戻る流れと、**いまいる場所** |
| ツール呼び出し | 天気を見る話に見える | ロボットが3つの道具から**1つを選んで呼ぶ** |
| AI駆動開発と仕様駆動開発 | AI と書類の対立に見える | 上は「**AI**と人 → コード」、下は「**仕様書** → AI → コード」 |
| PoC | 検証が終わった印に見える | アイデア → **小さく試す** → まだない本番（破線） |
| ベイズ最適化 | 頂上を知っているように見える | 試した点と予想の幅、**次に試す場所** |
| SLAM | 地図が初めからある | 通った所だけ地図ができ、先は破線。**自分の位置** |
| 予兆検知 | 予知保全に似ている | 小さな変化に**ベル** |
| 予知保全 | 予兆検知に似ている | 変化のグラフ → 機械と**スパナ**。日程表は使わない |

場面の型は39種類になる。設計書の「約20種類」より多いのは、意味の合わない型に押し込まないため。

## 作業3：描き方と部品

**ファイル：** 新しく `ios/Neura/Components/Pictures/` に `GlyphPath.swift`、`PicturePen.swift`、`PictureScenes+*.swift`、`TermArt.swift`、`StoryArt.swift`、`PictureStyle.swift`。消す：`FieldArt.swift`、`FieldArtShapes.swift`、`CoverArt.swift`、`CoverPainter.swift`、`CoverArtTests.swift`

```swift
enum PictureStyle { case book, night }                  // 図鑑、夜の展示室。環境の値として RootView が iPhone の設定から決める
struct PictureTone { init(_ field: TermField); init(_ category: ArticleCategory?) }
struct TermArt: View { let term: Term; var isShadow = false }
struct StoryArt: View { let article: LibraryArticle }
struct GlyphIcon: View { let glyph: Glyph; … }          // 分野の輪の中の印
```

- 描き方は `.local/visual-mock/Scene.swift` の `Pen` をもとにする。座標は 368×230。シール風（`sticker`）は入れない
- 見本で残った点を直す：積み重ねの中段と下段の印を、板の手前の角に置く。循環の丸を枠の内側に収める
- 図形は起動の後に1度だけ読み、使い回す
- 使わなくなる `FieldArt`、`CoverArt` とそのテストは、本人の承認を取ってから消す（2026-12-26 に承認され、`TodayArticleSection` と合わせて6ファイルを消した）
- 実際の750件での割り当て：0.2秒。110件が用語の絵。同じ日に同じ絵が重なるのは142日のうち3日（分類の絵が4枚しかないため）
- [x] 部品を書き、アプリの型の検査を通す
- [x] 見本の道具を、アプリと同じ描き方で書き出すように変える。59枚の明暗、影の絵、記事の絵を見る（分類なしの2枚は、実際の750件に出ないので見ていない）
- [x] 名前を隠した59枚を、新しいサブエージェントに見せて用語を答えさせる。一覧なしで外したのは3枚、一部だけ当たったのは9枚。一覧を見た後は59枚とも合った
- [x] 指摘を受けて描き直す。描き直した後の絵では、試験をしていない
- [x] **59語の絵と短い説明を、1つのページにして本人に確認してもらう**（2026-12-26。直す所なし）
- [ ] コミット

## 作業4：「今日」

- 題名「今日」と日付。カードは全体を押せる（`today-term-detail`）。中は絵、用語名、`brief`、`AINote`、右に丸い矢印
- ボタンは「覚える」「知ってる」。「もう知っている」はすべての画面で「知ってる」にそろえる
- 「覚える」の動き（`LearnedMoment.swift`）：カードが持ち上がり、同じ分野の棚に収まり、枚数が1つ増える。動きは1秒ほどで、少し見せてから自動で閉じる。押すとすぐ閉じる。`sensoryFeedback` を1回。「視差効果を減らす」では動かさず、結果だけを出す
- 記録は動きの前に保存する。途中で閉じても、覚えた記録は残る
- 復習の行：カードの絵を最大3枚と語数（`start-review`。読み上げに「N語」を含める）。ない日は、次のカードの影と日付
- 今日のニュース：絵とタイトルを横に並べる。文字を大きくした設定では縦
- 新しい用語がない日は `showcaseTerm` を大きく出す
- [x] 画面のテストの文言を直す → 実装 → 型の検査 → コミット（VoiceOver がオンのときは、動きを出さない）

## 作業5：復習

- 表は分野の印と用語名。裏は用語の絵と `brief`、表。表がある用語は絵を小さくする
- 終わりは、`reviewedToday` のカードを扇形に最大5枚、残りは「+3」
- めくる前に絵と答えを作らない今の仕組みを残す
- [x] 実装 → 型の検査 → コミット

## 作業6：「用語」

- 一覧：枚数「14 / 59」、分野の輪（押すとその分野へ移る）、3列のカード。検索は右上の虫めがねから開く
- 未学習は、破線の枠と絵の影。読み上げは「名前、状態」のまま
- 用語の画面は設計書 8-4 の順。「くわしく読む」は `DisclosureGroup`。表はたたまない
- 使われる場面：文はそのまま、左に SF Symbols の記号
- [x] 画面のテスト（順番、枚数、検索の開き方）を直す → 実装 → 型の検査 → コミット（検索は、記事と同じ別の画面。「くわしく読む」は `ReadMore`）

## 作業7：「記事」

- 一覧の表紙から要点を消し、絵を `StoryArt` にする
- 記事の画面：要点があれば、要約を「要約を読む」にたたむ。章の帯に、決まった語の記号を付ける
- `CategoryTone` は、分類の名前と章の番号の色に残す
- [x] 実装 → 型の検査 → コミット

## 作業8：仕上げ

- [x] 設定の「このアプリについて」に、Lucide（ISC License）と Feather（MIT License）の著作権表示と許諾文の画面
- [x] 本人に `bash ios/tools/test-simulator.sh all` を頼み、画面の画像を明暗で見る（単体40件、画面42件が成功）
- [x] 違う目線のサブエージェント2人に、画面の画像だけを見せてレビューしてもらう。作った側の考えは渡さない
- [x] 見つかった不具合を直す：復習の裏の帯の継ぎ目（ダーク）、記事の絵と文字の重なり、顕微鏡と新聞の絵の欠け、分野の輪の重なり、影の絵の薄さ、絞り込みの札の上の余白、表の右端
- [x] 直した後の画面を、59語がそろった場面（`-uiTesting collection`）も含めて撮り直して見る
- [ ] 「覚えた瞬間」の光の線が数字に重なり、端で切れるので、線の枠を横に広げ、縦の半径を縮めた。画面で確かめる
- [ ] 用語の画面で、ライトのとき時刻が黒くなることがある。開き方では決まらず、同じ操作でも白と黒の両方が出る。10回続けて開き、黒の回数を数えて原因を調べる
- iPhone へ入れる前に、一覧を続けて動かして引っかからないかを確かめる
- `ios/README.md`、`progress.md`、この計画を更新し、コミット
