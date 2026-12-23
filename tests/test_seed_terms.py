import json
import os
import re
from types import SimpleNamespace
from urllib.parse import urlsplit

import pytest

import build_seed_terms as bst
from term_builder import SourceText
from terms_store import load_terms, normalize_name, save_terms, validate_term

ROOT = os.path.join(os.path.dirname(__file__), "..")
SEED_PATH = os.path.join(ROOT, "config", "terms_seed.json")
TEXT = "これは用語を説明する出典の本文です。仕組みと使いどころを述べています。"


def real_seed():
    with open(SEED_PATH, encoding="utf-8") as f:
        return json.load(f)["terms"]


def appendix_rows():
    with open(os.path.join(ROOT, "design", "neura_ios_design.md"), encoding="utf-8") as f:
        body = f.read().split("## 付録A.", 1)[1]
    return [
        [c.strip() for c in line.strip("|").split("|")]
        for line in body.splitlines() if re.match(r"\|\s*\d+\s*\|", line)
    ]


def test_seed_matches_design_appendix():
    rows = appendix_rows()
    seed = sorted(real_seed(), key=lambda t: t["order"])
    assert len(rows) == len(seed) == 60
    kinds = {"単語": "term", "比較": "comparison", "方法の一覧": "methods"}
    for (number, field, name, kind), item in zip(rows, seed):
        assert (item["order"], item["field"], item["kind"]) == (int(number), field, kinds[kind])
        assert name in (item["name"], f"{item['name']}（{item['full_name']}）")


def test_seed_rules():
    seed = real_seed()
    ids = [t["id"] for t in seed]
    assert len(set(ids)) == len(ids)
    assert bst.validate_seed(seed) == []
    for item in seed:
        assert 1 <= len(item["related_ids"]) <= 4
        assert set(item["related_ids"]) <= set(ids) - {item["id"]}
        assert all(u.startswith("https://") for u in item["source_urls"])
        if item["kind"] != "term":
            assert len({urlsplit(u).hostname for u in item["source_urls"]}) >= 2, item["id"]
        else:
            assert item["source_urls"]


def test_seed_names_and_aliases_do_not_collide():
    owners = {}
    for item in real_seed():
        for name in [item["name"], item["full_name"], *item["aliases"]]:
            if name:
                owners.setdefault(normalize_name(name), set()).add(item["id"])
    assert {k: v for k, v in owners.items() if len(v) > 1} == {}


def test_comparisons_list_the_individual_names():
    aliases = {t["id"]: t["aliases"] for t in real_seed()}
    assert {"ETL", "ELT"} <= set(aliases["etl-vs-elt"])
    assert {"PLC", "SCADA", "MES"} <= set(aliases["plc-scada-mes"])


# ── 一括作成 ──

def item(n, **extra):
    return {
        "id": f"term-{n}", "name": f"用語{n}", "full_name": None, "aliases": [f"別名{n}"],
        "field": "AIの基礎", "kind": "term", "order": n,
        "related_ids": [], "source_urls": [f"https://example.com/{n}"], **extra,
    }


def draft():
    return {
        "short": "説明の一言", "detail": "あ" * 200, "use_cases": ["会議での説明"], "table": None,
        "evidence": [
            {"target": t, "source_index": 0, "quote": TEXT[:20]} for t in ("short", "detail")
        ],
    }


class FakeClient:
    def __init__(self, *responses):
        self.responses = list(responses)
        self.calls = 0
        self.models = SimpleNamespace(generate_content=self._generate)

    def _generate(self, **_):
        self.calls += 1
        response = self.responses.pop(0)
        if isinstance(response, Exception):
            raise response
        return SimpleNamespace(text=json.dumps(response, ensure_ascii=False))


class TooMany(Exception):
    code = 429


@pytest.fixture
def fetched(monkeypatch):
    urls = []

    async def fake_fetch(session, url, max_chars=20000):
        urls.append(url)
        if "broken" in url:
            return None
        return SourceText(title=f"題 {url}", url=url, text=TEXT * 10 + url, retrieved_at="2026-12-20")

    monkeypatch.setattr(bst, "fetch_source", fake_fetch)
    return urls


def write_seed(tmp_path, items):
    path = tmp_path / "seed.json"
    path.write_text(json.dumps({"terms": items}, ensure_ascii=False), encoding="utf-8")
    return str(path)


