"""過去の記事の空の本文（translation_ja）を補完する。

記事のページを取得し直して本文を作る。変えるのは translation_ja だけ。
元のページを取得できない記事は補わない。--dry-run は取得と生成まで行い、何も書き込まない。
"""

from __future__ import annotations

import argparse
import asyncio
import os
import re
import sys
from datetime import date, datetime, timedelta, timezone

import aiohttp

import collect
import summarize
from archive import DATA_DIR, load_json, save_json
from gemini_client import QuotaExceeded

DEFAULT_SINCE = "2026-12-01"
DEFAULT_LIMIT = 10
JST = timezone(timedelta(hours=9))
DAILY_FILE = re.compile(r"(\d{4}-\d{2}-\d{2})(_\d{2})?\.json")


def _today() -> str:
    return datetime.now(JST).strftime("%Y-%m-%d")


def find_targets(data_dir: str, since: str, until: str | None = None) -> list[tuple[str, int]]:
    """期間内の本文が空の記事を、(ファイルのパス, 記事の位置) で古い順に返す。"""
    until = until or _today()
    targets: list[tuple[str, int]] = []
    for name in sorted(os.listdir(data_dir)):
        match = DAILY_FILE.fullmatch(name)
        if not match or not since <= match.group(1) <= until:
            continue
        path = os.path.join(data_dir, name)
        for i, article in enumerate(load_json(path)["articles"]):
            if not (article.get("translation_ja") or "").strip():
                targets.append((path, i))
    return targets


async def _fetch_bodies(urls: list[str]) -> list[str | None]:
    """collect.main と同じ、公開IPに固定した接続で本文を順に取得する。"""
    connector = aiohttp.TCPConnector(resolver=collect.PublicInternetResolver(), use_dns_cache=False)
    async with aiohttp.ClientSession(headers={"User-Agent": collect.USER_AGENT}, connector=connector) as session:
        return [await collect.fetch_body_text(session, url) for url in urls]


def backfill(data_dir: str, since: str, limit: int, dry_run: bool, client,
             until: str | None = None) -> list[dict]:
    """古い順に最大 limit 件の本文を補完し、記事ごとの結果を返す。

    result は filled / fetch_failed / model_returned_null / quota / model_error。
    dry_run では書き込まず、書き込めるはずの記事も filled とする。
    """
    targets = find_targets(data_dir, since, until)[:limit]
    articles = [load_json(path)["articles"][i] for path, i in targets]
    bodies = asyncio.run(_fetch_bodies([a["url"] for a in articles]))

    report: list[dict] = []
    quota_reached = False
    for (path, i), article, body in zip(targets, articles, bodies):
        url = article["url"]
        title = article.get("title_ja") or ""
        translation = None
        if quota_reached:
            result = "quota"
        elif not body:
            result = "fetch_failed"
        else:
            try:
                translation = summarize.generate_body(client, title, body)
                result = "filled" if translation else "model_returned_null"
            except QuotaExceeded as e:
                print(f"[WARN]  backfill: 上限に達したため残りを中止: {e}")
                quota_reached = True
                result = "quota"
            except Exception as e:
                print(f"[WARN]  backfill: 本文の生成に失敗: {url} ({e})")
                result = "model_error"

        if translation and not dry_run:
            # 途中で止まってもできた分が残るように、1件ごとに保存する
            data = load_json(path)
            data["articles"][i]["translation_ja"] = translation
            save_json(path, data)

        print(f"[INFO]  backfill: {result}: {url}")
        report.append({"url": url, "title": title, "body_chars": len(body or ""), "result": result})
    return report


def _cell(text: str) -> str:
    """記事由来の文字列が表やMarkdownの記法として解釈されないようにする。"""
    text = " ".join(text.split()).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    return re.sub(r"([\\`|\[\]*_])", r"\\\1", text)


def _url_cell(url: str) -> str:
    return re.sub(r"[\s|<>\[\]`\\]", lambda m: f"%{ord(m.group()):02X}", url)


def format_report(report: list[dict], dry_run: bool) -> str:
    """報告を Markdown の表にする。"""
    mode = "dry run（書き込みなし）" if dry_run else "書き込みあり"
    filled = sum(1 for r in report if r["result"] == "filled")
    lines = [
        f"## 本文の補完：{mode}",
        "",
        f"対象 {len(report)}件、filled {filled}件",
        "",
        "| 結果 | 取得した本文の字数 | タイトル | URL |",
        "|---|---|---|---|",
    ]
    lines += [
        f"| {r['result']} | {r['body_chars']} | {_cell(r['title'])} | {_url_cell(r['url'])} |"
        for r in report
    ]
    return "\n".join(lines) + "\n"


def _positive_int(value: str) -> int:
    number = int(value)
    if number < 1:
        raise argparse.ArgumentTypeError("1以上を指定する")
    return number


def _date(value: str) -> str:
    return date.fromisoformat(value).isoformat()  # 文字列比較できる形にそろえる


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description="過去の記事の空の本文を補完する")
    parser.add_argument("--since", type=_date, default=DEFAULT_SINCE)
    parser.add_argument("--until", type=_date, default=None, help="既定は今日（JST）")
    parser.add_argument("--limit", type=_positive_int, default=DEFAULT_LIMIT, help="1回で処理する件数（古い順）")
    parser.add_argument("--dry-run", action="store_true", help="取得と生成だけを行い、書き込まない")
    args = parser.parse_args(argv)

    api_key = os.environ.get("GEMINI_API_KEY")
    if not api_key:
        print("[ERROR] GEMINI_API_KEY is not set")
        sys.exit(1)

    from google import genai  # 遅延import（モジュール読込を軽量に保つ）

    report = backfill(DATA_DIR, args.since, args.limit, args.dry_run,
                      genai.Client(api_key=api_key), until=args.until)
    table = format_report(report, args.dry_run)
    print(table)
    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as f:
            f.write(table)


if __name__ == "__main__":
    main()
