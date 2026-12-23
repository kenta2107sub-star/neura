import json
from datetime import datetime, timedelta, timezone

import pytest

from terms_store import (
    FIELDS,
    TERMS_PATH,
    find_duplicate,
    load_terms,
    normalize_name,
    save_terms,
    validate_term,
)


def source(n=1):
    return {"title": f"出典{n}", "url": f"https://example.com/{n}", "retrieved_at": "2026-12-23"}


def valid_term(**changes):
    term = {
        "id": "rag",
        "name": "RAG",
        "full_name": "Retrieval-Augmented Generation",
        "aliases": ["検索拡張生成"],
        "field": "RAG・データ",
        "kind": "term",
        "origin": "base",
        "order": 7,
        "short": "一言の説明",
        "detail": "あ" * 200,
        "use_cases": ["仕事での例1", "仕事での例2"],
        "table": None,
        "related_ids": ["chunk"],
        "source_article_url": None,
        "sources": [source()],
        "added_at": "2026-12-23",
    }
    term.update(changes)
    return term


def comparison(columns=3, row_width=None, rows=2, **changes):
    width = columns if row_width is None else row_width
    table = {"columns": ["列"] * columns, "rows": [["値"] * width for _ in range(rows)]}
    return valid_term(kind="comparison", table=table, sources=[source(1), source(2)], **changes)


KNOWN = {"chunk"}


def test_constants():
    assert FIELDS == (
        "AIの基礎", "RAG・データ", "エージェント・開発ツール", "設計・開発手法", "製造・材料", "ロボット・現場",
    )
    assert TERMS_PATH == "docs/data/terms.json"


@pytest.mark.parametrize(
    "term",
    [
        valid_term(),
        valid_term(short="あ" * 80, detail="あ" * 400, use_cases=["a", "b", "c"]),
        valid_term(short="あ", use_cases=["a"], related_ids=[], aliases=[], full_name=None),
        valid_term(origin="article", order=None, source_article_url="http://example.com/a"),
        valid_term(table={"columns": ["a"], "rows": [[""]]}),
        comparison(columns=4),
        {**comparison(), "kind": "methods"},
    ],
)
def test_validate_term_accepts_valid_term(term):
    assert validate_term(term, KNOWN) == []


