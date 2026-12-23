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
        "source_meanings": [{"source_index": 0, "same_meaning": True}],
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


def run(tmp_path, items, client, *, mode="build", limit=10, ids=None):
    return bst.run(write_seed(tmp_path, items), str(tmp_path / "terms.json"), mode, limit, client,
                   interval=0, ids=ids)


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
    broken = RuntimeError("broken answer")
    wrong = {**draft(), "short": ""}
    # 1件目は4回を使い切る。2件目は新しい予算で始まる
    client = FakeClient(broken, wrong, broken, broken, broken, draft())
    report = run(tmp_path, [item(1), item(2)], client)
    assert results(report) == {"term-1": "rejected", "term-2": "built"}
    assert client.calls == 6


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


def test_report_marks_sources_with_another_meaning(tmp_path, fetched):
    two = item(1, source_urls=["https://example.com/1", "https://example.com/2"])
    lines = bst.format_report(run(tmp_path, [two], FakeClient(draft()))).splitlines()
    assert "- 資料 0: https://example.com/1" in lines
    assert any(l.startswith("- 資料 1: https://example.com/2（") and "同じ意味" in l for l in lines)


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


# ── 項目を指定したやり直し ──

def test_ids_processes_only_those_items_in_seed_order(tmp_path, fetched):
    report = run(tmp_path, [item(1), item(2), item(3)], FakeClient(draft(), draft()),
                 limit=1, ids=["term-3", "term-2"])
    assert [(r["id"], r["result"]) for r in report["results"]] == [
        ("term-2", "built"), ("term-3", "built")]
    assert report["remaining"] == ["term-1"]


def test_ids_rebuilds_an_existing_term_and_keeps_added_at(tmp_path, fetched):
    run(tmp_path, [item(1), item(2)], FakeClient(draft(), draft()))
    data = load_terms(tmp_path / "terms.json")
    data["terms"][0]["added_at"] = "2026-01-01"
    save_terms(tmp_path / "terms.json", data, bst.datetime.now(bst.JST))
    client = FakeClient({**draft(), "short": "作り直した説明"})
    report = run(tmp_path, [item(1), item(2)], client, ids=["term-1"])
    term = saved(tmp_path)["term-1"]
    assert results(report) == {"term-1": "built"}
    assert (term["short"], term["added_at"]) == ("作り直した説明", "2026-01-01")
    assert [t["id"] for t in load_terms(tmp_path / "terms.json")["terms"]] == ["term-1", "term-2"]


@pytest.mark.parametrize("answer", ["wrong", "quota"])
def test_failed_rebuild_keeps_the_old_term(tmp_path, fetched, answer):
    run(tmp_path, [item(1)], FakeClient(draft()))
    before = (tmp_path / "terms.json").read_text(encoding="utf-8")
    wrong = {**draft(), "short": ""}
    client = FakeClient(TooMany("limit")) if answer == "quota" else FakeClient(wrong, wrong)
    report = run(tmp_path, [item(1)], client, ids=["term-1"])
    assert results(report) == {"term-1": "quota" if answer == "quota" else "rejected"}
    assert (tmp_path / "terms.json").read_text(encoding="utf-8") == before


def test_unknown_id_stops_before_network_and_gemini(tmp_path, fetched):
    client = FakeClient()
    with pytest.raises(ValueError, match="nope"):
        run(tmp_path, [item(1)], client, ids=["term-1", "nope"])
    assert fetched == [] and client.calls == 0


def test_ids_limit_check_sources_too(tmp_path, fetched):
    run(tmp_path, [item(1), item(2)], None, mode="check-sources", ids=["term-2"])
    assert fetched == ["https://example.com/2"]


@pytest.mark.parametrize("raw, code", [("nope", 1), (" , ", 1)])
def test_main_exits_1_on_bad_ids(tmp_path, fetched, raw, code):
    with pytest.raises(SystemExit) as e:
        bst.main(["--mode=check-sources", f"--ids={raw}", f"--seed={write_seed(tmp_path, [item(1)])}"])
    assert e.value.code == code
    assert fetched == []


