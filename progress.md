# 作業進捗

> このファイルはCodexが更新する。
> セッション再開時は最初に読み、現在地と未回答事項を確認する。

プロジェクト名：`Neura`

開始日：`2026-06-24`

Codex運用導入日：`2026-08-18`

---

## 現在のフェーズ

```
Phase 8以降：iOSアプリと学習データの追加（Neura側はローカルの codex/neura-learning-data で実装済み・未push・未反映）
最終更新：2026-12-24
```

**Mac で続ける場合は、最初に `design/plans/2026-12-23-mac-handover.md` を読む。** iOSアプリの画面までのコードは `codex/neura-ios-core` にある。アプリ本体は Xcode で未ビルド。2026-12-24 に、ユーザーの Mac で使える Xcode 15.2（Swift 5.9）向けへ作り替えた。

2026-12-24：iOSアプリの見た目を「絵柄カード」に、記事の画面を「章で区切って続けて読む」形に変えることをユーザーが選んだ。設計書は承認済み（2026-12-24）。計画は `design/plans/2026-12-24-neura-ios-cards.md`。コードの変更中。終わったら Mac への引き継ぎファイルを作り直す。

2026-12-23：iOSアプリの設計書 `design/neura_ios_design.md`（承認済み）と実装計画2件（`design/plans/`）を作成し、実装を始めた。

- Neura側（本文の作り直しと補完、一覧の全件化、用語、OSSの使い方、設計書とREADMEの更新）：実装済み。テストは外部APIを模擬したもので、**GitHub Actions、実際のGemini、実際のGitHub APIのREADME応答（描画済みHTML）では未検証**
- `docs/data/index.json` は直近100件のまま。`main` に反映した後、最初の `archive.py` の実行で全件に作り直される
- 毎日の用語の追加は、基礎リストの `docs/data/terms.json` が `main` に入るまで動かない（`waiting_for_seed`）
- iOSアプリ：`codex/neura-ios-core` ブランチで作成中。クラウドではアプリ本体をコンパイルしておらず、Macでのビルドと確認が必要
- WebサイトとDiscord通知は稼働中。停止はアプリの動作確認後

既存実装・設計書・READMEは存在する。
Codexで最初の改修を始める前に、設計書と現行実装の整合性を確認する。

---

## Git・クラウドの状態

| 項目 | 状態・値 |
|---|---|
| Git初期化 | 完了 |
| GitHub接続 | 接続済み |
| origin URL | `https://github.com/kenta2107sub-star/neura.git` |
| 既定ブランチ | `main` |
| Codex Cloud環境 | 検証済み（Python 3.11.15、Node.js v24.15.0、89件PASS、差分なし） |
| Codexの夜間実行方式 | 未決定 |
| `codex/*` Pushの継続許可 | 未回答 |
| PR作成の継続許可 | 未回答 |
| ローカルworktree | 未設定 |

---

## 設計書の状態

- [x] `design/neura_requirements.md`（既存）
- [x] `design/neura_architecture.md`（既存）
- [x] `design/neura_setup.md`（既存）
- [x] `design/neura_business.md`（既存）
- [x] `design/neura_basic_design.md`（既存）
- [x] UI実装（`docs/index.html`）
- [x] `design/neura_detailed_design.md`（既存）
- [x] `design/neura_ios_design.md`（2026-12-23承認）
- [ ] 設計書と現行実装の整合性確認（2026-12-23に学習データ関連を反映。ユーザーの確認待ち）
- [ ] `neura_setup.md`の現行仕様確認
- [x] `README.md`（既存）

チェック済み項目はファイルの存在を示す。
内容の承認・現行仕様との一致は、未確認項目として分けて管理する。

---

## README 最新化の状態

```
最終更新：2026-12-23
最終確認したタスク：学習データの処理の追加に合わせた更新
```

