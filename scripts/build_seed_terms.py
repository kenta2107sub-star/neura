"""基礎リスト（config/terms_seed.json）の解説を一括で作る（設計書 7-3）。

check-sources は全項目の出典を取得して結果を報告するだけで、何も書き込まない。
build は未作成の項目を順に作り、1件ごとに docs/data/terms.json に保存する。
Gemini の上限に達したら、できた分を残して終わる（次の実行で続きから作る）。
"""

from __future__ import annotations

import argparse
import asyncio
import json
import os
import sys
import time
from datetime import datetime

import aiohttp

import collect
from backfill_bodies import _cell, _url_cell
from gemini_client import CallBudget, QuotaExceeded
from term_builder import JST, build_term, fetch_source
from terms_store import (
    FIELDS,
    ID_PATTERN,
    KINDS,
    TABLE_KINDS,
    TERMS_PATH,
    find_duplicate,
    is_url,
    load_terms,
    normalize_name,
    save_terms,
)

SEED_PATH = "config/terms_seed.json"
MODES = ("check-sources", "build")
DEFAULT_LIMIT = 10
DEFAULT_INTERVAL = 5
ITEM_BUDGET = 4  # 1項目で使う Gemini の呼び出し回数の上限
FETCH_CONCURRENCY = 5
RELATED_MAX = 4
SEED_KEYS = ("id", "name", "full_name", "aliases", "field", "kind", "order",
             "related_ids", "source_urls")
QUOTE_SHOWN_MAX = 1000


def _is_text(value) -> bool:
    return isinstance(value, str) and value.strip() != ""


def _is_text_list(value) -> bool:
    return isinstance(value, list) and all(_is_text(v) for v in value)


def validate_seed(seed) -> list[str]:
    """基礎リストの違反の説明を返す（空なら合格）。"""
    if not isinstance(seed, list) or not seed:
        return ["terms が1件以上の配列ではありません"]
    errors = []
    for i, item in enumerate(seed):
        if not isinstance(item, dict) or set(item) != set(SEED_KEYS):
            errors.append(f"terms[{i}] の項目は {', '.join(SEED_KEYS)} にしてください")
    if errors:
        return errors

    ids = [t["id"] for t in seed if isinstance(t["id"], str)]
    orders, names = set(), {}
    for i, item in enumerate(seed):
        def check(ok, message: str) -> None:
            if not ok:
                errors.append(f"terms[{i}]（{item['id']}）: {message}")

        term_id, order, kind = item["id"], item["order"], item["kind"]
        check(isinstance(term_id, str) and ID_PATTERN.fullmatch(term_id) and ids.count(term_id) == 1,
              "id は重複のない英小文字・数字・ハイフンにしてください")
        check(_is_text(item["name"]), "name が空です")
        check(item["full_name"] is None or _is_text(item["full_name"]), "full_name が不正です")
        check(_is_text_list(item["aliases"]), "aliases は文字列の配列にしてください")
        check(item["field"] in FIELDS, "field が6分野のいずれでもありません")
        check(kind in KINDS, "kind が不正です")
        check(type(order) is int and order >= 1 and order not in orders,
              "order は重複のない1以上の整数にしてください")
        orders.add(order if type(order) is int else None)

        related = item["related_ids"]
        check(_is_text_list(related) and len(related) <= RELATED_MAX
              and len(set(related)) == len(related)
              and all(r in ids and r != term_id for r in related),
              f"related_ids はリスト内の別の id を{RELATED_MAX}件までにしてください")

        urls = item["source_urls"]
        minimum = 2 if kind in TABLE_KINDS else 1
        check(isinstance(urls, list) and all(is_url(u, ("https",)) for u in urls)
              and len(set(urls)) == len(urls) >= minimum,
              f"source_urls は重複のない https の URL を{minimum}件以上にしてください")

        aliases = item["aliases"] if isinstance(item["aliases"], list) else []
        for name in (item["name"], item["full_name"], *aliases):
            if isinstance(name, str) and names.setdefault(normalize_name(name), i) != i:
                check(False, f"名前 {name} が別の項目と重なります")
    return errors


def load_seed(path) -> list[dict]:
    """基礎リストを order の順で返す。読めないか規則に反する場合は ValueError。"""
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    except (OSError, ValueError) as e:
        raise ValueError(f"{path} を読み込めません: {e}") from e
    seed = data.get("terms") if isinstance(data, dict) else None
    errors = validate_seed(seed)
    if errors:
        raise ValueError(f"{path} が不正です:\n" + "\n".join(f"- {e}" for e in errors))
    return sorted(seed, key=lambda t: t["order"])


