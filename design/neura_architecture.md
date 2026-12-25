# アーキテクチャ設計書

> **プロジェクト名**：Neura
> **対象フェーズ**：Phase 1（MVP）のみ
> **このドキュメントの用途**：Claude Codeでの実装に使用する。技術スタック・システム構成・ディレクトリ構成・環境変数を記載している。
> **関連ドキュメント**：
> - `neura_requirements.md`（機能要件・非機能要件）
> - `neura_setup.md`（開発着手前チェックリスト・各種設定手順）
> - `neura_basic_design.md`（画面仕様・モック実装指示 ※技術スタック・ディレクトリ構成をSection 0に転記する）

---

## 技術スタック

| カテゴリ | 採用技術 | バージョン | 選定理由 |
|---|---|---|---|
| 言語 | Python | 3.11 | データ収集・HTTP処理・AI API連携すべてに対応。GitHub Actionsとの親和性が高く、asyncioによる並列HTTPリクエストが容易 |
| 非同期HTTP | aiohttp | 3.14.3 | asyncioと組み合わせて全ソースへの並列リクエストを実現。requests と異なり async/await で書けるため並列収集のコードが簡潔 |
| RSS解析 | feedparser | 6.0 | RSSおよびAtomフィードのパースに特化。エンコーディング・日付の正規化を自動処理するため自前パースが不要 |
| 本文抽出 | trafilatura | 1.12.2 | 記事URLから本文テキストを抽出するライブラリ。広告・ナビゲーション等のノイズを除去し、コードブロックを含む本文だけを返す。ペイウォール・403の場合はNoneを返す（1.8系は依存衝突のため1.12系を採用） |
| AI要約・翻訳 | google-genai | 2.19.0 | Gemini Flash-Lite（gemini-3.5-flash-lite）の無料枠（1日500回。2026-12-23にGoogle AI Studioで確認）を使用。Stage 1（選定）・Stage 2（翻訳）の2段階呼び出しで要約・全文翻訳・カテゴリ分類・重要度スコアリングを処理。用語の解説とOSSの使い方にも使う。`gemini-2.5-flash` への要求は2026-12-01から自動で移行先に回されるため、移行先を指定する（`temperature` は送らない） |
| Discord通知 | requests | 2.33.0 | Discord Webhook へのPOSTのみ。asyncio不要の単純なHTTPリクエストなのでrequestsで十分 |
| スケジューラ | GitHub Actions + cron-job.org | - | GitHub Actionsの`schedule`は1〜4時間遅延するため、外部の無料cronサービスcron-job.orgから正確な時刻に`workflow_dispatch`を叩く方式を採用（`daily.yml`に`schedule:`ブロックは存在しない）。無料枠2000分/月で1回5分以内の実行なら余裕で収まる |
| フロントエンド | バニラHTML/CSS/JS | - | フレームワーク不要の静的1ファイル構成。GitHub Pagesで即時配信可能。ビルドステップが不要でメンテが容易 |
| ホスティング | GitHub Pages | - | GitHubリポジトリの `docs/` フォルダを直接配信。月額ゼロ・CDN付き・カスタムドメイン対応 |
| データ保存 | JSONファイル（Gitリポジトリ） | - | DBサーバー不要。GitHub Actionsが生成したJSONをコミットするだけで永続化とバージョン管理が同時に完了 |

---

## システム構成図

