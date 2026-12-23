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
from report_format import cell, evidence_lines, log_line, url_cell
from term_builder import JST
from terms_store import load_terms, save_terms

TERM_BUDGET = 4  # 設計書 7-10
OSS_BUDGET = 5
SECRET_NAMES = ("GEMINI_API_KEY", "GITHUB_TOKEN")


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
        print(f"[WARN]  learn: {path} を読み込めないので、空として続ける ({log_line(e)})")
        return []
    return collected


async def _term_part(client, session, terms_path: str, articles: list, collected: list,
                     today: str) -> tuple[dict, bool]:
    """用語を1つ加える。(報告, terms.json を保存したか) を返す。加えた用語は報告の term に入れる。

    基礎リストの用語を反映する（terms.json ができる）までは、何もせずに待つ。
    """
    report = {"status": "error", "error": None}
    try:
        if not os.path.exists(terms_path):
            print(f"[INFO]  learn: 用語 waiting_for_seed（{terms_path} がまだない）")
            return {"status": "waiting_for_seed", "error": None}, False
        terms = load_terms(terms_path)  # 壊れていれば例外（上書きしない）
        seed = load_seed(SEED_PATH)
        before = len(terms["terms"])
        _, report = await add_article_term(
            client, session, terms, articles, collected, today, CallBudget(TERM_BUDGET), seed,
        )
        saved = len(terms["terms"]) > before
        if saved:
            save_terms(terms_path, terms, datetime.now(JST))
            report["term"] = terms["terms"][-1]
        print(f"[INFO]  learn: 用語 {report['status']} {report.get('added_id') or ''}".rstrip())
        return report, saved
    except Exception as e:
        print(f"[WARN]  learn: 用語の処理に失敗: {type(e).__name__} {log_line(e)}")
        return {**report, "status": "error", "error": f"{type(e).__name__} {e}"}, False


def _guide_count(articles: list) -> int:
    return sum(1 for a in articles if isinstance(a, dict) and "oss" in a)


async def _oss_part(client, session, token: str, digest_path: str, digest: dict,
                    collected: list) -> tuple[dict, int]:
    """OSS の使い方を加えて保存する。(報告, 加えて保存できた件数) を返す。"""
    articles = digest["articles"]
    before = _guide_count(articles)
    report = {"status": "done", "error": None, "results": []}
    try:
        await enrich(client, session, token, articles, collected, CallBudget(OSS_BUDGET), report["results"])
    except Exception as e:  # 途中まで加えた分は保存する
        report.update(status="error", error=f"{type(e).__name__} {e}")
        print(f"[WARN]  learn: OSS の処理に失敗: {type(e).__name__} {log_line(e)}")
    added = _guide_count(articles) - before
    if added:
        try:
            save_json(digest_path, digest)
        except Exception as e:
            report.update(status="error", error=f"保存できない: {type(e).__name__} {e}")
            print(f"[WARN]  learn: {digest_path} を保存できない: {type(e).__name__} {log_line(e)}")
            return report, 0
    print(f"[INFO]  learn: OSS {added}件")
    return report, added


def format_report(today: str, term_report: dict, oss_report: dict) -> str:
    """ジョブの概要に出す報告。モデルとページの文章はすべてエスケープする。"""
    lines = [f"## 学習データ {today}", "", f"### 用語: {term_report['status']}", ""]
    if term_report.get("error"):
        lines += [f"エラー: {cell(term_report['error'])}", ""]
    term = term_report.get("term")
    if term:
        table = term.get("table") or {}
        lines += [
            f"- id: {cell(str(term.get('id')))}",
            f"- 名前: {cell(' / '.join(filter(None, [term.get('name'), term.get('full_name'), *term.get('aliases', [])])))}",
            f"- 一言: {cell(term.get('short') or '')}",
            f"- 詳しく: {cell(term.get('detail') or '')}",
            *(f"- 場面: {cell(case)}" for case in term.get("use_cases") or []),
            *(f"- 表: {cell(' / '.join(row))}" for row in [table.get("columns") or [], *(table.get("rows") or [])] if row),
            "",
        ]
    candidates = term_report.get("candidates") or []
    if candidates:
        lines += ["| 候補 | 結果 | 理由 |", "|---|---|---|"]
        lines += [
            f"| {cell(c['name'])} | {c['status']} | {cell('、'.join(c.get('errors') or []))} |" for c in candidates
        ]
        lines.append("")
    for c in candidates:
        evidence = evidence_lines(c)
        if evidence:
            lines += [f"#### {cell(c['name'])}（{c['status']}）の出典と引用", "", *evidence, ""]

    lines += [f"### OSS: {oss_report['status']}", ""]
    if oss_report.get("error"):
        lines += [f"エラー: {cell(oss_report['error'])}", ""]
    results = oss_report.get("results") or []
    if results:
        lines += ["| リポジトリ | 結果 | 記事 | 理由 |", "|---|---|---|---|"]
        lines += [
            f"| {cell(r['repo'] or '')} | {r['status']} | {url_cell(str(r['url'] or ''))} | {cell(r['error'])} |"
            for r in results
        ]
    else:
        lines.append("対象のリポジトリなし")
    for r in results:
        guide = r.get("guide")
        if guide:
            lines += [
                "", f"#### {cell(guide['repo'])}", "",
                f"- 説明: {cell(guide['what'])}",
                *(f"- 導入: {cell(command)}" for command in guide["install"]),
                *(f"- 使用例: {cell(e['description'])}: {cell(e['code'])}" for e in guide["examples"]),
            ]
    return "\n".join(lines) + "\n"


def _write_summary(today: str, term_report: dict, oss_report: dict) -> None:
    """GITHUB_STEP_SUMMARY があれば報告を書き加える。秘密の値は伏せる。書けなくても処理は続ける。"""
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if not path:
        return
    try:
        text = format_report(today, term_report, oss_report)
        for value in filter(None, map(os.environ.get, SECRET_NAMES)):
            text = text.replace(value, "***").replace(cell(value), "***")
        with open(path, "a", encoding="utf-8", errors="replace") as f:
            f.write(text)
    except Exception as e:
        print(f"[WARN]  learn: 概要を書き込めない: {type(e).__name__} {log_line(e)}")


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
        print(f"[WARN]  learn: {digest_path} を読み込めないので終了 ({log_line(e)})")
        return result
    collected = _load_collected(collected_path)
    terms_path = os.path.join(data_dir, "terms.json")

    connector = aiohttp.TCPConnector(resolver=collect.PublicInternetResolver(), use_dns_cache=False)
    async with aiohttp.ClientSession(
        headers={"User-Agent": collect.USER_AGENT}, connector=connector,
    ) as session:
        term_report, term_saved = await _term_part(
            client, session, terms_path, digest["articles"], collected, today,
        )
        result["term"] = term_report["status"]
        if term_saved:
            result["changed"].append(terms_path)
        if result["term"] == "api_quota":
            oss_report = {"status": "skipped", "error": "API の上限に達したので省略"}
            print("[INFO]  learn: API の上限に達したので OSS を省略")
        else:
            oss_report, result["oss"] = await _oss_part(
                client, session, token, digest_path, digest, collected,
            )
            if result["oss"]:
                result["changed"].append(digest_path)

    _write_summary(today, term_report, oss_report)  # push に失敗しても残るように先に書く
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