| 日付 | 契機となった変更 | READMEの対応 |
|---|---|---|
| 2026-08-18 | Codex運用ファイルの導入 | 製品仕様の変更がないため更新不要 |
| 2026-08-18 | 19時二重通知バグの修正 | FR-06とcron-job.org連携仕様の変更を反映済み |
| 2026-08-19 | Discordメンション抑止の設計整合 | FR-03の変更を「機能」のDiscord通知へ反映済み |
| 2026-08-22 | セキュリティ監査残件の修正 | 公開URL制約、Markdown表示制約、依存更新手順を反映済み |
| 2026-11-06 | ビルド依存のハッシュ検証 | セットアップ・依存更新手順・ディレクトリ構成に requirements-build を反映済み |
| 2026-12-23 | ブランチ全体のレビュー後の修正 | 用語の出典の扱い、`terms.json` ができるまでの待機、実行の概要、やり直し方、反映前の確認を反映 |
| 2026-12-23 | 用語・OSS・本文の補完・モデル変更 | 概要、機能、技術スタック、手動ワークフロー、ディレクトリ構成、環境変数に反映。GitHub Actions未検証と明記 |

READMEドリフト検出：`有効`

---

## 夜間・無人作業の計画

| 項目 | 内容 |
|---|---|
| 状態 | 予定なし |
| 作業ブランチ | - |
| 作業範囲 | - |
| 完了条件 | - |
| 実行するテスト | - |
| 実行環境 | - |
| worktreeパス | - |
| 結果・PR URL | - |

---

## FR実装状況

既存実装のため、設計書との整合性確認後に記録する。

---

## 品質ループの状態

```
ループ回数：3周
テスト結果：   704件 PASS / 0件 FAIL（Python 691件、Node.js 13件。codex/neura-learning-data ブランチ、2026-12-23。外部APIは模擬）
レビュー結果： 学習データは作業ごとと、ブランチ全体でレビューして修正した。以前の監査は security-audit-skill（quick）の要検証3件を修正。残りは未調査4単位・強化メモ（次のアクション参照）
```

---

## 直近の決定事項

| 日付 | 内容 |
|---|---|
| 2026-08-18 | 既存のNeuraリポジトリへDevelop FolderのCodex運用文書を導入する |
| 2026-08-18 | 既存の設計書・README・実装コードは上書きしない |
| 2026-08-18 | mainへのPushは実行前にユーザー承認を得る |
| 2026-08-18 | 19時二重通知バグの設計更新が承認され、実装と外部ジョブ無効化へ進む |
| 2026-08-18 | cron-job.org ジョブ `7946648`（Neura-2 JST）を無効化した |
| 2026-08-18 | ユーザー承認によりmainへPushし、GitHub Pagesの本番反映が成功した |
| 2026-08-19 | Codex Cloud環境へPython 3.11、手動Setup／Maintenance Script、インターネット無効を設定した |
| 2026-08-19 | Codex Cloudの初回smoke taskで89件PASS、外部API未呼出、Git差分なしを確認した |
| 2026-08-19 | Discord payloadで外部記事タイトル由来のメンション解析を無効化し、Cloud上で90件PASSを確認した |
| 2026-08-19 | PRレビューを受け、Discordメンション抑止をFR-03の要件・詳細設計・READMEへ反映した |
| 2026-08-22 | 外部URLは公開IPへ固定して取得し、設定ソースをHTTPS限定、本文取得をHTTP/HTTPS互換とする方針を採用した |
| 2026-08-22 | 翻訳本文はMarkdownのみを許可し、外部HTMLを文字列表示する。Gemini出力URLは選定済み記事へ正規化して照合する |
| 2026-08-22 | requirements.inとハッシュ付きrequirements.txtを導入し、Actionsを完全SHAとハッシュ検証インストールへ固定した |
| 2026-08-23 | PR #5をmainへマージし、GitHub Pagesのビルド成功と公開URLのHTTP 200を確認した |
| 2026-11-06 | cloudflare/security-audit-skill（quick）で main（dbc8d03）を監査し、要検証3件を `security/audit-fixes` で修正した |
| 2026-11-06 | Gemini出力の importance は整数以外を除外し1〜5に丸める。画面側でも数値化してから表示する |
| 2026-11-06 | URL検査は aiohttp と同じ yarl で取り出したホストに対して行い、変則的なIP表記と埋め込み私設IPv4を拒否する |
| 2026-11-06 | sgmllib3k のビルド用 setuptools をハッシュ固定（requirements-build.txt）し、`--no-build-isolation` でインストールする |
| 2026-12-23 | iOSアプリを追加し、Webサイト・Discord通知・リマインド・週次まとめはアプリの動作確認後に停止する方針とした |
| 2026-12-23 | 今日覚える用語はアプリが選ぶ（案A）。用語はWebサイトとDiscordに出さない |
| 2026-12-23 | 収集元などの設定は、Webサイト停止後は `config/config.json` を直接変更する |
| 2026-12-23 | 本文が空の記事は原因の切り分けと過去分の補完まで行う。モデルは `gemini-3.5-flash-lite` |
| 2026-12-23 | Geminiの無料枠はユーザーがAI Studioで確認した1日500回を基準にする。有料枠は使わない |
| 2026-12-23 | 用語の出典は、対象と同じ意味を扱うと判定されたものだけを使い、引用した出典だけを保存する。判定がない出典は別の意味とみなす |
| 2026-12-23 | 基礎リストは60項目。解説はユーザーが確認してから `main` に反映する |
| 2026-12-23 | クラウドでできるところまで進め、pushせずにMacのClaude Codeへ引き継ぐ。GitHubへのpushはユーザーがMacから行う |