```
[config/config.json] ←─ GitHub Contents API（PUT）←─ [docs/index.html 設定画面（SCR-04）]
        |                                                  ブラウザからPAT認証で直接更新（FR-06）
        | 読み込み（config_loader.py）
        ↓
[cron-job.org] notify_schedulesの有効スロット数分のジョブ（JST時刻） ──trigger(workflow_dispatch)──→ [daily.yml]
        |
        ↓
[collect.py：並列HTTPリクエスト（asyncio + aiohttp）／config.sources・keywords を使用]
        |
        ├──→ Hacker News Firebase API
        │     https://hacker-news.firebaseio.com/v0/topstories.json
        │
        ├──→ Reddit RSS × 2（.json はBotブロックのためRSS）
        │     https://www.reddit.com/r/artificial/top/.rss?t=day
        │     https://www.reddit.com/r/MachineLearning/top/.rss?t=day
        │
        ├──→ RSS（feedparser）× 3
        │     TechCrunch AI / MIT Tech Review AI / VentureBeat AI
        │
        ├──→ Zenn RSS（feedparser）
        │     https://zenn.dev/topics/ai/feed
        │
        └──→ はてなブックマーク hotentry RSS（feedparser・.json は302のためRSS）
              https://b.hatena.ne.jp/hotentry/it.rss
                        |
                        ↓ 全ソース結果をマージ・AIキーワードフィルタ・重複排除・上位20件
[summarize.py：AI要約・分類（2段階）]
        |
        ├─ Stage 1 ─→ Gemini Flash API（google-genai）
        │             gemini-3.5-flash-lite / タイトル＋冒頭700文字で記事選定（URLリスト返却）
        │
        └─ Stage 2 ─→ Gemini Flash API（google-genai）
                      gemini-3.5-flash-lite / 選定記事のみ翻訳・要約・カテゴリ・重要度・key_pointsを生成
                      保存した後、本文が空の記事だけを1回作り直す（開始は5分まで）
                        |
                        ↓ 最終記事オブジェクト（スロットフィルタ後 1〜10件）
        ┌───────────────┴───────────────┐
        ↓                               ↓
[notify.py]                      [archive.py]
Discord Webhook POST              docs/data/{YYYY-MM-DD}.json 生成
key_points含む・6000字超過時は     docs/data/index.json 更新
重要度の低い記事から削って調整            |
（requests）                      ↓ git commit & push（GITHUB_TOKEN）
        |                       [GitHubリポジトリ docs/]
        ↓                               |
[Discordチャンネル]                      ↓ GitHub Pages 自動配信
                                 [docs/index.html]
                                 ブラウザでアーカイブ閲覧・既読管理（localStorage・FR-07）

─────────────────────────────────────────────────────────────

[daily.yml：archive.py の後] 失敗してもワークフローは成功にする
        ↓
[push.py：FR-13] 記事のタイトル → APNs（開発用サーバー） → [iOS アプリ]
        │        Secrets が1つでも欠けていれば送らない
        ↓
[learn.py：FR-10・FR-11]
        ├─ 記事の用語：当日の記事 → Gemini が候補 → Wikipedia・記事本文を出典に解説 → 検査
        │              → docs/data/terms.json（基礎リストの反映でこのファイルができるまでは何もしない）
        └─ OSS の使い方：GitHub API（README・ライセンス） → Gemini → 検査
                       → 当日の docs/data/{YYYY-MM-DD}_{HH}.json の oss
        ↓ 結果を実行の概要（GITHUB_STEP_SUMMARY）に書く
        ↓ 変更があったファイルだけを、記事とは別にコミットして push
[GitHubリポジトリ docs/data/] ──（raw.githubusercontent.com・認証なし）──→ [iOS アプリ]

[手動] terms_seed.yml → build_seed_terms.py → codex/terms-seed-<番号> ブランチ
[手動] backfill.yml   → backfill_bodies.py  → codex/backfill-<番号> ブランチ

─────────────────────────────────────────────────────────────

[cron-job.org] 固定ジョブ：毎日9:00 JST ──trigger(workflow_dispatch)──→ [remind.yml]
        ↓
[remind.py：FR-08] docs/data/{前日日付}.json の存在確認
        |
        ↓ 存在する場合のみ
[Discordチャンネル] 「昨日のダイジェストまだの方はこちら」1通のみ送信

─────────────────────────────────────────────────────────────

[cron-job.org] 固定ジョブ：毎週土曜12:00 JST ──trigger(workflow_dispatch)──→ [weekly.yml]
        ↓
[weekly_digest.py：FR-09] docs/data/index.json 経由で直近7日分の digests を抽出し、対応する docs/data/{file}.json を集計
        |
        ↓
[Discordチャンネル] 週間サマリー（件数・カテゴリ内訳・注目記事トップ5）
```

### 処理の補足