async def _fetch_all(urls: list[str], max_chars: int = 20000) -> list:
    """collect.main と同じ公開IPに固定した接続で、同時5件まで取得する。"""
    connector = aiohttp.TCPConnector(resolver=collect.PublicInternetResolver(), use_dns_cache=False)
    async with aiohttp.ClientSession(headers={"User-Agent": collect.USER_AGENT}, connector=connector) as session:
        semaphore = asyncio.Semaphore(FETCH_CONCURRENCY)

        async def fetch(url: str):
            async with semaphore:
                return await fetch_source(session, url, max_chars)

        return await asyncio.gather(*(fetch(url) for url in urls))


def check_sources(seed: list[dict]) -> dict:
    """全項目の出典を取得し、URL ごとの結果を返す。"""
    urls = list(dict.fromkeys(u for item in seed for u in item["source_urls"]))
    # 本文の全体の字数を報告するため、切り詰めない
    fetched = dict(zip(urls, asyncio.run(_fetch_all(urls, max_chars=sys.maxsize))))
    results = []
    for item in seed:
        for url in item["source_urls"]:
            source = fetched[url]
            results.append({
                "id": item["id"], "url": url, "ok": source is not None,
                "chars": len(source.text) if source else 0,
                "title": source.title if source else "",
            })
    return {"mode": "check-sources", "results": results}


def _refresh_related(data: dict, seed: list[dict]) -> bool:
    """基礎の用語の related_ids を、作成済みの id だけにして seed から入れ直す。変えたら True。"""
    present = {t.get("id") for t in data["terms"]}
    related = {item["id"]: item["related_ids"] for item in seed}
    changed = False
    for term in data["terms"]:
        if term.get("origin") == "base" and term.get("id") in related:
            ids = [r for r in related[term["id"]] if r in present]
            if term.get("related_ids") != ids:
                term["related_ids"] = ids
                changed = True
    return changed


def build(seed: list[dict], terms_path, limit: int, client, *, interval: float) -> dict:
    """未作成の項目を順に最大 limit 件作り、項目ごとの結果を返す。

    result は built / rejected / no_sources / quota / skipped。
    """
    data = load_terms(terms_path)
    results, attempted, quota_reached = [], 0, False
    for item in seed:
        entry = {"id": item["id"], "name": item["name"], "errors": [], "evidence": [], "sources": []}
        results.append(entry)
        if any(t.get("id") == item["id"] for t in data["terms"]):
            entry.update(result="skipped", errors=["作成済み"])
            continue
        names = [*item["aliases"], *([item["full_name"]] if item["full_name"] else [])]
        if find_duplicate(item["name"], names, data["terms"]):
            entry.update(result="skipped", errors=["名前が既存の用語と重なります"])
            continue
        if attempted >= limit:
            entry.update(result="skipped", errors=["今回の件数の外"])
            continue
        attempted += 1
        if quota_reached:
            entry["result"] = "quota"
            continue
        if attempted > 1:
            time.sleep(interval)

        sources = [s for s in asyncio.run(_fetch_all(item["source_urls"])) if s is not None]
        known_ids = {t.get("id") for t in data["terms"]} | {item["id"]}
        try:
            term, report = build_term(
                client, item, sources, known_ids, CallBudget(ITEM_BUDGET),
                today=datetime.now(JST).strftime("%Y-%m-%d"),
            )
        except QuotaExceeded as e:
            print(f"[WARN]  build_seed_terms: 上限に達したため残りを中止: {e}")
            quota_reached = True
            entry["result"] = "quota"
            continue

        entry.update({k: report[k] for k in ("errors", "evidence", "sources")})
        if term is None:
            entry["result"] = "rejected" if report["attempts"] else "no_sources"
        else:
            entry["result"] = "built"
            data["terms"].append(term)
            _refresh_related(data, seed)
            # 途中で止まってもできた分が残るように、1件ごとに保存する
            save_terms(terms_path, data, datetime.now(JST))
        print(f"[INFO]  build_seed_terms: {entry['result']}: {item['id']}")

    if _refresh_related(data, seed):
        save_terms(terms_path, data, datetime.now(JST))
    present = {t.get("id") for t in data["terms"]}
    return {
        "mode": "build", "results": results,
        "remaining": [t["id"] for t in seed if t["id"] not in present],
    }


