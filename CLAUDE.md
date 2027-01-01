# CLAUDE.md（Neura）

Claude Code 用の指示。Mac とクラウドの両方で使う。
このリポジトリは公開なので、チーム ID、アプリの識別名、iPhone の宛先、鍵、個人情報をどのファイルにも書かない。

## 最初に読むもの

1. `progress.md` の「現在のフェーズ」と「次のアクション」
2. `AGENTS.md` の「絶対ルール」「承認が必要な操作」「README の最新化」。Codex と共通の決まりなので、下の読み替えを当てて守る
3. 仕様に関わる変更では、`design/` の該当する設計書。アプリは `design/neura_ios_design.md`

`AGENTS.md` は Codex 用に書かれている。Claude Code では次のように読み替える。

| AGENTS.md の記述 | Claude Code での扱い |
|---|---|
| モデルの指定、`.codex/agents/` への委譲、`/start` | 使わない。実装・文書・確認は自分で行う |
| `debug-runner` などのスキル名 | 一覧にあれば使う。なければ、その決まりの目的（原因の証拠をそろえる、実現できるかを先に試す）を自分で満たす |
| `.codex/cloud-setup.md`、「Codex Cloudでの開発」の Python の準備 | 適用しない。下の「確認の方法」に従う。本番の鍵を渡さない決まりは同じ |
| `.codex/hooks.json` によるコミット前の検査 | 動かない。`progress.md` の更新と README の要否を自分で確かめる |
| `codex/*` ブランチ | `claude/*` でもよい。`codex/*` は push だけで iOS の CI が動き、`claude/*` は PR を作ると動く |

README の更新が要るかは、`.codex/flow.md` の「README の最新化ルール」にある更新トリガー表だけを読んで決め、判断と理由を `progress.md` に書く。

## 確認の方法

環境変数 `CLAUDE_CODE_REMOTE` が `true` ならクラウド（Linux）、無ければ Mac。

| 変えたもの | 確認 | Mac | クラウド |
|---|---|---|---|
| `scripts/`、`tests/*.py` | `.venv/bin/python -m pytest -q tests`（1分ほど） | できる | できる |
| `docs/index.html`、`tests/*.mjs` | `node --test tests/*.mjs` | できる | できる |
| `ios/` の Swift | `/bin/bash ios/tools/typecheck.sh`（型だけ） | できる | できない |
| `ios/` の Swift | シミュレーターのテスト（`ios/tools/test-simulator.sh`） | 本人が実行する | できない |
| `ios/NeuraCore/` | Swift 6 の `swift test` | できない | できない。CI で確かめる |
| 通知、実機での動き | iPhone | 本人が操作する | できない |

- `.venv` は、クラウドでは開始時に自動で作られる。Mac では、Python を変えるときに `bash .claude/hooks/session-start.sh install` で作る。通信には `allowed_domains` に `github.com`、`release-assets.githubusercontent.com`、`pypi.org`、`files.pythonhosted.org` を付ける
- テストは外部の API を模擬する。本番の Gemini、Discord、Apple への通信と、そのための鍵は使わない
- 静的に読んだだけのもの、CI や iPhone での結果を待つものは「未確認」と書く

Swift の注意は `.claude/rules/ios.md`、毎日の配信の注意は `.claude/rules/daily-delivery.md` にある。該当するファイルを開くと読み込まれる。

## 進め方

- 設計書を先に変え、承認をもらってから実装する。設計書、README、`progress.md` は、対応するコードと同じコミットに含める
- コミットは、ファイル名を指定して `git add` した後、単独の `git commit` で行う
- クラウドと Mac の作業は、片方を `main` へマージするか同じ枝へ push してから、もう片方を始める。どちらも `progress.md` を変えるので、並行すると競合する
- 文書とコードが食い違うときはコードに従い、見つけた食い違いを最後の返答で挙げる

## 承認

push と PR の作成は、依頼に書かれていなければ、作業の始めに一度だけまとめて聞く。
次の操作は、そのつど先に承認を取る。

- PR のマージ、`main` への push。毎日19時に配信の処理が `main` へコミットするので、19時から20時ごろは避ける
- GitHub Actions の手動実行。Gemini の利用枠を使い、通知が届くものがある
- iPhone への導入、Apple と cron-job.org の設定の変更
- ファイルやブランチの削除
- 依頼にない仕様・見た目・費用・権限の変更

## Mac での作業

- push と取り込みは、本人の `~/.claude/CLAUDE.md` にある `own-git.sh` の形で打つ
- `.claude/settings.json` と `.claude/hooks/` は、サンドボックスの中の git やコマンドから書き換えられない。フックはサンドボックスの外で動くので、この保護を保つ。これらが変わる取り込みやブランチの切り替えが失敗したら、打つコマンドを本人に渡す

## クラウドでの作業

- `ios/` があるかを最初に見る。無ければ、アプリのコードを含まない枝で始まっている。変更する前に本人へ伝える
- push していない変更は、VM が回収されると消える。push の承認があれば、区切りごとに push する
- iOS を変えたら、CI（`.github/workflows/ios.yml`）の結果で確かめる
- Mac が要る作業は、何を、どのコミットで、何のために行うかを書いて、本人に渡す

## 返信

日本語で、結論から書く。質問には、まず「はい」か「いいえ」で答える。
専門用語は初めて使うときに短く説明する。