def run(tmp_path, items, client, *, mode="build", limit=10):
    return bst.run(write_seed(tmp_path, items), str(tmp_path / "terms.json"), mode, limit, client,
                   interval=0)


def saved(tmp_path):
    return {t["id"]: t for t in load_terms(tmp_path / "terms.json")["terms"]}


def results(report):
    return {r["id"]: r["result"] for r in report["results"]}


def test_build_saves_valid_base_terms(tmp_path, fetched):
    report = run(tmp_path, [item(1)], FakeClient(draft()))
    term = saved(tmp_path)["term-1"]
    assert results(report) == {"term-1": "built"}
    assert (term["origin"], term["order"]) == ("base", 1)
    assert validate_term(term, {"term-1"}) == []
    assert report["results"][0]["evidence"][0]["quote"] == TEXT[:20]


def test_build_skips_finished_terms(tmp_path, fetched):
    run(tmp_path, [item(1)], FakeClient(draft()))
    before = (tmp_path / "terms.json").read_text(encoding="utf-8")
    client = FakeClient()
    report = run(tmp_path, [item(1)], client)
    assert results(report) == {"term-1": "skipped"}
    assert client.calls == 0
    assert (tmp_path / "terms.json").read_text(encoding="utf-8") == before


def test_build_skips_name_already_used_by_an_article_term(tmp_path, fetched):
    run(tmp_path, [item(1)], FakeClient(draft()))
    data = load_terms(tmp_path / "terms.json")
    data["terms"][0].update(id="from-article", origin="article", order=None, name="用語2", aliases=[])
    save_terms(tmp_path / "terms.json", data, bst.datetime.now(bst.JST))
    client = FakeClient()
    report = run(tmp_path, [item(2)], client)
    assert results(report) == {"term-2": "skipped"}
    assert client.calls == 0


def test_build_attempts_at_most_limit_items_in_order(tmp_path, fetched):
    items = [item(2), item(1), item(3)]
    report = run(tmp_path, items, FakeClient(draft()), limit=1)
    assert results(report) == {"term-1": "built", "term-2": "skipped", "term-3": "skipped"}
    assert report["remaining"] == ["term-2", "term-3"]
    assert fetched == ["https://example.com/1"]


def test_quota_keeps_finished_terms(tmp_path, fetched):
    client = FakeClient(draft(), draft(), TooMany("limit"))
    report = run(tmp_path, [item(n) for n in (1, 2, 3, 4)], client)
    assert sorted(saved(tmp_path)) == ["term-1", "term-2"]
    assert results(report) == {
        "term-1": "built", "term-2": "built", "term-3": "quota", "term-4": "quota"}
    assert report["remaining"] == ["term-3", "term-4"]
    assert client.calls == 3


def test_one_bad_source_does_not_stop_others(tmp_path, fetched):
    bad = item(1, source_urls=["https://example.com/broken"])
    client = FakeClient(draft())
    report = run(tmp_path, [bad, item(2)], client)
    assert results(report) == {"term-1": "no_sources", "term-2": "built"}
    assert client.calls == 1


def test_rejected_term_uses_at_most_two_drafts_and_lists_errors(tmp_path, fetched):
    wrong = {**draft(), "short": ""}
    report = run(tmp_path, [item(1), item(2)], FakeClient(wrong, wrong, draft()))
    assert results(report) == {"term-1": "rejected", "term-2": "built"}
    assert report["results"][0]["errors"]


def test_each_item_gets_at_most_four_requests(tmp_path, fetched, monkeypatch):
    monkeypatch.setattr("gemini_client.time.sleep", lambda _: None)
    client = FakeClient(RuntimeError("x"), RuntimeError("x"), draft())
    report = run(tmp_path, [item(1), item(2)], client)
    assert results(report) == {"term-1": "rejected", "term-2": "built"}
    assert bst.ITEM_BUDGET == 4


def test_related_ids_limited_to_built_terms(tmp_path, fetched):
    items = [item(1, related_ids=["term-2"]), item(2, related_ids=["term-1"])]
    run(tmp_path, items, FakeClient(draft()), limit=1)
    assert saved(tmp_path)["term-1"]["related_ids"] == []
    run(tmp_path, items, FakeClient(draft()), limit=1)
    assert saved(tmp_path)["term-1"]["related_ids"] == ["term-2"]
    assert saved(tmp_path)["term-2"]["related_ids"] == ["term-1"]


