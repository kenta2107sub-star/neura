"""過去の本文の補完（backfill_bodies）の単体テスト。通信と Gemini はすべて差し替える。"""

import json
from unittest.mock import AsyncMock, MagicMock, patch

import pytest

import backfill_bodies
from gemini_client import GeminiError, QuotaExceeded


def _article(url, translation=None, title="題"):
    return {"url": url, "title_ja": title, "summary_ja": "要約", "key_points": ["点"],
            "translation_ja": translation, "category": "研究", "importance": 4,
            "source": "RSS", "published_at": "2026-12-01T00:00:00Z"}


def _write(data_dir, name, *articles):
    path = data_dir / f"{name}.json"
    data = {"date": name[:10], "time": "19:00", "generated_at": "x", "articles": list(articles)}
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    return path


def _articles(path):
    return json.loads(path.read_text(encoding="utf-8"))["articles"]


@pytest.fixture
def fetch():
    with patch("collect.fetch_body_text", new=AsyncMock(return_value="元の本文")) as mock:
        yield mock


@pytest.fixture
def generate():
    with patch("summarize.generate_json", return_value={"translation_ja": "訳\\n2行目"}) as mock:
        yield mock


def _run(data_dir, *, limit=10, dry_run=False, since="2026-12-01", until=None):
    return backfill_bodies.backfill(str(data_dir), since, limit, dry_run, MagicMock(), until=until)


def test_find_targets_selects_empty_bodies_since_date(tmp_path):
    _write(tmp_path, "2026-11-30_19", _article("https://x.com/nov"))
    first = _write(tmp_path, "2026-12-01_13", _article("https://x.com/1", "訳あり"), _article("https://x.com/2"))
    second = _write(tmp_path, "2026-12-02_19", _article("https://x.com/3", "  "))
    (tmp_path / "index.json").write_text('{"digests": []}', encoding="utf-8")
    (tmp_path / "collect_status.json").write_text("{}", encoding="utf-8")

    assert backfill_bodies.find_targets(str(tmp_path), "2026-12-01") == [(str(first), 1), (str(second), 0)]


def test_find_targets_stops_at_until(tmp_path):
    first = _write(tmp_path, "2026-12-01_13", _article("https://x.com/1"))
    _write(tmp_path, "2026-12-02_19", _article("https://x.com/2"))

    found = backfill_bodies.find_targets(str(tmp_path), "2026-12-01", until="2026-12-01")

    assert found == [(str(first), 0)]


def test_find_targets_until_defaults_to_today(tmp_path):
    _write(tmp_path, "2999-01-01_19", _article("https://x.com/future"))

    assert backfill_bodies.find_targets(str(tmp_path), "2026-12-01") == []


def test_backfill_changes_only_translation(tmp_path, fetch, generate):
    path = _write(tmp_path, "2026-12-01_19", _article("https://x.com/1"), _article("https://x.com/2", "既存"))
    before = path.read_text(encoding="utf-8")

    report = _run(tmp_path)

    # 書式も含めて、空だった訳文の1行だけが変わる
    expected = before.replace('"translation_ja": null', '"translation_ja": "訳\\n2行目"')
    assert path.read_text(encoding="utf-8") == expected
    assert report == [{"url": "https://x.com/1", "title": "題", "body_chars": 4, "result": "filled"}]
    assert fetch.call_args.args[1] == "https://x.com/1"


def test_dry_run_writes_nothing(tmp_path, fetch, generate):
    path = _write(tmp_path, "2026-12-01_19", _article("https://x.com/1"))
    before = path.read_bytes()

    report = _run(tmp_path, dry_run=True)

    assert path.read_bytes() == before
    assert [r["result"] for r in report] == ["filled"]
    assert generate.call_count == 1


def test_fetch_failure_does_not_call_gemini(tmp_path, fetch, generate):
    path = _write(tmp_path, "2026-12-01_19", _article("https://x.com/1"))
    before = path.read_bytes()
    fetch.return_value = None

    report = _run(tmp_path)

    assert generate.call_count == 0
    assert (report[0]["result"], report[0]["body_chars"]) == ("fetch_failed", 0)
    assert path.read_bytes() == before


