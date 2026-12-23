# Neura iOS アプリ

Neura の記事と用語を読み、1日1語を覚えて復習する、自分用の iPhone アプリ。設計は [`design/neura_ios_design.md`](../design/neura_ios_design.md) を参照。

> **2026-12-23 時点で、アプリ本体は一度も Xcode でビルドしていない。** 計算とデータ取得（`NeuraCore`）は Linux で279件のテストに成功している。画面は、iOS の部品に似せた代用品での型の確認までしか行っていない。

## 必要なもの

- Xcode 26 以降が動く Mac
- iOS 17 以降の iPhone
- Apple Developer Program のチーム ID

## 最初の設定（iPhone に入れる前に必ず行う）

`ios/Config/Local.xcconfig` を作り、次の2行を書く。このファイルは Git に入らない。

```
DEVELOPMENT_TEAM = あなたのチームID
PRODUCT_BUNDLE_IDENTIFIER = com.自分の名前など.neura
```

- **識別名（2行目）は後から変えない。** 変えると別のアプリとして入り、復習の記録は引き継がれない。
- **Xcode の画面でチームを選ばない。** 公開される `project.pbxproj` にチーム ID が書き込まれる。選んでしまった場合は、その変更をコミットしない。

## iPhone に入れる

1. `ios/Neura.xcodeproj` を Xcode で開く
2. iPhone を Mac につなぎ、上部の実行先で iPhone を選ぶ
3. ▶ を押す。iPhone 側でデベロッパモードを求められたら、案内に沿ってオンにする

更新するときは、最新のコードを取得してから同じ手順で入れる。**アプリを削除すると、復習、既読、お気に入りの記録も消える。** 上書きなら残る。

## 用語が出ないとき

`docs/data/terms.json` が `main` に入るまで、用語と復習は空になる。その前に画面を試すには、Xcode の Product → Scheme → Edit Scheme → Run → Arguments に `-uiTesting standard` または `-uiTesting review` を加える。本物の記録とは別のデータで動く。試した後は外す。

## テスト

| 対象 | 実行方法 |
|---|---|
| `NeuraCore` | `cd ios/NeuraCore` の後に `swift test` |
| アプリと画面 | Xcode で実行先にシミュレーターを選び、Product → Test |

画面のテストは、普段使う iPhone ではなくシミュレーターで行う。GitHub に送ると、`.github/workflows/ios.yml` でも同じテストが動く。

## 構成

- `NeuraCore/`：データの型、検索、今日の用語、復習の日付、取得と保存、画面の状態
- `Neura/`：画面、個人の記録（SwiftData）、通知
- `NeuraTests/`、`NeuraUITests/`：アプリと画面のテスト