| 処理 | 使用API / ライブラリ | 認証方式 |
|---|---|---|
| HN記事取得 | Firebase REST API（`GET topstories.json` → 各 `GET {id}.json`） | 不要 |
| Reddit記事取得 | Reddit RSS（`GET /r/{sub}/top/.rss?t=day` → feedparser） | 不要（browser風User-Agent必須。.jsonはBotブロック） |
| RSS取得 | `feedparser.parse(url)` | 不要 |
| Zenn RSS取得 | `feedparser.parse(url)` | 不要 |
| はてブ取得 | `GET https://b.hatena.ne.jp/hotentry/it.rss`（feedparser・hatena:bookmarkcount） | 不要 |
| Gemini API呼び出し | `genai.Client(api_key=...).models.generate_content(model='gemini-3.5-flash-lite', ...)` | `GEMINI_API_KEY`（環境変数） |
| Discord通知 | `requests.post(DISCORD_WEBHOOK_URL, json=payload)` | `DISCORD_WEBHOOK_URL`（環境変数） |
| iPhone への通知（FR-13） | `curl --http2` で `POST https://api.sandbox.push.apple.com/3/device/{宛先}`。トークン（JWT、ES256）は `openssl` で署名する | `APNS_KEY`・`APNS_KEY_ID`・`APNS_TEAM_ID`・`APNS_TOPIC`・`APNS_DEVICE_TOKEN`（環境変数） |
| GitHubコミット | `git add / commit / push`（GitHub Actions内） | `GITHUB_TOKEN`（Actions自動提供） |
| 設定読み込み（FR-06） | `config_loader.load_config()`（ローカルの `config/config.json` を読む） | 不要（チェックアウト済みファイル） |
| 設定更新（FR-06） | ブラウザから `GET/PUT https://api.github.com/repos/{owner}/{repo}/contents/config/config.json` | GitHub PAT（`localStorage` に保存。`repo` スコープ） |
| 既読管理（FR-07） | ブラウザの `localStorage.getItem/setItem('neura_read_articles')` | 不要（サーバー通信なし） |
| リマインド送信（FR-08） | `requests.post(DISCORD_WEBHOOK_URL, json=payload)` | `DISCORD_WEBHOOK_URL`（環境変数。notify.pyと共用） |
| 週次ダイジェスト送信（FR-09） | `requests.post(DISCORD_WEBHOOK_URL, json=payload)` | `DISCORD_WEBHOOK_URL`（環境変数。notify.pyと共用） |
| 出典の取得（FR-10） | `fetch_public_bytes`（公開IP限定）＋ `trafilatura`。記事の用語は Wikipedia API | 不要 |
| README・ライセンスの取得（FR-11） | `GET https://api.github.com/repos/{owner}/{name}/readme`・`/license` | `GITHUB_TOKEN`（`learn.py`） |
| iOSアプリのデータ取得 | `GET https://raw.githubusercontent.com/kenta2107sub-star/neura/main/docs/data/…` | 不要（公開リポジトリ） |

> Webサイト（GitHub Pages）とDiscord通知は現在も稼働している。iOSアプリの動作確認後に停止する予定（`neura_ios_design.md` 7-11）。

---

## ディレクトリ構成