@pytest.mark.parametrize("response", [{"translation_ja": "  "}, {"translation_ja": None}, {}, []])
def test_empty_model_output_is_reported_and_not_written(tmp_path, fetch, generate, response):
    path = _write(tmp_path, "2026-12-01_19", _article("https://x.com/1"))
    before = path.read_bytes()
    generate.return_value = response

    assert [r["result"] for r in _run(tmp_path)] == ["model_returned_null"]
    assert path.read_bytes() == before


def test_model_error_continues_with_next_article(tmp_path, fetch, generate):
    path = _write(tmp_path, "2026-12-01_19", _article("https://x.com/1"), _article("https://x.com/2"))
    generate.side_effect = [GeminiError("x"), {"translation_ja": "訳2"}]

    assert [r["result"] for r in _run(tmp_path)] == ["model_error", "filled"]
    assert [a["translation_ja"] for a in _articles(path)] == [None, "訳2"]


def test_quota_stops_and_keeps_finished(tmp_path, fetch, generate):
    first = _write(tmp_path, "2026-12-01_19", _article("https://x.com/1"))
    second = _write(tmp_path, "2026-12-02_19", _article("https://x.com/2"), _article("https://x.com/3"))
    generate.side_effect = [{"translation_ja": "訳1"}, QuotaExceeded("429")]

    report = _run(tmp_path)

    assert [r["result"] for r in report] == ["filled", "quota", "quota"]
    assert generate.call_count == 2
    assert _articles(first)[0]["translation_ja"] == "訳1"
    assert [a["translation_ja"] for a in _articles(second)] == [None, None]


def test_limit_counts_attempted_articles_oldest_first(tmp_path, fetch, generate):
    _write(tmp_path, "2026-12-02_19", _article("https://x.com/3"))
    _write(tmp_path, "2026-12-01_19", _article("https://x.com/1"), _article("https://x.com/2"))
    fetch.side_effect = [None, "本文"]

    report = _run(tmp_path, limit=2)

    assert [r["url"] for r in report] == ["https://x.com/1", "https://x.com/2"]
    assert [r["result"] for r in report] == ["fetch_failed", "filled"]
    assert fetch.call_count == 2


def test_report_table_is_not_broken_by_titles():
    table = backfill_bodies.format_report(
        [{"url": "https://x.com/a|b", "title": "a|b\nc\\|d ![x](y) <img>", "body_chars": 3, "result": "filled"}],
        dry_run=True,
    )

    row = table.strip().splitlines()[-1]
    assert row.startswith("| ") and row.endswith(" |")
    assert row.replace("\\\\", "").replace("\\|", "").count("|") == 5  # 4列のまま
    assert "![x]" not in row and "<img>" not in row
    assert "https://x.com/a%7Cb" in row
    assert "dry run" in table


def test_main_writes_summary(tmp_path, monkeypatch, fetch, generate):
    path = _write(tmp_path, "2026-12-01_19", _article("https://x.com/1"))
    before = path.read_bytes()
    summary = tmp_path / "summary.md"
    monkeypatch.setenv("GEMINI_API_KEY", "dummy")
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    monkeypatch.setattr(backfill_bodies, "DATA_DIR", str(tmp_path))

    with patch("google.genai.Client"):
        backfill_bodies.main(["--limit", "5", "--dry-run"])

    assert path.read_bytes() == before
    text = summary.read_text(encoding="utf-8")
    assert "https://x.com/1" in text and "filled" in text


@pytest.mark.parametrize("args", [["--limit", "0"], ["--limit", "-1"], ["--since", "12/01"], ["--until", "x"]])
def test_main_rejects_bad_arguments(args):
    with pytest.raises(SystemExit) as exc:
        backfill_bodies.main(args)
    assert exc.value.code == 2
