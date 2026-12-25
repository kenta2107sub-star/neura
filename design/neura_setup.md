# セットアップガイド

> **プロジェクト名**：Neura
> **対象フェーズ**：Phase 1（MVP）のみ
> **このドキュメントの用途**：開発着手前の環境構築・各種サービスの設定手順をまとめたガイド。初回セットアップ時に上から順に実施する。
> **関連ドキュメント**：
> - `neura_requirements.md`（機能要件・非機能要件）
> - `neura_architecture.md`（技術スタック・システム構成・ディレクトリ構成・環境変数）
> - `neura_basic_design.md`（画面仕様・モック実装指示 ※セットアップ完了後に作成）

---

## ⚠️ 開発着手前チェックリスト

### 🔑 A. APIキー・認証情報の取得

| # | 確認項目 | 取得場所 | 環境変数名 | 完了 |
|---|---|---|---|---|
| A-1 | Gemini APIキーを取得済み | Google AI Studio（aistudio.google.com）→「Get API key」→「Create API key」 | `GEMINI_API_KEY` | [ ] |
| A-2 | Discord Webhook URLを取得済み | Discord → 対象チャンネル → チャンネル編集 → 「連携サービス」→「ウェブフック」→「新しいウェブフック」→「ウェブフックURLをコピー」 | `DISCORD_WEBHOOK_URL` | [ ] |

### 🎮 B. Discordサーバー・チャンネルの設定完了

| # | 確認項目 | 完了 |
|---|---|---|
| B-1 | Discordサーバーを新規作成済み | [ ] |
| B-2 | Neura通知用チャンネル（例：`#ai-news`）を作成済み | [ ] |
| B-3 | 対象チャンネルでWebhookを作成済み（A-2で取得） | [ ] |

> ⚠️ **B-3のWebhook作成が未完了だと、Discord通知（FR-03）が一切動作しない。**

### ☁️ C. GitHubリポジトリ・GitHub Pages・GitHub Actionsの設定完了

| # | 確認項目 | 完了 |
|---|---|---|
| C-1 | GitHubリポジトリ（`neura`）を新規作成済み | [ ] |
| C-2 | リポジトリの Settings → Pages → Source を「Deploy from a branch」・Branch `main` / `docs` フォルダに設定済み | [ ] |
| C-3 | リポジトリの Settings → Actions → General → Workflow permissions を「Read and write permissions」に設定済み（git pushのため） | [ ] |
| C-4 | `GEMINI_API_KEY` をGitHub Actionsシークレットに登録済み | [ ] |
| C-5 | `DISCORD_WEBHOOK_URL` をGitHub Actionsシークレットに登録済み | [ ] |
| C-6 | リポジトリが公開である（iOSアプリは認証なしで `docs/data/` を読む） | [ ] |

> ⚠️ **C-3の「Read and write permissions」が未設定だと、`archive.py` のgit pushが権限エラーで失敗し、アーカイブサイトが更新されない。**

> ⚠️ **C-4・C-5のシークレット未登録だと、GitHub Actions上でAPIキーが空になりGeminiとDiscordの両方が失敗する。**

### 🖥️ D. ローカル開発環境の準備

| # | 確認項目 | 完了 |
|---|---|---|
| D-1 | Python 3.11以上がインストール済み（`python --version` で確認） | [ ] |
| D-2 | リポジトリをクローン済み（`git clone` で確認） | [ ] |
| D-3 | `.env.example` をコピーして `.env` を作成済み | [ ] |
| D-4 | `.env` にA欄の全環境変数（`GEMINI_API_KEY`・`DISCORD_WEBHOOK_URL`）を記載済み | [ ] |
| D-5 | `pip install -r requirements.txt` が完了済み | [ ] |
| D-6 | `python scripts/collect.py` を実行してエラーなく記事リストが出力されることを確認済み | [ ] |

---

### ✅ 着手OKの条件

**上記 A〜D の全項目が完了してから、実装を開始すること。**

---

## 1. Gemini APIキーの取得手順