def run(seed_path, terms_path, mode: str, limit: int, client, *,
        interval: float = DEFAULT_INTERVAL) -> dict:
    """基礎リストを検査してから mode を実行する。不正な場合は何も取得せず ValueError。"""
    if mode not in MODES:
        raise ValueError(f"mode は {' / '.join(MODES)} のいずれかにしてください: {mode}")
    seed = load_seed(seed_path)
    if mode == "check-sources":
        return check_sources(seed)
    return build(seed, terms_path, limit, client, interval=interval)


def _check_report(results: list[dict]) -> list[str]:
    ok = sum(1 for r in results if r["ok"])
    lines = [
        "## 基礎リストの出典の確認",
        "",
        f"出典 {len(results)}件、ok {ok}件、failed {len(results) - ok}件",
        "",
        "| 結果 | id | 字数 | タイトル | URL |",
        "|---|---|---|---|---|",
    ]
    lines += [
        f"| {'ok' if r['ok'] else 'failed'} | {r['id']} | {r['chars']} "
        f"| {_cell(r['title'])} | {_url_cell(r['url'])} |"
        for r in results
    ]
    return lines


def _quote_line(item) -> str:
    if not isinstance(item, dict):
        return f"- {_cell(str(item)[:QUOTE_SHOWN_MAX])}"
    target, index, quote = (str(item.get(k)) for k in ("target", "source_index", "quote"))
    return f"- {_cell(target[:40])}（資料 {_cell(index[:10])}）: {_cell(quote[:QUOTE_SHOWN_MAX])}"


def _build_report(report: dict) -> list[str]:
    results, remaining = report["results"], report["remaining"]
    counts = "、".join(
        f"{name} {sum(1 for r in results if r['result'] == name)}件"
        for name in ("built", "rejected", "no_sources", "quota", "skipped")
    )
    lines = [
        "## 基礎リストの作成",
        "",
        counts,
        "",
        f"未作成 {len(remaining)}件: {', '.join(remaining) or 'なし'}",
        "",
        "| 結果 | id | 名前 | 理由 |",
        "|---|---|---|---|",
    ]
    lines += [
        f"| {r['result']} | {r['id']} | {_cell(r['name'])} | {_cell('、'.join(r['errors']))} |"
        for r in results
    ]
    for r in results:
        if not (r["evidence"] or r["sources"]):
            continue
        lines += ["", f"### {r['id']}（{r['result']}）", ""]
        lines += [f"- 資料 {i}: {_url_cell(url)}" for i, url in enumerate(r["sources"])]
        lines += [_quote_line(item) for item in r["evidence"]]
    return lines


def format_report(report: dict) -> str:
    """報告を Markdown にする。モデルとページの文章はすべてエスケープする。"""
    if report["mode"] == "check-sources":
        lines = _check_report(report["results"])
    else:
        lines = _build_report(report)
    return "\n".join(lines) + "\n"


def _number(value: str) -> int:
    number = int(value)
    if number < 1:
        raise argparse.ArgumentTypeError("1以上を指定する")
    return number


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description="基礎リストの解説を一括で作る")
    parser.add_argument("--mode", choices=MODES, required=True)
    parser.add_argument("--limit", type=_number, default=DEFAULT_LIMIT, help="build で1回に作る件数")
    parser.add_argument("--interval", type=float, default=DEFAULT_INTERVAL, help="項目の間の待ち時間（秒）")
    parser.add_argument("--seed", default=SEED_PATH)
    parser.add_argument("--terms", default=TERMS_PATH)
    parser.add_argument("--report", help="報告を書き出すファイル")
    args = parser.parse_args(argv)

    try:
        load_seed(args.seed)  # クライアントを作る前に検査する
        client = None
        if args.mode == "build":
            api_key = os.environ.get("GEMINI_API_KEY")
            if not api_key:
                raise ValueError("GEMINI_API_KEY is not set")
            from google import genai  # 遅延import（モジュール読込を軽量に保つ）

            client = genai.Client(api_key=api_key)
        report = run(args.seed, args.terms, args.mode, args.limit, client, interval=args.interval)
    except ValueError as e:
        print(f"[ERROR] build_seed_terms: {e}")
        sys.exit(1)

    text = format_report(report)
    print(text)
    if args.report:
        with open(args.report, "w", encoding="utf-8") as f:
            f.write(text)
    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as f:
            f.write(text)


if __name__ == "__main__":
    main()
