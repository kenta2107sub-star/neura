# Neura — AI Daily Digest

> 毎日定刻に AI ニュースを自動収集・要約して Discord に通知し、GitHub Pages でアーカイブするシステム。月額費用ゼロで運用できる。
>
> iOS アプリ向けに、AI 用語の解説と OSS の使い方も作る。Web サイトと Discord 通知は現在も稼働しており、今後停止する予定。

---

## 目次

- [概要](#概要)
- [機能](#機能)
- [技術スタック](#技術スタック)
- [セットアップ](#セットアップ)
- [使い方](#使い方)
- [学習データと手動ワークフロー](#学習データと手動ワークフロー)
- [依存関係の更新](#依存関係の更新)
- [ディレクトリ構成](#ディレクトリ構成)
- [環境変数](#環境変数)

---

## 概要

Neura は GitHub Actions を起点に、Hacker News・はてなブックマーク・各種 RSS フィード（9 ソース）から AI 関連記事を 1 日最大 3 回自動収集するシステムです。Gemini Flash API で日本語要約・カテゴリ分類・重要度スコアリングを行い、Discord に通知します。収集結果は GitHub Pages 上のアーカイブサイトにも自動保存されます。

前日の配信を見逃した場合は翌朝リマインドが届き、週1回のまとめ配信もあります。

記事の保存後には、学習データ（当日の記事から選んだ用語1つと、OSS を扱う記事の使い方）を追加します。これらは iOS アプリで読むためのもので、Web サイトと Discord には出しません。アプリのコードは [`ios/`](ios/) にあります。App Store では配布せず、Mac の Xcode でビルドして自分の iPhone に入れて使います。手順は [`ios/README.md`](ios/README.md)、仕様は [`design/neura_ios_design.md`](design/neura_ios_design.md) を参照してください。

> 学習データの追加と iPhone への通知は、毎日の配信で動いています。2026-12-26〜31 の6回で、通知は毎回送信に成功し、用語を5語、OSS の使い方を2件追加しました。過去の本文を補う「Neura Backfill Bodies」は、書き込みのない試し実行（dry run）までの確認です。

ブラウザ上の設定画面（GitHub Contents API 連携）から収集ソース・キーワード・実行スケジュール（最大 3 スロット）をいつでも変更できます。

**アーカイブサイト：** `https://{GitHubユーザー名}.github.io/neura/`

---

## 機能

- **AIニュース収集**：Hacker News / TechCrunch AI / MIT Technology Review AI / Google AI Blog / MIT News AI / Zenn / Qiita / ITmedia AI+ / はてなブックマーク（9 ソース）から AI 関連記事を並列取得。設定したRSSはHTTPSかつ公開IPアドレスへの接続だけを受け付けます
- **日本語要約・分類**：Gemini API（`gemini-3.5-flash-lite`）で日本語タイトル・要約・伝えたいこと（key_points）・日本語でまとめた本文・カテゴリ（ニュース / 研究 / 活用事例 / ツール）・重要度を自動生成。AIの返したURLは収集済み記事と照合してから公開します。本文を取得できたのに全文翻訳が空の記事は、その記事だけを1回作り直します。作り直しの前に結果を保存し、開始から5分を過ぎたら新しい作り直しは始めません
- **用語データ**：出典を取得し、その本文にある文を引用できた解説だけを `docs/data/terms.json` に保存します。同じ名前の別のもの（例：言語モデルの Mamba とヘビのマンバ）を扱う出典は使わず、保存するのは引用した出典だけです。基礎リスト60項目は手動で作ります。`terms.json` ができた後は、当日の記事からも1日1語まで追加します
- **OSS の使い方**：記事の URL が GitHub のリポジトリを指すか、「ツール」「活用事例」の記事がリポジトリにリンクしていて名前がタイトルに含まれる場合に、README とライセンスから使い方を作ります。README は GitHub が描画した HTML で取得し、導入コマンドとコードは、1つのコードブロック（`<pre>`）の連続する行全体か、1つのインラインコード（`<code>`）全体と一致するものだけを残します。想定外のタグを含むコードは使いません
- **Discord 通知**：1 日最大 3 回、定刻に Webhook でダイジェストを配信。カテゴリバッジ・重要度・key_points 付きで、記事タイトルにメンション表記が含まれていても意図しないメンション通知は発生しません（6,000 字を超える場合は重要度の低い記事から自動調整）
- **iOS アプリ**：記事と用語を読み、1日1語を覚えて復習できます。復習・既読・お気に入りの記録は iPhone の中だけに保存します
- **iPhone への通知**：記事の保存後に、見出しの一覧を iOS アプリへプッシュ通知で送ります。60文字を超える見出しは縮めます。`APNS_` で始まる5つの Secrets を登録したときだけ動きます
- **既読管理**：ブラウザの `localStorage` に既読状態を記録し、読んだ記事をアーカイブサイト上で視覚的に区別
- **未読リマインド**：前日の配信を見ていない場合、翌朝 9 時に Discord へリマインドを送信
- **週次ダイジェスト**：毎週土曜 12 時に、直近 7 日分の件数サマリー・カテゴリ内訳・注目記事トップ 5 を配信
- **アーカイブサイト**：GitHub Pages で過去ダイジェストを日付別に閲覧可能。全文翻訳のモーダル表示・キーワード検索対応。翻訳内のHTMLは実行せず、文字列として表示します
- **ブラウザ設定画面**：GitHub Contents API 経由で収集ソース・キーワード・Gemini プロンプト・実行時刻（最大 3 スロット）を変更可能（PAT を localStorage に保存。cron-job.org 連携で時刻とスロットの有効 / 無効を自動同期）

---

## 技術スタック

| カテゴリ | 技術 |
|---|---|
| 言語 | Python 3.11 |
| 非同期 HTTP | aiohttp 3.14.3 |
| RSS 解析 | feedparser 6.0 |
| 本文抽出 | trafilatura 1.12.2 |
| AI 要約・解説 | Gemini API（`gemini-3.5-flash-lite`、無料枠 1 日 500 回。2026-12-23 に Google AI Studio で確認） |
| Discord 通知 | requests 2.33.0 |
| iOS アプリ | Swift 5.9 / SwiftUI / SwiftData（iOS 17 以降、Xcode 15.2 以降）。外部ライブラリは使わない |
| iPhone への通知 | APNs（`openssl` で署名し、`curl` の HTTP/2 で送信） |
| スケジューラ | GitHub Actions（`workflow_dispatch`）+ cron-job.org（無料の外部 cron。GitHub Actions の `schedule` は数時間遅延するため正確な時刻起動に使用） |
| フロントエンド | バニラ HTML/CSS/JS（1 ファイル完結） |
| ホスティング | GitHub Pages（`docs/` フォルダを配信） |
| データ保存 | JSON ファイル（Git リポジトリ内） |
| 依存管理 | `requirements.in` とハッシュ付き `requirements.txt` |

---

## セットアップ

### 前提条件

- Python 3.11 以上
- GitHub アカウント（パブリックリポジトリ + GitHub Pages が必要）
- Google アカウント（Gemini API キー取得用）
- Discord サーバーの管理者権限
- cron-job.org アカウント（無料。正確な時刻に GitHub Actions を起動するため）

### 1. リポジトリの準備

```bash
git clone https://github.com/{ユーザー名}/neura.git
cd neura
pip install --require-hashes --only-binary :all: -r requirements-build.txt
pip install --require-hashes --no-build-isolation -r requirements.txt
cp .env.example .env
# .env を編集して GEMINI_API_KEY・DISCORD_WEBHOOK_URL を記入する
```

### 2. 外部サービスの設定

| サービス | 手順 |
|---|---|
| **Gemini API キー** | [Google AI Studio](https://aistudio.google.com) → 「Get API key」→「Create API key」 |
| **Discord Webhook** | Discord チャンネル → チャンネル編集 → 「連携サービス」→「ウェブフックを作成」→ URL をコピー |
| **GitHub Pages** | Settings → Pages → Source: `main` / `/docs` |
| **GitHub Secrets** | Settings → Secrets → `GEMINI_API_KEY`・`DISCORD_WEBHOOK_URL` を登録 |
| **Workflow permissions** | Settings → Actions → General → 「Read and write permissions」 |
| **GitHub PAT** | Settings → Developer → Personal access tokens → scope: `repo`（設定画面から config.json を読み書きするために使用） |
| **cron-job.org** | `daily.yml`（通知スロット数分）・`remind.yml`（毎日 9:00 JST）・`weekly.yml`（毎週土曜 12:00 JST）宛に `workflow_dispatch` API を叩くジョブを作成 |

> 詳細な手順は [`design/neura_setup.md`](design/neura_setup.md) を参照してください。

### 3. 動作確認

```bash
# 収集スクリプト
python scripts/collect.py
# → /tmp/neura_collected.json が生成されれば OK

# 要約スクリプト（collect 実行後）
python scripts/summarize.py
# → /tmp/neura_summarized.json が生成されれば OK

# Discord 通知（summarize 実行後）
python scripts/notify.py
# → Discord に通知が届けば OK
```

`python scripts/learn.py` は当日の配信ファイルを読み、変更があると commit と push まで行います。手元で試すときは注意してください。

GitHub Actions での本番実行：リポジトリの **Actions** タブ → 「Neura Daily Digest」「Neura Unread Reminder」「Neura Weekly Digest」からそれぞれ「Run workflow」で手動実行できます。

---

## 依存関係の更新

`requirements.in` には直接使うパッケージだけを記載します。依存関係を追加・更新したら、`uv` でハッシュ付きの `requirements.txt` を作り直し、両方をコミットしてください。

```bash
uv pip compile requirements.in --generate-hashes --output-file requirements.txt
pip install --require-hashes -r requirements.txt
```

GitHub Actions でも同じハッシュ検証付きインストールを使います。`requirements.txt` だけを手で書き換えないでください。

`feedparser` が使う `sgmllib3k` はソース配布しかなく、インストール時にビルドが走ります。ビルドに使う `setuptools` もハッシュで検証するため、`requirements-build.txt` を先に入れてから、分離ビルドを使わずに `requirements.txt` を入れます。`setuptools` を更新するときは `requirements-build.in` の版を変えて作り直してください。

```bash
uv pip compile requirements-build.in --generate-hashes --python-version 3.11 --output-file requirements-build.txt
pip install --require-hashes --only-binary :all: -r requirements-build.txt
pip install --require-hashes --no-build-isolation -r requirements.txt
```

---

## 使い方

### アーカイブサイトの閲覧

`https://{ユーザー名}.github.io/neura/` を開くと、月別グループ化された日付カード一覧が表示されます。

- 日付カードをクリック → その日の記事一覧（カテゴリ・重要度付き）
- 「[+ 全文翻訳]」をクリック → 記事の要点（key_points）・日本語全文翻訳をモーダルで表示。開いた記事は既読として記録され、カードが薄く表示される
- キーワード入力 → 過去記事のフィルタリング

### 設定の変更

`https://{ユーザー名}.github.io/neura/?view=settings` を開き、GitHub の Owner / Repo / PAT を入力して設定画面にアクセスします。

- 収集ソースの有効 / 無効切り替え
- AIキーワードフィルタの編集
- Gemini プロンプトのカスタマイズ
- 実行スケジュールの変更（最大 3 スロット、JST 0〜23 時・ジャンル・通知件数を個別設定）
  - cron-job.org の API キー・ジョブ ID を設定すると、時刻とスロットの有効 / 無効が cron-job.org 側にも自動同期される。無効にしたスロットの対応ジョブは停止する（未連携の場合は cron-job.org の管理画面で手動更新が必要）
  - cron-job.org との同期に失敗した場合は、設定は保存済みでも外部ジョブは更新されない。API キーとジョブ ID を確認して、再度保存する

---

## 学習データと手動ワークフロー

### 毎日の処理

`daily.yml` は、収集 → 要約 → Discord 通知 → 保存（commit・push） → iPhone への通知 → `learn.py` → Pages のデプロイ監視の順に実行します。

- `learn.py` は当日の最新の配信ファイルに、用語（Gemini の呼び出し最大4回）と OSS の使い方（最大5回）を追加し、記事とは別にコミットします
- 用語は、基礎リストの `docs/data/terms.json` が `main` に入るまで追加しません（結果は `waiting_for_seed`）。OSS は動きます
- 候補ごとの結果と理由、採用した用語の引用と出典、OSS の結果は、ログと実行の概要（Summary）で確認できます
- 用語と OSS は独立しています。この手順が失敗してもワークフローは成功し、記事の配信には影響しません。用語で Gemini の上限に達した日は OSS を省きます
- 手順は25分で打ち切ります
- Pages の監視は、push できた最後のコミット（`origin/<ブランチ>`）を対象にします
- 失敗した日をやり直すときは、「Run workflow」で新しく実行してください。「Re-run jobs」は元の古いコミットを取り出すため、push で競合します

### モデルの指定

`gemini-2.5-flash` への要求は、2026-12-01 から自動で `gemini-3.5-flash-lite` に回されます（公式のリリースノートと廃止情報による）。指定を移行先にそろえ、`temperature` は送りません。

### 手動ワークフロー

| 名前 | 用途 | 主な入力 |
|---|---|---|
| Neura Backfill Bodies（`backfill.yml`） | 2026-12-01 以降の空の全文翻訳を補う | `limit`（既定10、古い順）、`dry_run`（既定は有効） |
| Neura Terms Seed（`terms_seed.yml`） | 基礎リストの出典の確認と解説の作成 | `mode`（`check-sources`／`build`）、`limit`、`ids`、`ref` |

`main` に反映する前に、確認専用のブランチで「Neura Daily Digest」を1回実行し、新しいモデルの結果を確認します。注意点と手順は [`design/neura_setup.md`](design/neura_setup.md) の5-0にあります。

最初は backfill を dry run、terms seed を `check-sources` で実行します。書き込んだ結果は実行ごとの新しい `codex/*` ブランチに置かれるので、確認してから `main` に反映します。手順は [`design/neura_setup.md`](design/neura_setup.md) の5章にあります。

### 解説の検査でわかること

検査が保証するのは、引用した文が取得した出典の本文にあることまでです。出典が同じ意味の用語を扱っているかは AI が判定しており、誤ることがあります。解説の意味の正しさや出典の信頼性は保証しません。使われる場面の例は AI が考えたもので、引用を求めていません。OSS の導入コマンドも、README にあることは確認しますが、安全かどうかは確認しません。

---

## ディレクトリ構成

```
neura/
├── .github/
│   └── workflows/
│       ├── daily.yml          # cron-job.orgからのworkflow_dispatchで起動。収集→要約→通知→アーカイブ→学習データ
│       ├── remind.yml         # 未読リマインド（毎日9:00 JST固定）
│       ├── weekly.yml         # 週次ダイジェスト（毎週土曜12:00 JST固定）
│       ├── terms_seed.yml     # 基礎リストの確認と作成（手動）
│       ├── backfill.yml       # 過去の全文翻訳の補完（手動）
│       └── ios.yml            # iOS アプリのビルドとテスト（ios/ を変えたとき）
├── config/
│   ├── config.json            # 収集設定（設定画面から GitHub API で更新）
│   └── terms_seed.json        # 用語の基礎リスト60項目
├── design/                    # 設計書
│   ├── neura_requirements.md
│   ├── neura_ios_design.md    # iOSアプリと学習データの設計
│   ├── plans/                 # 実装計画と引き継ぎ
│   ├── neura_architecture.md
│   ├── neura_basic_design.md
│   ├── neura_detailed_design.md
│   ├── neura_setup.md
│   └── neura_business.md
├── docs/
│   ├── index.html             # アーカイブサイト＋設定画面＋既読管理（1 ファイル完結）
│   └── data/
│       ├── index.json         # 全配信のメタ情報一覧（日付・時刻・件数・カテゴリ内訳）。全ファイルから作り直す
│       ├── terms.json         # 用語データ（基礎リストの作成で作られ、確認後に main に入れる）
│       └── {YYYY-MM-DD}_{HH}.json  # 配信スロットごとの日次記事データ
├── ios/                       # iOS アプリ（ビルドと導入の手順は ios/README.md）
│   ├── Neura/                 # 画面、個人の記録、通知の設定
│   ├── NeuraCore/             # データの取得・検索・復習などの処理
│   ├── NeuraNotification/     # 届いた通知に今日の用語を加える拡張機能
│   ├── NeuraTests/            # アプリの単体テスト
│   ├── NeuraUITests/          # 画面のテスト
│   ├── Config/                # ビルドの設定
│   ├── Neura.xcodeproj/       # Xcode のプロジェクト（tools/ のスクリプトで作る）
│   └── tools/                 # プロジェクトの作成、型の検査、シミュレーターのテスト
├── scripts/
│   ├── schemas.py             # 共通 TypedDict 型定義
│   ├── config_loader.py       # config.json 読み込み（デフォルト値フォールバック付き）
│   ├── collect.py             # 記事収集（並列 HTTP リクエスト）
│   ├── summarize.py           # Gemini Flash API による要約・分類（2段階呼び出し）
│   ├── notify.py              # Discord Webhook 通知
│   ├── archive.py             # JSON 保存・git コミット
│   ├── push.py                # iPhone への通知
│   ├── remind.py              # 未読リマインド送信
│   ├── weekly_digest.py       # 週次ダイジェスト送信
│   ├── gemini_client.py       # モデル名・JSON生成・呼び出し回数の管理
│   ├── terms_store.py         # 用語データの読み書きと検査
│   ├── term_builder.py        # 出典の取得・解説の作成・引用の検査
│   ├── build_seed_terms.py    # 基礎リストの一括作成
│   ├── article_terms.py       # 記事から用語を1つ追加
│   ├── oss_enricher.py        # OSSの使い方を追加
│   ├── learn.py               # 毎日の用語とOSSの処理
│   ├── backfill_bodies.py     # 過去の全文翻訳の補完
│   └── report_format.py       # 実行の概要とログに出す文章の無害化
├── tests/                     # Python pytest テストと Node.js 回帰テスト
├── .env.example               # 環境変数テンプレート
├── requirements.in            # 直接依存の定義
├── requirements.txt           # ハッシュ付き完全ロック
├── requirements-build.in      # sgmllib3k のビルドに使う setuptools の定義
├── requirements-build.txt     # 上記のハッシュ付きロック
└── README.md
```

---

## 環境変数

`.env` に以下を設定してください（GitHub Actions では Secrets として登録）。

| 変数名 | 必須 | 説明 | 取得場所 |
|---|---|---|---|
| `GEMINI_API_KEY` | ✅ | Gemini Flash API 認証キー | [Google AI Studio](https://aistudio.google.com) |
| `DISCORD_WEBHOOK_URL` | ✅ | Discord チャンネルの Webhook URL | Discord チャンネル設定 → 連携サービス |
| `APNS_KEY`・`APNS_KEY_ID`・`APNS_TEAM_ID`・`APNS_TOPIC`・`APNS_DEVICE_TOKEN` | — | iPhone への通知に使う。1つでも欠けていれば送らない | [`design/neura_setup.md`](design/neura_setup.md) 6章 |
| `GITHUB_TOKEN` | — | GitHub Actions が自動提供（定義不要）。git push と、`learn.py` が README・ライセンスを読むときに使う | — |

> `.env.example` にテンプレートがあります。PAT（設定画面用）・cron-job.org API キーは `.env` には記載せず、設定画面から入力して localStorage に保存します。