```
neura/                                    ← プロジェクトルート
├── .github/
│   └── workflows/
│       ├── daily.yml                     # cron-job.orgからのworkflow_dispatchで起動。全スクリプトを順番に呼び出す（`schedule:`ブロックなし）
│       ├── remind.yml                    # FR-08：cron-job.orgの固定ジョブ（毎日9:00 JST）から起動。remind.pyを実行
│       ├── weekly.yml                    # FR-09：cron-job.orgの固定ジョブ（毎週土曜12:00 JST）から起動。weekly_digest.pyを実行
│       ├── terms_seed.yml                # FR-10：手動。基礎リストの出典の確認と解説の作成
│       └── backfill.yml                  # FR-12：手動。過去の空の本文の補完
├── config/
│   ├── config.json                       # FR-06：収集設定（ソース・キーワード・Geminiプロンプト・notify_schedules）。デフォルト値を同梱し、設定画面から GitHub API で更新する
│   └── terms_seed.json                   # FR-10：基礎リスト60項目（名前・分野・順番・出典URL）
├── scripts/
│   ├── schemas.py                        # Python TypedDict共通型定義（AppConfig・CollectedArticle・Article・DailyDigest・DigestIndex）※標準ライブラリ types との衝突回避のため types.py としない
│   ├── config_loader.py                  # FR-06：config/config.json を読み込む。不在/破損時はデフォルト値を返す。collect.py・summarize.py から使用
│   ├── collect.py                        # FR-01：config の sources/keywords を読み、全ソースから並列取得・フィルタ・重複排除
│   ├── summarize.py                      # FR-02：config の gemini_prompt/genres を読み、Gemini Flash APIで日本語要約・カテゴリ分類・ジャンル絞込み
│   ├── notify.py                         # FR-03：Discord Webhookでサマリー送信（key_points・6000字切り詰め対応）
│   ├── archive.py                        # FR-04：JSONファイル生成・index.json更新・gitコミット
│   ├── push.py                           # FR-13：記事のタイトルを iPhone のアプリに通知
│   ├── remind.py                         # FR-08：前日データの存在確認・未読リマインド送信
│   ├── weekly_digest.py                  # FR-09：直近7日分の集計・週次サマリー送信
│   ├── gemini_client.py                  # モデル名・JSON生成・上限の検知・呼び出し回数の管理
│   ├── terms_store.py                    # FR-10：terms.json の読み書き・規則の検査・重複の判定
│   ├── term_builder.py                   # FR-10：出典の取得・解説の作成・引用の検査
│   ├── build_seed_terms.py               # FR-10：基礎リストの一括作成（手動）
│   ├── article_terms.py                  # FR-10：当日の記事から用語を1つ追加
│   ├── oss_enricher.py                   # FR-11：OSSの使い方を追加
│   ├── learn.py                          # FR-10・FR-11：毎日の学習データ処理をまとめて実行
│   ├── backfill_bodies.py                # FR-12：過去の空の本文の補完（手動）
│   └── report_format.py                  # 実行の概要（Markdown）とログに出す外部の文章の無害化
├── docs/
│   ├── index.html                        # FR-05/FR-06/FR-07：GitHub Pagesで配信するアーカイブサイト＋設定画面＋既読管理（1ファイル完結）
│   └── data/
│       ├── index.json                    # 日付×時刻ごとのdigestメタ情報一覧（降順・全件、各エントリが`file`キーで対応する日次JSONファイル名を持つ）
│       ├── terms.json                    # FR-10：用語データ（基礎リストの作成で作られる。その後、記事の用語を毎日加える）
│       └── {YYYY-MM-DD}_{HH}.json       # 日次記事データ（1配信スロットごとに1ファイル。Actions実行ごとに自動生成）
├── requirements.in                       # 直接依存の定義
├── requirements.txt                      # ハッシュ付き完全ロック
├── .env.example                          # 環境変数テンプレート（コミット対象）
└── README.md
```

### 各ファイルの責務

