"""ジョブの概要に出す Markdown の報告で、外部の文章を無害にする。"""

from __future__ import annotations

import re


def cell(text: str) -> str:
    """記事やページ由来の文字列が表やMarkdownの記法として解釈されないようにする。"""
    text = " ".join(text.split()).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    return re.sub(r"([\\`|\[\]*_])", r"\\\1", text)


def url_cell(url: str) -> str:
    """URL が表やMarkdownの記法を壊さないようにする。"""
    return re.sub(r"[\s|<>\[\]`\\]", lambda m: f"%{ord(m.group()):02X}", url)
