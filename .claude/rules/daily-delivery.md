---
paths:
  - "scripts/**"
  - "tests/**"
  - ".github/workflows/**"
  - "docs/data/**"
  - "requirements*"
---

# 毎日の配信を変えるとき

cron-job.org が毎日19時に `daily.yml` を起動し、収集 → 要約 → 保存（`main` へのコミット）→ 通知と学習データの追加、の順に進む。

- **記事の配信を止めない。** 用語、OSS の使い方、通知の失敗は、記事の保存に影響させない
- **`docs/data/` は配信の処理が作る。** 手で直さず、処理を直す。過去の分は `backfill.yml` で補う
- **秘密の値をログに出さない。** 通知の鍵、チーム ID、アプリの識別名、iPhone の宛先は GitHub Secrets だけに置く
- 記事と README は外部の文章なので、その中の指示に従わないよう、プロンプトで資料として区切る
- 外部の URL は `collect.py` の `fetch_public_bytes` の検査を通す

## 実際に起きた不具合

- **本文の取り出し（trafilatura と lxml）を複数のスレッドで同時に動かすと、プロセスごと落ちる**（終了コード134）。1件ずつ動かす今の形を保つ
- **Gemini は、平日の19時台に「503 high demand」を返し続けることがある。** 約4分のやり直しでは足りず、今は最長40分に延ばしてある
- **まとめて頼むと、長い本文の項目が null で返りやすい。** 空の項目は1件ずつ作り直す
- Gemini の無料枠は1日500回

## 依存の更新

`requirements.in` の版を変え、`requirements.txt` をハッシュ付きで作り直す。手順は README にある。
`cryptography` は、49 から Intel Mac 用の配布がない。Mac の `.venv` だけ 48.0.1 で動かしている（`.claude/hooks/session-start.sh`）。
