# Neura iOS アプリ

Neura の記事と用語を読み、1日1語を覚えて復習する、自分用の iPhone アプリ。設計は [`design/neura_ios_design.md`](../design/neura_ios_design.md) を参照。

> 2026-12-25 に、Mac の Xcode 15.2 で初めてビルドし、iPhone（iOS 27.2.1）に入れた。シミュレーター（iOS 17.2）でテストを行っている。確認の結果は [`progress.md`](../progress.md) を参照。

## 必要なもの

- Xcode 15.2 以降（Swift 5.9 以降）が動く Mac
- iOS 17 以降の iPhone
- Apple Developer Program のチーム ID

## 最初の設定（iPhone に入れる前に必ず行う）

1. **ほかの作業に使っていない、専用のフォルダに置く。** 以下のコマンドは、すべてそのフォルダの一番上で実行する。

```
git clone https://github.com/kenta2107sub-star/neura.git ~/neura-ios
cd ~/neura-ios
```

2. `ios/` フォルダがなければ、アプリのブランチ（`codex/neura-ios-core`）に切り替える
3. Xcode → Settings → Accounts で、Apple Developer Program のアカウントにサインインしていることを確かめる
4. `ios/Config/Local.xcconfig` を作り、次の2行を書く。このファイルは Git に入らないので、フォルダを作り直したときは書き直す

```
DEVELOPMENT_TEAM = あなたのチームID
NEURA_ID = com.自分の名前など.neura
```

- **識別名（2行目）は後から変えない。** 変えると別のアプリとして入り、復習の記録は引き継がれない。
- 通知の拡張機能と、共有する保存場所の名前は、識別名から自動で決まる（`<識別名>.Notification`、`group.<識別名>`）。
- **Xcode の画面でチームを選ばない。** 公開される `project.pbxproj` にチーム ID が書き込まれる。選んでしまった場合は、その変更をコミットしない。

## iPhone に入れる

Xcode 15.2 から iOS 27 の iPhone へは、付属の `devicectl` での導入に失敗した記録がある（2026-12-08）。そのため、ビルドと導入を分ける。

1. ビルドする。初回は、証明書などの作成のために確認が出る場合がある

```
xcodebuild build -project ios/Neura.xcodeproj -scheme Neura -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$HOME/neura-build" -allowProvisioningUpdates
```

2. iPhone を USB でつなぎ、できた `~/neura-build/Build/Products/Release-iphoneos/Neura.app` を、USB 経由（InstallationProxy）で入れる
3. 開くときにデベロッパモードを求められたら、iPhone の「設定」→「プライバシーとセキュリティ」でオンにする

Xcode の画面でビルドする場合は、実行先に「Any iOS Device」を選んで Product → Build を行う。できるのは動作の遅い Debug 版なので、普段使うものは上のコマンドで作る。

Xcode の ▶ と、iPhone の上でのデバッグは使えない見込み。動きを調べるときは、シミュレーターを使う（Xcode 15.2 では iOS 17.2）。

更新するときは、`git pull` で最新のコードを取得してから、同じ手順で入れる。**アプリを削除すると、復習、既読、お気に入りの記録も消える。** 上書きなら残る。

## プッシュ通知

記事の配信に合わせて、GitHub Actions が Apple 経由で送る。設計は [設計書](../design/neura_ios_design.md) の 7-12 と 8-5。

- アプリの設定で「記事が届いたら通知」をオンにし、「宛先をコピー」を押す。宛先を GitHub の Secrets に登録すると届く
- Mac から直接入れたアプリなので、開発用の通知サーバーを使う（`Config/Neura.entitlements` の `aps-environment`）
- 見出しの「今日の用語」は、`NeuraNotification/`（通知の拡張機能）が、届いたときに加える

## 用語が出ないとき

`docs/data/terms.json` が `main` に入るまで、用語と復習は空になる。その前に画面を試すには、シミュレーターを選び、Xcode の Product → Scheme → Edit Scheme → Run → Arguments に `-uiTesting standard`、`-uiTesting review`、`-uiTesting collection`（公開中の59語がそろった場面）のどれかを加える。本物の記録とは別のデータで動く。試した後は外す。

## テスト

| 対象 | 実行方法 |
|---|---|
| `NeuraCore` | Swift 6 以降で、`cd ios/NeuraCore` の後に `swift test` |
| アプリと画面 | `bash ios/tools/test-simulator.sh`（単体テストだけ。`all` を付けると画面のテストも動く）。または、Xcode で実行先にシミュレーターを選び、Product → Test |
| 型だけ（ビルドしない） | `/bin/bash ios/tools/typecheck.sh`。シミュレーター向けと iPhone 向けの両方を調べる |

**`NeuraCore` のテストは、Xcode 15.2 の Mac では動かない**（Swift Testing を使うため）。アプリのビルドには影響しない。Docker がある環境なら、リポジトリの一番上のフォルダで次を実行する。

```
docker run --rm -v "$PWD:/repo" -w /repo/ios/NeuraCore swift:6.2 swift test
```

画面のテストは、普段使う iPhone ではなくシミュレーターで行う。`ScreensUITests` は、主な画面の画像をテストの結果に残す。GitHub に送ると、`.github/workflows/ios.yml` で、新しい Xcode を使ってすべてのテストが動く。

## ファイルや設定を変えるとき

`Neura/`、`NeuraNotification/`、`NeuraTests/`、`NeuraUITests/` のファイルを加える、消す、名前を変えるときは、その後にプロジェクトを作り直す。

```
python3 ios/tools/generate_project.py
```

- `project.pbxproj` は、手や Xcode の画面では変えない。次に作り直したときに消える。ビルドの設定は、`generate_project.py` か `Config/Base.xcconfig` で変える。
- 作り直していないと、GitHub の確認（`--check`）が失敗する。
- `NeuraCore/` のファイルには、作り直しはいらない。
- Xcode 15.2 でビルドできるように、Swift 6 だけの書き方と、iOS 17.2 より新しい部品は使わない。画面の型（`View` など）には `@MainActor` を付ける（付け忘れは `--check` で見つかる）。

## 構成

- `NeuraCore/`：データの型、検索、今日の用語、復習の日付、取得と保存、本文を章に分ける処理、画面の状態
- `NeuraNotification/`：届いた通知に、今日の用語を加える拡張機能
- `Neura/`：画面、個人の記録（SwiftData）、通知。分野の色、絵柄、カードは `Components/Cards/`
- `NeuraTests/`、`NeuraUITests/`：アプリと画面のテスト
- `tools/`：Xcode のプロジェクトを作るスクリプト、型の検査、シミュレーターのテスト