| ファイル | 責務 |
|---|---|
| `.github/workflows/daily.yml` | cron-job.orgからの`workflow_dispatch`で起動。Python環境セットアップ・`collect.py`→`summarize.py`→`notify.py`→`archive.py`→`push.py`→`learn.py` の順次実行、Pages のデプロイの監視、シークレット注入を担う |
| `.github/workflows/remind.yml` | FR-08：cron-job.orgの固定ジョブ（毎日9:00 JST）からの`workflow_dispatch`で起動。Python環境セットアップ・`remind.py` の実行・シークレット注入を担う |
| `.github/workflows/weekly.yml` | FR-09：cron-job.orgの固定ジョブ（毎週土曜12:00 JST）からの`workflow_dispatch`で起動。Python環境セットアップ・`weekly_digest.py` の実行・シークレット注入を担う |
| `config/config.json` | FR-06の収集設定。`sources`・`keywords`・`gemini_prompt`・`notify_schedules`（`cron_job_id`含む）を保持。リポジトリにデフォルト値を同梱する。設定画面（`docs/index.html`）が GitHub Contents API 経由で直接更新する |
| `scripts/schemas.py` | Python TypedDictによる共通型定義。`AppConfig`・`CollectedArticle`・`Article`・`DailyDigest`・`DigestIndex` を定義し、全スクリプトからimportして使用する。※ファイル名を `types.py` にすると標準ライブラリ `types` を `sys.path[0]` でシャドーイングし依存ライブラリが壊れるため `schemas.py` とする |
| `scripts/config_loader.py` | `config/config.json` を読み込み `AppConfig` を返す。ファイル不在・JSONパース失敗時はデフォルト値を返す（`[WARN]` ログ）。`collect.py`・`summarize.py` から使用する |
| `scripts/collect.py` | `config_loader` で設定を読み、`sources`（有効なもののみ・`type`でパーサ振分け）・`keywords` に従って全ソースへ並列HTTPリクエスト・AIキーワードフィルタ・重複URL排除・上位20件の選定（スコア系14件＋日付系6件）・`trafilatura` による本文テキスト取得。結果を `/tmp/neura_collected.json` に書き出して次スクリプトに渡す |
| `scripts/summarize.py` | `collect.py` の出力を受け取り Gemini Flash API を2段階で呼び出す。Stage 1: 冒頭700文字で最大10件を選定（URLリスト返却）。Stage 2: 選定記事のみ `config.gemini_prompt` で翻訳・要約・カテゴリ・重要度・`key_points`を生成。スロット設定のジャンルフィルタ・件数上限を適用して `/tmp/neura_summarized.json` に保存 |
| `scripts/notify.py` | `summarize.py` の出力をDiscord Embed形式（`key_points`箇条書き含む）に変換してWebhook POSTする。全embed合計が6,000字を超える場合は`importance`昇順に`key_points`を削って調整する。エラー時はログ出力のみ |
| `scripts/archive.py` | `summarize.py` の出力を `docs/data/{date}_{hour}.json`（JST時刻付き。1配信スロット1ファイル）に書き出し・`index.json` を全日次JSONから作り直し・`git commit & push` する |
| `scripts/push.py` | FR-13：`summarize.py` の出力から記事のタイトルを取り出し、APNs へ1通送る。署名は `openssl`、通信は `curl` に任せ、Pythonの依存は増やさない。設定がなければ送らない |
| `scripts/remind.py` | FR-08：JST基準の前日日付で `docs/data/index.json` の `digests` に前日分のエントリが存在するか確認し、存在する場合のみDiscordへ簡易リマインド1通をPOSTする |
| `scripts/weekly_digest.py` | FR-09：`docs/data/index.json` からJST基準で直近7日分の `digests` エントリを抽出し、各 `file` キーが指す `docs/data/{file}.json` を集計して件数・カテゴリ内訳・`importance`上位5件をDiscord Embedで送信する |
| `scripts/gemini_client.py` | モデル名 `gemini-3.5-flash-lite`、JSONの生成、HTTP 429の検知（`QuotaExceeded`）、1回の実行で使える呼び出し回数（`CallBudget`）、`</資料>` の除去 |
| `scripts/terms_store.py` | `docs/data/terms.json` の読み書き、項目の規則の検査、名前の重複の判定 |
| `scripts/term_builder.py` | 出典の取得、解説の作成、引用が出典にあることの検査。同じ名前の別のものを扱う出典の除外 |
| `scripts/build_seed_terms.py` | `config/terms_seed.json` の出典の確認と解説の作成。1件ごとに保存する |
| `scripts/article_terms.py` | 当日の記事から用語の候補を選び、合格した1語を加える |
| `scripts/oss_enricher.py` | 対象の記事の判定、README・ライセンスの取得、READMEにあるコマンドだけを残した使い方の作成 |
| `scripts/learn.py` | 当日の最新の配信ファイルに対して用語とOSSの処理を実行し、結果を実行の概要に書き、変更したファイルだけをコミットする。`terms.json` がなければ用語の処理は待つ |
| `scripts/backfill_bodies.py` | 過去の空の `translation_ja` を補う |
| `.github/workflows/terms_seed.yml`・`backfill.yml` | 手動起動。結果は実行ごとの `codex/*` ブランチへ push する |
| `config/terms_seed.json` | 基礎リスト60項目 |
| `docs/index.html` | GitHub Pagesで配信する静的サイト本体。SCR-01（月別折りたたみ一覧）・SCR-02（日次詳細・全文翻訳展開・既読管理）・SCR-03（キーワード検索・既読管理）をバニラJSで実装。既読状態は`localStorage`の`neura_read_articles`キーで管理する（FR-07）。markdownレンダリング・シンタックスハイライトもインライン実装（外部CDN不使用） |
| `docs/data/index.json` | 日付×時刻ごとのdigestメタ情報（`date`・`time`・`file`・`count`・`categories`・`titles`）を降順配列で保持。`archive.py` が全日次JSONから毎回作り直す。件数の上限はない |
| `docs/data/{YYYY-MM-DD}_{HH}.json` | 1配信スロット分の記事データ。`archive.py` が生成。GitHub Pagesから直接fetchされる |
| `requirements.in` | `aiohttp`・`feedparser`・`trafilatura`・`google-genai`・`requests` の直接依存と正確なバージョンを定義する。依存更新時はこのファイルを変更する |
| `requirements.txt` | `uv pip compile requirements.in --generate-hashes --output-file requirements.txt` で生成するハッシュ付き完全ロック。推移依存を含め、実行環境とCIは `pip install --require-hashes -r requirements.txt` で導入する |
| `.env.example` | 環境変数テンプレート。実際の値は入れずにGitにコミットする |