@pytest.mark.parametrize(
    "change, message",
    [
        ({"id": "RAG_1"}, "id"),
        ({"id": "rag-"}, "id"),
        ({"id": "rag\n"}, "id"),
        ({"id": 1}, "id"),
        ({"name": "  "}, "name"),
        ({"full_name": 1}, "full_name"),
        ({"aliases": "RAG"}, "aliases"),
        ({"aliases": [None]}, "aliases"),
        ({"field": "その他"}, "field"),
        ({"field": []}, "field"),
        ({"kind": "word"}, "kind"),
        ({"kind": {}}, "kind"),
        ({"origin": "user"}, "origin"),
        ({"order": None}, "order"),
        ({"order": 0}, "order"),
        ({"order": True}, "order"),
        ({"order": "1"}, "order"),
        ({"origin": "article", "source_article_url": "https://example.com"}, "order"),
        ({"short": ""}, "short"),
        ({"short": "あ" * 81}, "short"),
        ({"short": None}, "short"),
        ({"detail": "あ" * 199}, "detail"),
        ({"detail": "あ" * 401}, "detail"),
        ({"detail": 200}, "detail"),
        ({"use_cases": []}, "use_cases"),
        ({"use_cases": ["a"] * 4}, "use_cases"),
        ({"use_cases": [""]}, "use_cases"),
        ({"use_cases": "a"}, "use_cases"),
        ({"kind": "comparison", "table": None, "sources": [source(1), source(2)]}, "table"),
        ({"kind": "methods", "table": None, "sources": [source(1), source(2)]}, "table"),
        ({"table": []}, "table"),
        ({"table": {"columns": [], "rows": [[]]}}, "table の columns"),
        ({"table": {"columns": [1], "rows": [["a"]]}}, "table の columns"),
        ({"table": {"columns": ["a"], "rows": []}}, "table の rows"),
        ({"table": {"columns": ["a"], "rows": ["a"]}}, "table の rows"),
        ({"table": {"columns": ["a"], "rows": [[1]]}}, "table の rows"),
        ({"table": {"columns": ["a"]}}, "table の rows"),
        ({"related_ids": ["missing"]}, "related_ids"),
        ({"related_ids": ["rag"]}, "related_ids"),
        ({"related_ids": [{}]}, "related_ids"),
        ({"related_ids": None}, "related_ids"),
        ({"origin": "article", "order": None, "source_article_url": None}, "source_article_url"),
        ({"origin": "article", "order": None, "source_article_url": "ftp://x/a"}, "source_article_url"),
        ({"source_article_url": 1}, "source_article_url"),
        ({"sources": []}, "sources"),
        ({"sources": None}, "sources"),
        ({"sources": ["x"]}, "sources[0]"),
        ({"sources": [{**source(), "title": ""}]}, "sources[0] の title"),
        ({"sources": [{**source(), "url": "http://example.com"}]}, "sources[0] の url"),
        ({"sources": [{**source(), "url": "https://"}]}, "sources[0] の url"),
        ({"sources": [{**source(), "url": "https://[x"}]}, "sources[0] の url"),
        ({"sources": [{**source(), "retrieved_at": "2026-13-01"}]}, "sources[0] の retrieved_at"),
        ({"sources": [{**source(), "url": "https://:443/a"}]}, "sources[0] の url"),
        ({"sources": [{**source(), "url": "https://user@/a"}]}, "sources[0] の url"),
        ({"sources": [{**source(), "url": " https://example.com"}]}, "sources[0] の url"),
        ({"sources": [{**source(), "url": "\x01https://a.com"}]}, "sources[0] の url"),
        ({"sources": [{**source(), "url": "https://example.com:abc/"}]}, "sources[0] の url"),
        ({"sources": [{**source(), "url": "https://exa\nmple.com"}]}, "sources[0] の url"),
        ({"sources": [{**source(), "url": "https://exa mple.com"}]}, "sources[0] の url"),
        ({"source_article_url": "https://exa mple.com"}, "source_article_url"),
        ({"added_at": "20261223"}, "added_at"),
        ({"added_at": "2026-02-30"}, "added_at"),
        ({"added_at": None}, "added_at"),
    ],
)
def test_validate_term_reports_violation(change, message):
    errors = validate_term(valid_term(**change), KNOWN | {"rag"})
    assert any(e.startswith(message) for e in errors), errors


@pytest.mark.parametrize("kind", ["comparison", "methods"])
def test_comparison_and_methods_need_two_sources(kind):
    errors = validate_term({**comparison(), "kind": kind, "sources": [source()]}, KNOWN)
    assert any("sources" in e for e in errors)


def test_table_row_width_and_column_limit():
    assert validate_term(comparison(columns=5), KNOWN)
    assert validate_term(comparison(columns=3, row_width=2), KNOWN)


@pytest.mark.parametrize("key", list(valid_term()))
def test_validate_term_reports_missing_key(key):
    term = valid_term()
    del term[key]
    assert any(key in e for e in validate_term(term, KNOWN))


@pytest.mark.parametrize("term", [None, [], "rag"])
def test_validate_term_reports_non_object(term):
    assert validate_term(term, KNOWN)


@pytest.mark.parametrize(
    "name", ["RAG", "ＲＡＧ", "rag", " R A G ", "R-A-G", "R・A・G", "検索拡張生成", "retrieval augmented generation"]
)
def test_find_duplicate_ignores_width_case_space_and_checks_aliases(name):
    assert find_duplicate(name, [], [valid_term()])["id"] == "rag"


