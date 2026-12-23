"""毎日の学習データ（記事の用語と OSS の使い方）を加える（設計書 7-7）。

archive.py の後に実行する。用語と OSS は独立させ、片方が失敗してももう片方は保存する。
変更があったファイルだけを、記事とは別にコミットする。
"""

from __future__ import annotations

import asyncio
import glob
import json
import os
from datetime import datetime

import aiohttp

import collect
from archive import DATA_DIR, commit_and_push, load_json, save_json
from article_terms import add_article_term
from build_seed_terms import SEED_PATH, load_seed
from gemini_client import CallBudget
from oss_enricher import enrich
from term_builder import JST
from terms_store import load_terms, save_terms

TERM_BUDGET = 4  # 設計書 7-10
OSS_BUDGET = 5


def _latest_digest(data_dir: str, today: str) -> str | None:
    """today の配信ファイルのうち、時刻がいちばん新しいもの。"""
    paths = glob.glob(os.path.join(data_dir, f"{today}_[0-9][0-9].json"))
    return max(paths, default=None)


def _load_collected(path: str) -> list:
    try:
        collected = load_json(path)
        if not isinstance(collected, list):
            raise ValueError("配列ではありません")
    except (OSError, ValueError) as e:
        print(f"[WARN]  learn: {path} を読み込めないので、空として続ける ({e})")
        return []
    return collected


async def _term_part(client, session, terms_path: str, articles: list, collected: list,
                     today: str) -> tuple[str, bool]:
    """用語を1つ加える。(status, terms.json を保存したか) を返す。"""
    try:
        terms = load_terms(terms_path)  # 壊れていれば例外（上書きしない）
        seed = load_seed(SEED_PATH)
        before = len(terms["terms"])
        _, report = await add_article_term(
            client, session, terms, articles, collected, today, CallBudget(TERM_BUDGET), seed,
        )
        saved = len(terms["terms"]) > before
        if saved:
            save_terms(terms_path, terms, datetime.now(JST))
        print(f"[INFO]  learn: 用語 {report['status']} {report.get('added_id') or ''}".rstrip())
        return report["status"], saved
    except Exception as e:
        print(f"[WARN]  learn: 用語の処理に失敗: {type(e).__name__} {e}")
        return "error", False


def _guide_count(articles: list) -> int:
    return sum(1 for a in articles if isinstance(a, dict) and "oss" in a)


async def _oss_part(client, session, token: str, digest_path: str, digest: dict,
                    collected: list) -> int:
    """OSS の使い方を加えて保存し、加えて保存できた件数を返す。"""
    articles = digest["articles"]
    before = _guide_count(articles)
    try:
        await enrich(client, session, token, articles, collected, CallBudget(OSS_BUDGET))
    except Exception as e:  # 途中まで加えた分は保存する
        print(f"[WARN]  learn: OSS の処理に失敗: {type(e).__name__} {e}")
    added = _guide_count(articles) - before
    if added:
        try:
            save_json(digest_path, digest)
        except Exception as e:
            print(f"[WARN]  learn: {digest_path} を保存できない: {type(e).__name__} {e}")
            return 0
    print(f"[INFO]  learn: OSS {added}件")
    return added


async def run(data_dir: str, collected_path: str, today: str, client, token: str) -> dict:
    """today の学習データを加えてコミットする。処理の結果を返す。"""
    result = {"term": None, "oss": 0, "changed": []}
    digest_path = _latest_digest(data_dir, today)
    if digest_path is None:
        print(f"[INFO]  learn: {today} の配信ファイルがないので終了")
        return result
    try:
        digest = load_json(digest_path)
        if not isinstance(digest, dict) or not isinstance(digest.get("articles"), list):
            raise ValueError("articles が配列ではありません")
    except (OSError, ValueError) as e:
        print(f"[WARN]  learn: {digest_path} を読み込めないので終了 ({e})")
        return result
    collected = _load_collected(collected_path)
    terms_path = os.path.join(data_dir, "terms.json")

    connector = aiohttp.TCPConnector(resolver=collect.PublicInternetResolver(), use_dns_cache=False)
    async with aiohttp.ClientSession(
        headers={"User-Agent": collect.USER_AGENT}, connector=connector,
    ) as session:
        result["term"], term_saved = await _term_part(
            client, session, terms_path, digest["articles"], collected, today,
        )
        if term_saved:
            result["changed"].append(terms_path)
        if result["term"] == "api_quota":
            print("[INFO]  learn: API の上限に達したので OSS を省略")
        else:
            result["oss"] = await _oss_part(client, session, token, digest_path, digest, collected)
            if result["oss"]:
                result["changed"].append(digest_path)

    if result["changed"]:
        commit_and_push(f"chore: add learning data {today}", result["changed"])
    else:
        print("[INFO]  learn: 変更がないのでコミットしない")
    return result


def main() -> None:
    api_key = os.environ.get("GEMINI_API_KEY")
    if not api_key:
        print("[WARN]  learn: GEMINI_API_KEY がないので何もしない")
        return

    from google import genai  # 遅延import（モジュール読込を軽量に保つ）

    today = datetime.now(JST).strftime("%Y-%m-%d")
    asyncio.run(run(DATA_DIR, collect.OUTPUT_PATH, today, genai.Client(api_key=api_key),
                    os.environ.get("GITHUB_TOKEN", "")))


if __name__ == "__main__":
    main()
