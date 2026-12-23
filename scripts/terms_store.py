"""用語データ（docs/data/terms.json）の読み書き・規則の検査・重複の判定（設計書 7-2）。"""

from __future__ import annotations

import json
import os
import re
import unicodedata
from datetime import date, datetime, timezone
from typing import Optional
from urllib.parse import urlparse

from schemas import Term

SCHEMA_VERSION = 1
TERMS_PATH = "docs/data/terms.json"
FIELDS: tuple[str, ...] = (
    "AIの基礎",
    "RAG・データ",
    "エージェント・開発ツール",
    "設計・開発手法",
    "製造・材料",
    "ロボット・現場",
)
KINDS = ("term", "comparison", "methods")
TABLE_KINDS = ("comparison", "methods")  # 表と2件以上の出典が必須
ORIGINS = ("base", "article")

ID_PATTERN = re.compile(r"[a-z0-9]+(-[a-z0-9]+)*")
DATE_PATTERN = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}")

SHORT_MAX = 80
DETAIL_MIN, DETAIL_MAX = 200, 400
USE_CASES_MAX = 3
COLUMNS_MAX = 4


def load_terms(path) -> dict:
    """用語データを読む。ファイルがなければ空データ、壊れていれば ValueError。"""
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    except FileNotFoundError:
        return {"schema_version": SCHEMA_VERSION, "terms": []}
    except ValueError as e:
        raise ValueError(f"{path} を読み込めません: {e}") from e

    if not isinstance(data, dict):
        raise ValueError(f"{path} の最上位がオブジェクトではありません")
    version = data.get("schema_version")
    if type(version) is not int or version != SCHEMA_VERSION:
        raise ValueError(f"{path} の schema_version が {SCHEMA_VERSION} ではありません: {version!r}")
    terms = data.get("terms")
    if not isinstance(terms, list) or not all(isinstance(t, dict) for t in terms):
        raise ValueError(f"{path} の terms が用語の配列ではありません")
    return data


def save_terms(path, data: dict, now: datetime) -> None:
    """updated_at を付けて保存する。同じフォルダの一時ファイルから置き換える。"""
    path = os.fspath(path)
    updated_at = now.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    tmp_path = f"{path}.tmp"
    try:
        with open(tmp_path, "w", encoding="utf-8") as f:
            json.dump({**data, "updated_at": updated_at}, f, ensure_ascii=False, indent=2)
        os.replace(tmp_path, path)
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)


def _is_text(value) -> bool:
    return isinstance(value, str) and value.strip() != ""


def has_control(text: str) -> bool:
    """制御文字か改行（U+2028・U+2029 を含む）があるか。"""
    return any(unicodedata.category(c) in ("Cc", "Zl", "Zp") for c in text)


def _is_date(value) -> bool:
    if not isinstance(value, str) or not DATE_PATTERN.fullmatch(value):
        return False
    try:
        date.fromisoformat(value)
    except ValueError:
        return False
    return True


def is_url(value, schemes: tuple[str, ...]) -> bool:
    """アプリが開ける URL か。"""
    # urlparse は空白や制御文字を黙って除くため、先に元の文字列を調べる（アプリは開けない）
    if not isinstance(value, str) or any(c.isspace() or unicodedata.category(c) == "Cc" for c in value):
        return False
    try:
        parsed = urlparse(value)
        parsed.port  # 不正なポートは ValueError
    except ValueError:
        return False
    return parsed.scheme in schemes and bool(parsed.hostname)


def _table_errors(table) -> list[str]:
    if not isinstance(table, dict):
        return ["table はオブジェクトにしてください"]
    columns, rows = table.get("columns"), table.get("rows")
    if not (
        isinstance(columns, list)
        and 1 <= len(columns) <= COLUMNS_MAX
        and all(isinstance(c, str) for c in columns)
    ):
        return [f"table の columns は1〜{COLUMNS_MAX}個の文字列にしてください"]
    if not (
        isinstance(rows, list)
        and rows
        and all(
            isinstance(row, list) and len(row) == len(columns) and all(isinstance(c, str) for c in row)
            for row in rows
        )
    ):
        return ["table の rows は1行以上で、各行を columns と同じ数の文字列にしてください"]
    return []


