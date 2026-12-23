"""ジョブの概要（Markdown）とログに出す、外部の文章を無害にする。"""

from __future__ import annotations

import re

QUOTE_SHOWN_MAX = 1000


def cell(text: str) -> str:
    """記事やページ由来の文字列が表やMarkdownの記法として解釈されないようにする。"""
    text = " ".join(text.split()).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    return re.sub(r"([\\`|\[\]*_])", r"\\\1", text)


def url_cell(url: str) -> str:
    """URL が表やMarkdownの記法を壊さないようにする。"""
    return re.sub(r"[\s|<>\[\]`\\]", lambda m: f"%{ord(m.group()):02X}", url)


def log_line(text) -> str:
    """外部の文章を1行にする。行頭の "::" や "##[" が GitHub Actions の命令にならないようにする。"""
    return " ".join(str(text).split()).replace("##[", "## [")


def _quote_line(item) -> str:
    if not isinstance(item, dict):
        return f"- {cell(str(item)[:QUOTE_SHOWN_MAX])}"
    target, index, quote = (str(item.get(k)) for k in ("target", "source_index", "quote"))
    return f"- {cell(target[:40])}（資料 {cell(index[:10])}）: {cell(quote[:QUOTE_SHOWN_MAX])}"


def evidence_lines(entry: dict) -> list[str]:
    """build_term の報告にある出典と引用を、箇条書きにする。"""
    different = entry.get("different_meaning") or []
    lines = [
        f"- 資料 {i}: {url_cell(url)}" + ("（同じ意味と確認できないため不使用）" if i in different else "")
        for i, url in enumerate(entry.get("sources") or [])
    ]
    return lines + [_quote_line(item) for item in entry.get("evidence") or []]