1. [Google AI Studio](https://aistudio.google.com) にGoogleアカウントでログインする
2. 左メニューの **「Get API key」** をクリックする
3. **「Create API key」** → プロジェクトを選択（または「Create API key in new project」）する
4. 生成されたAPIキーをコピーする → `GEMINI_API_KEY` として保存する

> ⚠️ APIキーはページを閉じると再表示できない場合がある。必ずコピー直後に安全な場所に保存すること。

**無料枠の確認：**
- [Google AI Studio](https://aistudio.google.com) で、`gemini-3.5-flash-lite` の自分の上限を確認する
- 2026-12-23にユーザーが確認した値は、1日500回（RPD）。毎分の上限とリセットの時刻は未確認
- 毎日の呼び出しは通常4〜9回。内訳と最大値は `neura_business.md` 4章を参照
- 有料枠には切り替えない

---

## 2. Discordサーバー・Webhook URLの設定手順

### 2-1. サーバーの新規作成

1. Discordを開き、左サイドバーの **「＋」（サーバーを追加）** をクリックする
2. **「オリジナルを作成」** → **「自分と友達のため」** を選択する
3. サーバー名（例：`Neura`）を入力して **「新規作成」** をクリックする

### 2-2. 通知チャンネルの作成

1. 左サイドバーの **「テキストチャンネル」** 横の **「＋」** をクリックする
2. チャンネル名を `ai-news` と入力して **「チャンネルを作成」** をクリックする

### 2-3. Webhook URLの取得

1. `#ai-news` チャンネルを右クリック → **「チャンネルの編集」** をクリックする
2. 左メニューの **「連携サービス」** → **「ウェブフックを作成」** をクリックする
3. Webhookの名前を `Neura Bot` に変更する（任意）
4. **「ウェブフックURLをコピー」** をクリックする → `DISCORD_WEBHOOK_URL` として保存する

---

## 3. GitHubリポジトリ・GitHub Pages・シークレットの設定手順

### 3-1. リポジトリの作成

1. [GitHub](https://github.com/new) で新規リポジトリを作成する
   - Repository name：`neura`
   - Visibility：`Public`（iOSアプリが認証なしで `docs/data/` を読み、無料のGitHub Pagesも公開リポジトリが前提。秘密情報はコミットしない）
   - 「Add a README file」にチェックを入れる
2. **「Create repository」** をクリックする

### 3-2. GitHub Pages の設定

1. リポジトリの **Settings** タブをクリックする
2. 左メニューの **「Pages」** をクリックする
3. **Source** を **「Deploy from a branch」** に設定する
4. **Branch** を **`main`** / フォルダを **`/docs`** に設定する
5. **「Save」** をクリックする

> 設定後、数分でサイトURLが `https://{GitHubユーザー名}.github.io/neura/` として発行される。

### 3-3. Workflow permissions の設定

1. リポジトリの **Settings** → 左メニューの **「Actions」** → **「General」** をクリックする
2. **「Workflow permissions」** セクションで **「Read and write permissions」** を選択する
3. **「Save」** をクリックする

### 3-4. シークレットの登録

1. リポジトリの **Settings** → **「Secrets and variables」** → **「Actions」** をクリックする
2. **「New repository secret」** をクリックして以下を登録する：

| Name | Secret |
|---|---|
| `GEMINI_API_KEY` | 手順1で取得したGemini APIキー |
| `DISCORD_WEBHOOK_URL` | 手順2で取得したDiscord Webhook URL |

iPhone への通知を使うときは、`APNS_` で始まる5つも登録する（6章）。

`GITHUB_TOKEN` は自動提供されるため登録しない。git push のほか、`learn.py` がREADMEとライセンスを読むときに使う。

### 3-5. GitHub PAT の発行（設定画面用 / FR-06）

設定画面（SCR-04）から収集設定（ジャンル・ソース・キーワード・Geminiプロンプト）を編集・保存するために、GitHub Personal Access Token（PAT）を発行する。**Secretsには登録せず、設定画面で入力してブラウザの localStorage に保存する。**

1. [GitHub → Settings → Developer settings → Personal access tokens](https://github.com/settings/tokens) を開く
2. **Tokens (classic)** → **「Generate new token (classic)」** をクリックする
   - Note：`neura-settings`
   - Expiration：**No expiration**（無期限。失効時は再発行する）
   - Select scopes：**`repo`** にチェック（Contents の読み書きに必要）、**`workflow`** にチェック（`.github/workflows/daily.yml` の更新に必要）
3. **「Generate token」** をクリックし、表示された `ghp_...` をコピーする（再表示されないため必ず控える）
4. 公開サイトの設定画面（`https://{ユーザー名}.github.io/neura/?view=settings`）を開き、Owner / Repo / PAT を入力して保存する

> ⚠️ PATはGitHubリポジトリのコード（`index.html` 等）には絶対に書き込まない。設定画面からの入力のみとする。
> ⚠️ 紛失・漏洩時は GitHub の Personal access tokens 画面から該当トークンを **Revoke** して再発行する。

---

## 4. ローカル開発・動作確認手順

```bash
# 1. リポジトリのクローン
git clone https://github.com/<your-account>/neura.git
cd neura

# 2. 依存パッケージのインストール
pip install -r requirements.txt

# 3. 環境変数の設定
cp .env.example .env
# .env をエディタで開き、以下を記入する：
#   GEMINI_API_KEY=<取得したAPIキー>
#   DISCORD_WEBHOOK_URL=<取得したWebhook URL>

# 4. 収集スクリプトの単体確認
python scripts/collect.py
# → [INFO] ログが表示され、/tmp/neura_collected.json が生成されればOK
cat /tmp/neura_collected.json | python -m json.tool | head -40
# → title・url・source・score・published_at・body_text を含む記事リストが確認できればOK

# 5. 要約スクリプトの単体確認（手順4の後に実行）
python scripts/summarize.py
# → [INFO] ログが表示され、/tmp/neura_summarized.json が生成されればOK
cat /tmp/neura_summarized.json | python -m json.tool
# → title_ja・summary_ja・translation_ja・category・importance を含むJSON（最大15件）が確認できればOK

# 6. Discord通知の単体確認（手順5の後に実行）
python scripts/notify.py
# → Discordの #ai-news チャンネルに「🧠 Neura Daily」メッセージが届けばOK

# 7. アーカイブの単体確認（手順5の後に実行）
python scripts/archive.py
# → docs/data/{today}.json と docs/data/index.json が生成されればOK
ls docs/data/

# 8. GitHub Actions の手動実行テスト
# GitHubリポジトリ → Actions タブ → 「Neura Daily Digest」→「Run workflow」
# → 全ステップがグリーンになればOK（Notify Discordがyellow/スキップでもarchiveが緑ならOK）
```

### 動作確認チェック

| # | 対応FR | 確認内容 | 期待結果 |
|---|---|---|---|
| 1 | FR-01 | `python scripts/collect.py` を実行する | `[INFO]` ログが出力され、`/tmp/neura_collected.json` が生成される。各記事に `title`・`url`・`source`・`score`・`published_at`・`body_text` が含まれる |
| 2 | FR-01（異常系） | ネットワークを切断した状態で `python scripts/collect.py` を実行する | `[WARN] {ソース名} timeout` のログが出力され、取得できたソースの記事のみで処理が続行される |
| 3 | FR-01（異常系） | 全ソースがタイムアウトする状況を再現する（ネットワーク完全遮断） | `[ERROR]` ログが出力されてスクリプトが終了する |
| 4 | FR-02 | `python scripts/summarize.py` を実行する（FR-01の出力が存在する状態） | `[INFO]` ログが出力され、`/tmp/neura_summarized.json` が生成される。各記事に `title_ja`・`summary_ja`・`translation_ja`・`category`・`importance` が含まれる |
| 5 | FR-02（異常系） | `GEMINI_API_KEY` を空にして `python scripts/summarize.py` を実行する | `[ERROR] GEMINI_API_KEY is not set` がログ出力されてスクリプトが終了する |
| 6 | FR-03 | `python scripts/notify.py` を実行する（FR-02の出力が存在する状態） | Discordの `#ai-news` チャンネルに `🧠 Neura Daily — {今日の日付}（{件数}件）` のメッセージが届く。各記事にカテゴリバッジ・タイトル・要約・URLリンクが含まれる |
| 7 | FR-03（異常系） | `DISCORD_WEBHOOK_URL` を空にして `python scripts/notify.py` を実行する | `[ERROR] DISCORD_WEBHOOK_URL is not set` がログ出力されてスクリプトが終了する |
| 8 | FR-04 | `python scripts/archive.py` を実行する（FR-02の出力が存在する状態） | `docs/data/{today}.json` が新規作成され、`docs/data/index.json` に今日の日付が追加される |
| 9 | FR-05（正常系） | `docs/index.html` をブラウザで開く（またはGitHub Pages URLにアクセスする） | ホーム画面（SCR-01）に日付カード一覧が表示される |
| 10 | FR-05（正常系） | SCR-01の日付カードをクリックする | 日次詳細画面（SCR-02）に切り替わり、その日の記事一覧がカード形式で表示される |
| 11 | FR-05（異常系） | URLパラメータに存在しない日付（例：`?date=2000-01-01`）を指定してアクセスする | 「指定した日付のデータが見つかりません。」と表示される |
| 12 | GitHub Actions | GitHubリポジトリ → Actions → 「Neura Daily Digest」→「Run workflow」で手動実行する | 全ステップがグリーンになり、Discordに通知が届き、`docs/data/` に新しいJSONファイルがコミットされる |
| 13 | FR-10・FR-11 | 手順12の実行ログの「Add learning data」を見る（`continue-on-error` のため、緑でも中の `[WARN]` を確認する） | `[INFO]  learn: 用語 …` と `[INFO]  learn: OSS …件` が出る。`docs/data/terms.json` が `main` に入るまでは、用語は `waiting_for_seed` が正しい。実行の概要に、候補・引用・OSSの結果が出る。追加があれば `chore: add learning data …` のコミットがある |
| 14 | FR-12 | 「Neura Backfill Bodies」を `dry_run` 有効で実行する | 書き込まれず、実行の概要に記事ごとの結果の表が出る |
| 15 | FR-10 | 「Neura Terms Seed」を `check-sources` で実行する | 実行の概要とartifactに、出典ごとのok/failedと字数が出る |
| 16 | FR-10 | 「Neura Terms Seed」を `build` で実行する | `codex/terms-seed-<番号>` ブランチに `docs/data/terms.json` が push される |

---

## 5. 学習データの準備（手動ワークフロー）

この章の手順は、2026-12-23時点でGitHub Actions上でも実際のGeminiでも実行していない。「Run workflow」は、ワークフローのファイルが `main` に入ってから表示される。毎日19時の配信とは時間を離して実行する。

### 5-0. `main` に反映する前の確認（確認用ブランチで1回）

PRを作る前に、確認専用のブランチ（`codex/model-check`）で配信処理を1回動かす。作業ブランチ（`codex/neura-learning-data`）には影響しない。

> この実行は、Discordに1回投稿し、Geminiの無料枠を使い、確認用ブランチにコミット（`chore: add daily digest …`、追加があれば `chore: add learning data …`）を加える。確認が終わったらブランチごと消す。

1. 確認用ブランチをGitHubに作る

```bash
git push origin codex/neura-learning-data:refs/heads/codex/model-check
```

2. GitHubリポジトリ → Actions → 「Neura Daily Digest」→「Run workflow」で、**Use workflow from** に `codex/model-check` を選んで実行する
3. 確認用ブランチに加わった `docs/data/{日付}_{HH}.json` で、新しいモデルの要約（`summary_ja`）と本文（`translation_ja`）を数件読む。Discordの投稿でも要約を確認できる
4. 実行の概要（Summary）で、用語とOSSの結果、`Add learning data` のログで `[WARN]` を確認する。用語は `terms.json` がまだないため `waiting_for_seed` になる（正常）。用語の解説は、5-2の報告と、反映後の最初の配信で確認する
5. 最後の「Retry Pages deployment」は、確認用ブランチではPagesが動かないため、約3分待って警告を出して終わる（正常）
6. 確認が終わったら、確認用ブランチを消す

```bash
git push origin --delete codex/model-check
```

### 5-1. 過去の本文の補完

1. 「Neura Backfill Bodies」を `limit`（例：3）、`dry_run` 有効で実行し、結果の表を確認する。dry runでもGeminiを呼ぶ
2. 数件の結果に問題がなければ、`limit` を増やし（対象は2026-12-23時点で36件）、`dry_run` を外して実行する
3. `codex/backfill-<番号>` ブランチの差分が `translation_ja` だけであることを確認してから `main` に反映する。dry runで作った文章と、書き込み時の文章は同じではない

### 5-2. 基礎リスト60項目

1. 「Neura Terms Seed」を `mode=check-sources` で実行する。`failed` や字数の少ない出典は `config/terms_seed.json` で差し替える
2. `mode=build` で実行する。`limit` の既定は10件。続きは、`ref` に前回の `codex/terms-seed-<番号>` を指定して実行する（そのブランチの基礎リストとコードが使われる）
3. 不合格の項目は出典を差し替え、`ids` に項目の `id` を指定して作り直す
4. 60項目の解説、出典、実行の報告の引用を確認してから `main` に反映する

> 確認中に毎日の処理が `main` の `terms.json` に記事の用語を加えると、ブランチの `terms.json` と競合する。反映するときは、次の19時の実行より前にマージする。競合した場合は、両方の用語を残し、`updated_at` は新しいほうを使う。最初の反映の後に、基礎リストを作り直す場合も同じ。

> 結果が `id_clash` の項目は、記事由来の用語が同じ `id` を使っている。基礎リスト側の `id` を変えて作り直す（公開済みの用語の `id` は変えない）。

### 5-3. 配信に失敗した日のやり直し

「Neura Daily Digest」→「Run workflow」で新しく実行する。失敗した実行の「Re-run jobs」は使わない。元の実行と同じ古いコミットを取り出すため、その後に `main` が進んでいると push で競合する。

配信がない日の原因を調べるときは、Actionsの実行記録に「Re-run jobs」（試行回数が2以上）と push の失敗の組み合わせがないかも確認する。

---

## 6. iPhone への通知の設定（FR-13、任意）

5つの Secrets がそろうと、次の配信から通知を送る。1つでも欠けていれば送らず、ほかの処理には影響しない。

### 6-1. 通知用の鍵を作る

Apple Developer Program のチームで、Account Holder か Admin の権限が必要。

1. [Keys の追加画面](https://developer.apple.com/account/resources/authkeys/add)を開く
2. Key Name に `Neura` と入れ、**Apple Push Notifications service (APNs)** にチェックを入れて **Configure** を押す
3. 環境（Environment）は **Sandbox**、種類（Key Restriction）は **Topic Specific** を選び、アプリの識別名だけを加える
4. **Save** → **Continue** → **Register** を押し、**Download** で `.p8` ファイルを保存する。画面の Key ID を控える

> ⚠️ `.p8` ファイルは秘密の値。リポジトリに置かず、チャットやメールに貼らない。Download は1回しかできない前提で、安全な場所に保管する。漏れたときは、同じ画面で鍵を無効（Revoke）にして作り直す。

### 6-2. iPhone の宛先を取得する

アプリの設定で「記事が届いたら通知」をオンにし、「宛先をコピー」を押す。コピーした値は10分で消える。

### 6-3. Secrets に登録する

3-4 と同じ画面で、次の5つを登録する。

| Name | Secret |
|---|---|
| `APNS_KEY` | `.p8` ファイルの中身。`-----BEGIN PRIVATE KEY-----` と `-----END PRIVATE KEY-----` の行も含める |
| `APNS_KEY_ID` | 鍵の Key ID（10文字） |
| `APNS_TEAM_ID` | Apple Developer のチームID（10文字） |
| `APNS_TOPIC` | アプリの識別名（`ios/Config/Local.xcconfig` の `NEURA_ID`） |
| `APNS_DEVICE_TOKEN` | 6-2 でコピーした宛先 |

### 6-4. 届かないとき

「Neura Daily Digest」の実行の概要（Summary）と、「Notify iPhone」のログを見る。

| 表示 | 対応 |
|---|---|
| `設定がないため送らない` | 表示された名前の Secrets を登録する |
| `BadDeviceToken`・`Unregistered` | 6-2 で宛先をコピーし直し、`APNS_DEVICE_TOKEN` を更新する |
| `InvalidProviderToken` | `APNS_KEY`・`APNS_KEY_ID`・`APNS_TEAM_ID` の組み合わせを確かめる |
| `TopicDisallowed`・`DeviceTokenNotForTopic` | `APNS_TOPIC` と、鍵に加えた識別名を確かめる |
| 送ったと出るのに届かない | iPhone の設定で Neura の通知が許可されているか、集中モードでないかを確かめる |

アプリは Mac から直接入れたものなので、開発用のサーバーを使う。TestFlight や App Store で配る場合は、本番用のサーバーと鍵に変える必要がある。