def _source_errors(sources, minimum: int) -> list[str]:
    if not isinstance(sources, list) or len(sources) < minimum:
        return [f"sources は{minimum}件以上にしてください"]
    errors = []
    for i, source in enumerate(sources):
        if not isinstance(source, dict):
            errors.append(f"sources[{i}] はオブジェクトにしてください")
            continue
        if not _is_text(source.get("title")):
            errors.append(f"sources[{i}] の title がありません")
        if not is_url(source.get("url"), ("https",)):
            errors.append(f"sources[{i}] の url は https の URL にしてください")
        if not _is_date(source.get("retrieved_at")):
            errors.append(f"sources[{i}] の retrieved_at は YYYY-MM-DD にしてください")
    return errors


def validate_term(term: Term, known_ids: set[str]) -> list[str]:
    """用語1件の違反の説明を返す（空なら合格）。

    id がファイル内で一意かは、呼び出し側が known_ids と find_duplicate で確認する。
    """
    if not isinstance(term, dict):
        return ["用語がオブジェクトではありません"]
    missing = [key for key in Term.__annotations__ if key not in term]
    errors = [f"{key} がありません" for key in missing]

    def check(key: str, ok, message: str) -> None:
        if key in term and not ok(term[key]):
            errors.append(f"{key} {message}")

    check("id", lambda v: isinstance(v, str) and ID_PATTERN.fullmatch(v),
          "は英小文字・数字をハイフンでつないだ形にしてください")
    check("name", _is_text, "が空です")
    check("full_name", lambda v: v is None or isinstance(v, str), "は文字列か null にしてください")
    check("aliases", lambda v: isinstance(v, list) and all(isinstance(a, str) for a in v),
          "は文字列の配列にしてください")
    for key in ("name", "full_name", "aliases"):
        value = term.get(key)
        if any(isinstance(v, str) and has_control(v) for v in (value if isinstance(value, list) else [value])):
            errors.append(f"{key} に制御文字か改行があります")
    check("field", lambda v: v in FIELDS, "が6分野のいずれでもありません")
    check("kind", lambda v: v in KINDS, f"は {'/'.join(KINDS)} のいずれかにしてください")
    check("origin", lambda v: v in ORIGINS, f"は {'/'.join(ORIGINS)} のいずれかにしてください")
    check("short", lambda v: _is_text(v) and len(v) <= SHORT_MAX, f"は1〜{SHORT_MAX}字にしてください")
    check("detail", lambda v: isinstance(v, str) and DETAIL_MIN <= len(v) <= DETAIL_MAX,
          f"は{DETAIL_MIN}〜{DETAIL_MAX}字にしてください")
    check("use_cases",
          lambda v: isinstance(v, list) and 1 <= len(v) <= USE_CASES_MAX and all(map(_is_text, v)),
          f"は1〜{USE_CASES_MAX}件の空でない文字列にしてください")
    check("related_ids",
          lambda v: isinstance(v, list)
          and all(isinstance(r, str) and r in known_ids and r != term.get("id") for r in v),
          "は自分以外の登録済みの id の配列にしてください")
    check("added_at", _is_date, "は YYYY-MM-DD にしてください")

    origin, kind = term.get("origin"), term.get("kind")
    if origin == "base":
        check("order", lambda v: type(v) is int and v >= 1, "は1以上の整数にしてください")
    elif origin == "article":
        check("order", lambda v: v is None, "は null にしてください")

    url = term.get("source_article_url")
    if "source_article_url" in term and (url is not None or origin == "article"):
        check("source_article_url", lambda v: is_url(v, ("http", "https")), "は http(s) の URL にしてください")

    needs_table = kind in TABLE_KINDS
    if "table" in term and (term["table"] is not None or needs_table):
        errors.extend(_table_errors(term["table"]))
    if "sources" in term:
        errors.extend(_source_errors(term["sources"], 2 if needs_table else 1))
    return errors


def normalize_name(name: str) -> str:
    """表記ゆれを除く（NFKC、小文字化、空白・ハイフン・中黒の除去）。"""
    return re.sub(r"[\s\-・]", "", unicodedata.normalize("NFKC", name).lower())


def _name_keys(names: list) -> set[str]:
    return {normalize_name(n) for n in names if isinstance(n, str)} - {""}


def _aliases(value) -> list:
    return value if isinstance(value, list) else []


def find_duplicate(name: str, aliases: list[str], terms: list[Term]) -> Optional[Term]:
    """name・aliases が既存の name・full_name・aliases と重なる用語を返す（なければ None）。"""
    keys = _name_keys([name, *_aliases(aliases)])
    for term in terms:
        if keys & _name_keys([term.get("name"), term.get("full_name"), *_aliases(term.get("aliases"))]):
            return term
    return None