def test_find_duplicate_checks_candidate_aliases():
    assert find_duplicate("別名", ["ｒａｇ"], [valid_term()])["id"] == "rag"


def test_find_duplicate_returns_none_for_new_or_blank_name():
    terms = [valid_term(full_name="", aliases=["・"]), valid_term(full_name=None)]
    assert find_duplicate("チャンク", ["chunk"], terms) is None
    assert find_duplicate("-", [""], terms) is None


@pytest.mark.parametrize(
    "url",
    [
        "https://example.com:443/a%20b?q=1&r=%E3%81%82#s",
        "https://ja.wikipedia.org/wiki/検索拡張生成",
    ],
)
def test_validate_term_accepts_normal_urls(url):
    term = valid_term(sources=[{**source(), "url": url}], source_article_url=url)
    assert validate_term(term, KNOWN) == []


@pytest.mark.parametrize("aliases", [None, 1, "RAG", {"a": 1}, [None, 1]])
def test_find_duplicate_ignores_malformed_aliases(aliases):
    terms = [valid_term(aliases=aliases)]
    assert find_duplicate("R", aliases, terms) is None
    assert find_duplicate("rag", aliases, terms)["id"] == "rag"


def test_normalize_name():
    assert normalize_name(" Ｖｅｃｔｏｒ－Ｓｅａｒｃｈ　・ DB ") == "vectorsearchdb"


def test_load_terms_returns_empty_data_when_file_is_missing(tmp_path):
    assert load_terms(tmp_path / "terms.json") == {"schema_version": 1, "terms": []}


@pytest.mark.parametrize(
    "content",
    [
        b"", b"{", b"\xff\xfe", b"[]", b'{"terms": []}', b'{"schema_version": 2, "terms": []}',
        b'{"schema_version": true, "terms": []}', b'{"schema_version": 1}',
        b'{"schema_version": 1, "terms": {}}', b'{"schema_version": 1, "terms": ["x"]}',
    ],
)
def test_load_terms_rejects_broken_file(tmp_path, content):
    path = tmp_path / "terms.json"
    path.write_bytes(content)
    with pytest.raises(ValueError, match="terms.json"):
        load_terms(path)


def test_save_terms_writes_utc_timestamp_and_round_trips(tmp_path):
    path = tmp_path / "data" / "terms.json"
    data = {"schema_version": 1, "terms": [valid_term()]}
    now = datetime(2026, 12, 23, 19, 0, 0, 123, tzinfo=timezone(timedelta(hours=9)))
    save_terms(str(path), data, now)
    text = path.read_text(encoding="utf-8")
    assert "検索拡張生成" in text and '\n  "terms"' in text
    assert load_terms(path) == {**data, "updated_at": "2026-12-23T10:00:00Z"}
    assert "updated_at" not in data
    assert [p.name for p in path.parent.iterdir()] == ["terms.json"]


def test_save_terms_keeps_old_file_when_writing_fails(tmp_path):
    path = tmp_path / "terms.json"
    path.write_text("old", encoding="utf-8")
    with pytest.raises(TypeError):
        save_terms(path, {"schema_version": 1, "terms": [object()]}, datetime.now(timezone.utc))
    assert path.read_text(encoding="utf-8") == "old"
    assert [p.name for p in tmp_path.iterdir()] == ["terms.json"]


@pytest.mark.parametrize("changes", [
    {"name": "RAG\n::error::"}, {"name": "R\x00AG"}, {"full_name": "Retrieval\u2028Generation"},
    {"aliases": ["別名", "検索\r拡張"]}, {"aliases": ["a\x7f"]},
])
def test_names_reject_control_characters_and_line_breaks(changes):
    errors = validate_term(valid_term(**changes), KNOWN)
    assert len(errors) == 1 and next(iter(changes)) in errors[0] and "制御文字" in errors[0]
