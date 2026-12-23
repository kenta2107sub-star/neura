# 作業進捗

> このファイルはCodexが更新する。
> セッション再開時は最初に読み、現在地と未回答事項を確認する。

プロジェクト名：`Neura`

開始日：`2026-06-24`

Codex運用導入日：`2026-08-18`

---

## 現在のフェーズ

```
Phase 8以降：運用フェーズ（2回目のセキュリティ監査の修正をブランチで完了・未反映）
最終更新：2026-11-06
```

2026-12-23：iOSアプリの設計書 `design/neura_ios_design.md` を作成した（承認済み）。実装計画は `design/plans/` の2件（承認待ち）。実装は未着手。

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
- [ ] 設計書と現行実装の整合性確認
- [ ] `neura_setup.md`の現行仕様確認
- [x] `README.md`（既存）

チェック済み項目はファイルの存在を示す。
内容の承認・現行仕様との一致は、未確認項目として分けて管理する。

---

## README 最新化の状態

```
最終更新：2026-11-06
最終確認したタスク：security-audit-skill による監査指摘の修正
```

| 日付 | 契機となった変更 | READMEの対応 |
|---|---|---|
| 2026-08-18 | Codex運用ファイルの導入 | 製品仕様の変更がないため更新不要 |
| 2026-08-18 | 19時二重通知バグの修正 | FR-06とcron-job.org連携仕様の変更を反映済み |
| 2026-08-19 | Discordメンション抑止の設計整合 | FR-03の変更を「機能」のDiscord通知へ反映済み |
| 2026-08-22 | セキュリティ監査残件の修正 | 公開URL制約、Markdown表示制約、依存更新手順を反映済み |
| 2026-11-06 | ビルド依存のハッシュ検証 | セットアップ・依存更新手順・ディレクトリ構成に requirements-build を反映済み |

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
テスト結果：   124件 PASS / 0件 FAIL（Python 111件、Node.js 13件。security/audit-fixes ブランチ、Python 3.11.15）
レビュー結果： security-audit-skill（quick）の要検証3件を修正。残りは未調査4単位・強化メモ（次のアクション参照）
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

---

## 未回答の要確認事項

| 日付 | 発生元 | 内容 | 状態 |
|---|---|---|---|
| 2026-08-18 | Codex運用導入 | `codex/*`への継続PushとPR作成を事前許可するか | 未回答 |
| 2026-12-23 | iOSアプリ設計 | `design/neura_ios_design.md` を承認するか | 承認済み |
| 2026-12-23 | iOSアプリ実装計画 | `design/plans/` の2件を承認するか。作業ブランチを push してよいか | 未回答 |
| 2026-08-18 | 19時二重通知バグ | cron-job.orgの無効ジョブも停止する設計更新を承認するか | 承認済み |

---

## ブロッカー

なし

---

## 次のアクション

1. 定期実行で、安全なURL取得により記事収集・通知が従来どおり継続することを監視する
2. `security/audit-fixes` の push・PR・main 反映をユーザーに確認する（新しいインストール手順は Actions 上で未実行）
3. 監査で未調査の4単位（プロンプト注入の影響範囲、収集元ごとの項目処理、設定画面の保存経路、CIログへの秘密情報の露出）を次回の監査で調べる
4. 強化メモ（`persist-credentials: false` と push 手順の分離など）の採否を決める