---

## 環境変数

```bash
# .env.example

# Gemini API
GEMINI_API_KEY=your_gemini_api_key_here    # Gemini Flash API認証キー

# Discord
DISCORD_WEBHOOK_URL=https://discord.com/api/webhooks/...    # DiscordチャンネルのWebhook URL

# iPhone への通知（任意。5つそろったときだけ送る）
APNS_KEY=            # 通知用の鍵（.p8 ファイルの中身。BEGIN と END の行も含める）
APNS_KEY_ID=         # 鍵の番号（10文字）
APNS_TEAM_ID=        # Apple Developer のチームID（10文字）
APNS_TOPIC=          # アプリの識別名
APNS_DEVICE_TOKEN=   # iPhone の宛先（アプリの設定の「宛先をコピー」）

# GITHUB_TOKEN はGitHub Actionsが自動提供するため定義不要
# （git push と、learn.py の GitHub API 呼び出しに使う）
```

### 環境変数の取得場所

| 環境変数 | 取得場所 |
|---|---|
| `GEMINI_API_KEY` | Google AI Studio（aistudio.google.com）→ 「Get API key」→ 「Create API key」 |
| `DISCORD_WEBHOOK_URL` | Discord → 対象チャンネル → チャンネル編集 → 「連携サービス」→「ウェブフック」→「新しいウェブフック」→「ウェブフックURLをコピー」 |
| `APNS_` で始まる5つ | `neura_setup.md` 6章 |

### GitHub Actionsシークレットへの登録方法

`GEMINI_API_KEY` と `DISCORD_WEBHOOK_URL` はGitHub Actionsのシークレットとして登録する（`.env` ファイルは使用しない）。

```
GitHubリポジトリ → Settings → Secrets and variables → Actions → New repository secret
  - Name: GEMINI_API_KEY       / Secret: {取得したAPIキー}
  - Name: DISCORD_WEBHOOK_URL  / Secret: {取得したWebhook URL}
```

iPhone への通知を使うときは、`APNS_` で始まる5つも同じ場所に登録する（`neura_setup.md` 6章）。

---

## GitHub Actions ワークフロー定義

### `daily.yml` の骨格

`schedule:` トリガーは持たない。cron-job.orgが `notify_schedules` の有効スロット数分、正確なJST時刻に `workflow_dispatch` を叩く方式。

```yaml
name: Neura Daily Digest

on:
  workflow_dispatch:   # cron-job.org から正確な時刻にトリガーする

jobs:
  daily-digest:
    runs-on: ubuntu-latest
    permissions:
      contents: write        # git push のために必要
      actions: write         # Pages デプロイ失敗時の再実行トリガーに必要

    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
        with:
          token: ${{ secrets.GITHUB_TOKEN }}

      - uses: actions/setup-python@a26af69be951a213d495a4c3e4e4022e16d87065 # v5.6.0
        with:
          python-version: '3.11'
          cache: 'pip'

      - name: Install dependencies
        run: pip install --require-hashes -r requirements.txt

      - name: Collect articles (FR-01)
        run: python scripts/collect.py

      - name: Summarize with Gemini (FR-02)
        env:
          GEMINI_API_KEY: ${{ secrets.GEMINI_API_KEY }}
        run: python scripts/summarize.py

      - name: Notify Discord (FR-03)
        continue-on-error: true   # Discord失敗でもarchive.pyを必ず実行する
        env:
          DISCORD_WEBHOOK_URL: ${{ secrets.DISCORD_WEBHOOK_URL }}
        run: python scripts/notify.py

      - name: Archive to GitHub Pages (FR-04)
        run: python scripts/archive.py

      - name: Notify iPhone (FR-13)
        continue-on-error: true
        timeout-minutes: 3
        env:
          APNS_KEY: ${{ secrets.APNS_KEY }}
          # APNS_KEY_ID・APNS_TEAM_ID・APNS_TOPIC・APNS_DEVICE_TOKEN も同じ形
        run: python scripts/push.py

      - name: Add learning data (terms and OSS)
        continue-on-error: true   # 失敗しても配信は成功にする
        timeout-minutes: 25
        env:
          GEMINI_API_KEY: ${{ secrets.GEMINI_API_KEY }}
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
        run: python scripts/learn.py

      - name: Retry Pages deployment if it fails
        continue-on-error: true
        env:
          GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}
        run: |
          # リモートにある最後のコミット（origin/$BRANCH）の Pages デプロイを監視し、
          # 失敗時はrerunする（詳細は daily.yml 実物を参照）
```