---

## 未回答の要確認事項

| 日付 | 発生元 | 内容 | 状態 |
|---|---|---|---|
| 2026-08-18 | Codex運用導入 | `codex/*`への継続PushとPR作成を事前許可するか | 未回答 |
| 2026-12-23 | iOSアプリ設計 | `design/neura_ios_design.md` を承認するか | 承認済み |
| 2026-12-23 | iOSアプリ実装計画 | `design/plans/` の2件を承認するか | 承認済み（作業ごとに確認して進める） |
| 2026-12-23 | 設計書の更新 | 学習データに合わせた設計書とREADMEの更新を承認するか | 未回答 |
| 2026-08-18 | 19時二重通知バグ | cron-job.orgの無効ジョブも停止する設計更新を承認するか | 承認済み |

---

## ブロッカー

なし

---

## 次のアクション

iOSアプリ・学習データ（上から順）

1. ユーザーがMacから作業ブランチをGitHubへpushする。`main` への反映はPRごとに承認を得る（手動ワークフローは `main` に入ってから実行できる）
2. **`main` に反映する前に**、確認専用のブランチ `codex/model-check` で「Neura Daily Digest」を1回実行し、新しいモデルの要約と本文を数件、OSSの結果、実行の概要を確認する（用語は `waiting_for_seed` になる）。Discordに1回投稿され、Geminiの無料枠を使う。確認後にブランチを消す。手順は `neura_setup.md` 5-0
3. 「Neura Backfill Bodies」を dry run で実行し、数件の結果を確認してから書き込む（対象36件）。**本文が空になった原因は未解明のまま**で、dry runの結果の件数（`filled` / `fetch_failed` / `model_returned_null` など）が切り分けの手がかりになる。`filled` が多ければ、まとめて処理するStage 2の応答側、`fetch_failed` が多ければ取得側、`model_returned_null` が多ければ1件ずつでもモデルが空を返すことを疑う。件数を記録してから書き込む
4. 「Neura Terms Seed」を `check-sources` で実行する（出典URL 137件はまだ一度も取得していない）
5. 基礎リスト60項目を `build` で作り、ユーザーが確認してから `main` に反映する。最初の反映の後に作り直す場合は、毎日の処理と `terms.json` が競合することがある。次の19時の実行より前にマージするか、両方の用語と新しいほうの `updated_at` を残す
6. 配信が欠ける日の原因を、Actionsの実行記録とcron-job.orgの履歴で調べる（178日のうち36日。未調査）。「Re-run jobs」で古いコミットからやり直し、push で競合した実行がないかも見る。失敗した日のやり直しは「Run workflow」を使う
7. Macでアプリをビルドし、画面とテストを確認してiPhoneに入れる（`codex/neura-ios-core`）
8. アプリの動作確認後、WebサイトとDiscordを止める（`neura_ios_design.md` 7-11）

反映後の最初の配信で、記事の要約と本文、OSSの使い方、`index.json` が全件になったことを確認する。用語は、基礎リストの反映後の最初の配信で確認する。OSSは、実際のREADMEの応答からコマンドが取れているかを見る。

以前からの項目

1. 定期実行で、安全なURL取得により記事収集・通知が従来どおり継続することを監視する
2. `security/audit-fixes` の push・PR・main 反映をユーザーに確認する（新しいインストール手順は Actions 上で未実行）
3. 監査で未調査の4単位（プロンプト注入の影響範囲、収集元ごとの項目処理、設定画面の保存経路、CIログへの秘密情報の露出）を次回の監査で調べる
4. 強化メモ（`persist-credentials: false` と push 手順の分離など）の採否を決める