def test_main_accepts_comma_separated_and_empty_ids(tmp_path, fetched):
    seed = write_seed(tmp_path, [item(1), item(2), item(3)])
    bst.main(["--mode=check-sources", "--ids= term-3 ,term-1,", f"--seed={seed}"])
    assert fetched == ["https://example.com/1", "https://example.com/3"]
    fetched.clear()
    bst.main(["--mode=check-sources", "--ids=", f"--seed={seed}"])
    assert len(fetched) == 3


@pytest.mark.parametrize("ids", [None, ["term-1"]])
def test_id_used_by_an_article_term_is_reported_and_kept(tmp_path, fetched, ids):
    run(tmp_path, [item(1)], FakeClient(draft()))
    data = load_terms(tmp_path / "terms.json")
    data["terms"][0].update(origin="article", order=None, name="別のもの", aliases=[],
                            source_article_url="https://example.com/a")
    save_terms(tmp_path / "terms.json", data, bst.datetime.now(bst.JST))
    before = (tmp_path / "terms.json").read_text(encoding="utf-8")
    fetched.clear()
    client = FakeClient()
    report = run(tmp_path, [item(1)], client, ids=ids)
    assert results(report) == {"term-1": "id_clash"}
    assert report["results"][0]["errors"] and report["remaining"] == ["term-1"]
    assert client.calls == 0 and fetched == []
    assert (tmp_path / "terms.json").read_text(encoding="utf-8") == before
    assert "id_clash 1件" in bst.format_report(report)

    run(tmp_path, [item(1), item(2, related_ids=["term-1"])], FakeClient(draft()))
    assert saved(tmp_path)["term-2"]["related_ids"] == []  # 記事由来の別の用語にはつながない


# ── 作成済みの用語の更新 ──

def test_build_refreshes_base_terms_from_seed_but_not_kind(tmp_path, fetched):
    run(tmp_path, [item(1)], FakeClient(draft()))
    changed = item(1, name="新しい名前", full_name="New Name", aliases=["新しい別名"],
                   field="製造・材料", order=9, kind="comparison",
                   source_urls=["https://example.com/1", "https://example.org/1"])
    report = run(tmp_path, [changed], FakeClient())
    term = saved(tmp_path)["term-1"]
    assert (term["name"], term["full_name"], term["aliases"], term["field"], term["order"]) == (
        "新しい名前", "New Name", ["新しい別名"], "製造・材料", 9)
    assert term["kind"] == "term"
    assert report["refresh_errors"] == []


def test_refresh_keeps_old_values_when_the_term_would_be_invalid(tmp_path, fetched):
    run(tmp_path, [item(1)], FakeClient(draft()))
    data = load_terms(tmp_path / "terms.json")
    data["terms"][0]["short"] = ""  # 手で壊した用語は、更新せずに報告する
    save_terms(tmp_path / "terms.json", data, bst.datetime.now(bst.JST))
    report = run(tmp_path, [item(1, name="新しい名前")], FakeClient())
    assert saved(tmp_path)["term-1"]["name"] == "用語1"
    assert [e["id"] for e in report["refresh_errors"]] == ["term-1"]
    assert "term-1" in bst.format_report(report).split("更新できなかった用語")[1]


def test_ambiguous_aliases_are_not_in_the_seed():
    aliases = {a for t in real_seed() for a in t["aliases"]}
    assert not aliases & {"DOE", "PI", "情報学", "微調整", "MAS", "MI", "Token",
                          "Informatics", "Chunk", "Embedding", "Guardrails", "関数呼び出し"}


# ── ワークフロー ──

def workflow(name):
    with open(os.path.join(ROOT, ".github", "workflows", name), encoding="utf-8") as f:
        return f.read()


@pytest.mark.parametrize("name", ["terms_seed.yml", "backfill.yml"])
def test_rerun_pushes_a_different_branch(name):
    assert re.search(r'GITHUB_RUN_ATTEMPT.*-gt 1[\s\S]*BRANCH="\$BRANCH-\$GITHUB_RUN_ATTEMPT"', workflow(name))


def test_seed_workflow_passes_ids_and_key_only_for_build():
    text = workflow("terms_seed.yml")
    assert "GEMINI_API_KEY: ${{ inputs.mode == 'build' && secrets.GEMINI_API_KEY || '' }}" in text
    assert "IDS: ${{ inputs.ids }}" in text and '--ids="$IDS"' in text