### `remind.yml` の骨格（FR-08・新規）

cron-job.orgの固定ジョブ（毎日9:00 JST）から `workflow_dispatch` で起動する。`notify_schedules` の設定変更とは独立しており、設定画面での編集対象外。

```yaml
name: Neura Unread Reminder

on:
  workflow_dispatch:   # cron-job.org の固定ジョブ（毎日9:00 JST）からトリガーする

jobs:
  remind:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2

      - uses: actions/setup-python@a26af69be951a213d495a4c3e4e4022e16d87065 # v5.6.0
        with:
          python-version: '3.11'
          cache: 'pip'

      - name: Install dependencies
        run: pip install --require-hashes -r requirements.txt

      - name: Send unread reminder (FR-08)
        env:
          DISCORD_WEBHOOK_URL: ${{ secrets.DISCORD_WEBHOOK_URL }}
        run: python scripts/remind.py
```

### `weekly.yml` の骨格（FR-09・新規）

cron-job.orgの固定ジョブ（毎週土曜12:00 JST）から `workflow_dispatch` で起動する。

```yaml
name: Neura Weekly Digest

on:
  workflow_dispatch:   # cron-job.org の固定ジョブ（毎週土曜12:00 JST）からトリガーする

jobs:
  weekly-digest:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2

      - uses: actions/setup-python@a26af69be951a213d495a4c3e4e4022e16d87065 # v5.6.0
        with:
          python-version: '3.11'
          cache: 'pip'

      - name: Install dependencies
        run: pip install --require-hashes -r requirements.txt

      - name: Send weekly digest (FR-09)
        env:
          DISCORD_WEBHOOK_URL: ${{ secrets.DISCORD_WEBHOOK_URL }}
        run: python scripts/weekly_digest.py
```

### `terms_seed.yml`・`backfill.yml`（手動）

どちらも `workflow_dispatch` のみで、cron-job.org には登録しない。入力値はシェルの文字列に埋め込まず、環境変数で渡す。

| ワークフロー | 入力（既定値） | 結果の置き場所 |
|---|---|---|
| `terms_seed.yml`（Neura Terms Seed） | `mode`（`check-sources`／`build`、既定 `check-sources`）、`limit`（10）、`ids`（空）、`ref`（`main`） | 報告は実行の概要とartifact `terms-seed-report`。`build` で変更があれば `codex/terms-seed-<run_id>` ブランチ |
| `backfill.yml`（Neura Backfill Bodies） | `limit`（10）、`dry_run`（有効） | 報告は実行の概要。`dry_run` を外し、変更があれば `codex/backfill-<run_id>` ブランチ |

同じ実行を再実行した場合は、ブランチ名の末尾に試行番号が付く。`GEMINI_API_KEY` は、`terms_seed.yml` では `build` のときだけ渡す。

> 5つのワークフローはいずれも `workflow_dispatch` のみを持つため、GitHubのActionsタブから手動実行できる。失敗した日をやり直すときは、「Run workflow」で新しく実行する。「Re-run jobs」は元の古いコミットを取り出すため、push で競合する。手動ワークフローの「Run workflow」は、ファイルが `main` に入ってから表示される。