def test_build_waits_between_items_only(tmp_path, fetched, monkeypatch):
    waits = []
    monkeypatch.setattr(bst.time, "sleep", waits.append)
    bst.run(write_seed(tmp_path, [item(1), item(2)]), str(tmp_path / "terms.json"), "build", 10,
            FakeClient(draft(), draft()), interval=5)
    assert waits == [5]


# ── 出典の確認 ──

def test_check_sources_reports_each_url_and_writes_nothing(tmp_path, fetched):
    items = [item(1, source_urls=["https://example.com/1", "https://example.com/broken"]), item(2)]
    report = run(tmp_path, items, None, mode="check-sources", limit=1)
    assert [(r["id"], r["url"], r["ok"]) for r in report["results"]] == [
        ("term-1", "https://example.com/1", True),
        ("term-1", "https://example.com/broken", False),
        ("term-2", "https://example.com/2", True),
    ]
    assert report["results"][0]["chars"] > 0 and report["results"][0]["title"]
    assert not (tmp_path / "terms.json").exists()


def test_check_sources_fetches_at_most_five_at_once(tmp_path, monkeypatch):
    active, peak = [0], [0]

    async def slow_fetch(session, url, max_chars=20000):
        active[0] += 1
        peak[0] = max(peak[0], active[0])
        await bst.asyncio.sleep(0.01)
        active[0] -= 1
        return None

    monkeypatch.setattr(bst, "fetch_source", slow_fetch)
    run(tmp_path, [item(n) for n in range(1, 13)], None, mode="check-sources")
    assert peak[0] == 5


# ── 不正な seed、報告 ──

@pytest.mark.parametrize("broken", [
    item(1, source_urls=[]),
    item(1, source_urls=["http://example.com/1"]),
    item(1, kind="comparison"),
    item(1, field="その他"),
    item(1, related_ids=["missing"]),
    item(1, id="Term 1"),
    item(1, order=None),
    item(1, aliases=["用語2"]),
    {"id": "term-1"},
])
def test_bad_seed_stops_before_network_and_gemini(tmp_path, fetched, broken):
    client = FakeClient()
    with pytest.raises(ValueError):
        run(tmp_path, [broken, item(2), item(3), item(4)], client)
    assert fetched == [] and client.calls == 0


def test_main_exits_1_on_bad_seed(tmp_path, fetched, capsys):
    with pytest.raises(SystemExit) as e:
        bst.main(["--mode=check-sources", f"--seed={write_seed(tmp_path, [{'id': 'x'}])}"])
    assert e.value.code == 1
    assert fetched == []
    assert "[ERROR]" in capsys.readouterr().out


def test_main_build_writes_summary_and_report_file(tmp_path, fetched, monkeypatch):
    from google import genai

    monkeypatch.setenv("GEMINI_API_KEY", "dummy")
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(tmp_path / "summary.md"))
    monkeypatch.setattr(genai, "Client", lambda api_key: FakeClient(draft(), TooMany("limit")))
    bst.main(["--mode=build", "--interval=0", f"--seed={write_seed(tmp_path, [item(1), item(2)])}",
              f"--terms={tmp_path / 'terms.json'}", f"--report={tmp_path / 'report.md'}"])
    report = (tmp_path / "report.md").read_text(encoding="utf-8")
    assert report == (tmp_path / "summary.md").read_text(encoding="utf-8")
    assert "built" in report and "quota" in report and TEXT[:20] in report


def test_report_escapes_model_and_page_text():
    nasty = "<img src=x>\n## 見出し | [a](https://evil.example)"
    build = bst.format_report({"mode": "build", "remaining": [], "results": [{
        "id": "a", "name": "A", "result": "rejected", "errors": [nasty],
        "evidence": [{"target": nasty, "source_index": 0, "quote": nasty}],
        "sources": ["https://example.com/a"],
    }]})
    check = bst.format_report({"mode": "check-sources", "results": [{
        "id": "a", "url": "https://example.com/|x", "ok": True, "chars": 1, "title": nasty}]})
    for text in (build, check):
        assert "<img" not in text and "\n## 見出し" not in text and "[a](" not in text
    assert "|x" not in check
