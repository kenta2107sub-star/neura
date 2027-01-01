---
paths:
  - "ios/**"
---

# iOS アプリを変えるとき

ビルド、署名、iPhone への入れ方、フォルダの構成は `ios/README.md` にある。

## 書き方の制限

- **Xcode 15.2（Swift 5.9、iOS 17.2 SDK）でビルドできる形にする。** 本人の Mac で使える最も新しい版のため。CI は新しい Xcode を使うので、CI の成功だけでは分からない。`MeshGradient`、`matchedTransitionSource`、`navigationTransition` はこの SDK にない
- **`Double` と `CGFloat` を1つの式に混ぜない。** シミュレーター向けで通っても、iPhone 向けで「ambiguous use of 'cos'」になった
- **画面を開くときは `ScreenPath` に加える。** `navigationDestination(item:)` と `NavigationLink(value:)` を混ぜると、iOS 17.2 で次の画面が出なかった
- **`RecordSchemaV1` は変えない。** 入っているアプリの復習の記録が読めなくなる。項目を変えるときは V2 と移し方を加える
- ファイルを足す、消す、名前を変えたら `python3 ios/tools/generate_project.py` を実行する。`project.pbxproj` は手で変えない

## 確認の順序

1. `python3 ios/tools/generate_project.py --check`
2. `/bin/bash ios/tools/typecheck.sh app`（アプリだけ、2分ほど）で直し、区切りで引数なし（テストと iPhone 向けも含む）を通す。`run_in_background` で動かす
3. 変更がまとまったら、本人にシミュレーターのテストを頼む。次をそのまま渡す（十数分。空き容量 6GB が要る）
   `cd ~/Desktop/*/codex/*/neura-work && bash ios/tools/test-simulator.sh`
   記録は `~/neura-build/test.log`、結果は `~/neura-build/test.done` で読む。0件のまま「成功」になっていないか、件数を前回と比べる
4. `NeuraCore` のテストは、push して CI で確かめる

2の成功は、3の代わりにならない。型の検査は `@Model` と `#Predicate` を仮の実装に置き換えているので、記録の保存は調べられない。

ダークの画面のテストは、ライトのまま成功した回があった。画像を開き、暗いことを見てから合格とする。

## 見た目を先に確かめる

サンドボックスの中では、シミュレーターもヘッドレスの Chrome も起動しない。
画面や絵の見本は、`swiftc -parse-as-library -module-cache-path "$TMPDIR/mc"` でビルドした macOS 用の小さなプログラムから、SwiftUI の `ImageRenderer` で PNG に書き出して見る。この Mac では上下が逆に出るので、保存するときに反転する。`Data.write(options: .atomic)` は失敗するので、`.atomic` を付けない。
