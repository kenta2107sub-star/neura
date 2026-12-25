import asyncio
import json
import re
import subprocess
from pathlib import Path

import pytest

import archive
import collect
import learn

TODAY = "2026-12-23"
WORKFLOW = Path(__file__).resolve().parent.parent / ".github" / "workflows" / "daily.yml"
GUIDE = {"repo": "o/n"}


def _write(path: Path, data) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    return path


def _read(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def _digest(data_dir: Path, hour: str = "19", date: str = TODAY) -> Path:
    return _write(data_dir / f"{date}_{hour}.json",
                  {"date": date, "articles": [{"url": "https://example.com/a", "title_ja": "記事"}]})


@pytest.fixture
def env(tmp_path, monkeypatch):
    """用語と OSS の処理と git を差し替える。呼び出しは calls に残す。"""
    calls = {"order": [], "commits": [], "term": None, "oss": None}

    async def add_term(client, session, terms, articles, collected, today, budget, seed):
        calls["order"].append("term")
        calls["session"] = {"resolver": session.connector._resolver,
                            "dns_cache": session.connector.use_dns_cache,
                            "user_agent": session.headers.get("User-Agent")}
        calls["term"] = {"collected": collected, "today": today, "limit": budget.limit,
                         "seed": len(seed), "budget": budget}
        terms["terms"].append({"id": "new-term"})
        return True, {"status": "added", "added_id": "new-term"}

    async def enrich(client, session, token, articles, collected, budget, results):
        calls["order"].append("oss")
        calls["oss_session_is_safe"] = isinstance(session.connector._resolver,
                                                  collect.PublicInternetResolver)
        calls["oss"] = {"token": token, "collected": collected, "limit": budget.limit, "budget": budget}
        articles[0]["oss"] = GUIDE
        return 1

    monkeypatch.setattr(learn, "add_article_term", add_term)
    monkeypatch.setattr(learn, "enrich", enrich)
    monkeypatch.setattr(learn, "commit_and_push",
                        lambda message, paths: calls["commits"].append((message, list(paths))))
    monkeypatch.setattr(learn, "SEED_PATH", str(WORKFLOW.parents[2] / "config" / "terms_seed.json"))
    calls["data"] = tmp_path / "data"
    _write(calls["data"] / "terms.json", {"schema_version": 1, "terms": []})
    monkeypatch.delenv("GITHUB_STEP_SUMMARY", raising=False)
    calls["collected"] = _write(tmp_path / "collected.json", [{"url": "https://example.com/a"}])
    return calls


def _run(env, client=None):
    return asyncio.run(learn.run(str(env["data"]), str(env["collected"]), TODAY, client, "tok"))


def test_adds_term_and_oss_and_commits_both_paths(env, capsys):
    digest = _digest(env["data"])
    result = _run(env)
    terms = env["data"] / "terms.json"
    assert env["order"] == ["term", "oss"]
    assert (env["term"]["limit"], env["oss"]["limit"]) == (4, 5)
    assert env["term"]["budget"] is not env["oss"]["budget"]
    assert env["term"]["today"] == TODAY and env["term"]["seed"] == 60
    assert env["oss"]["token"] == "tok"
    assert env["term"]["collected"] == [{"url": "https://example.com/a"}]
    assert _read(terms)["terms"] == [{"id": "new-term"}]
    assert _read(digest)["articles"][0]["oss"] == GUIDE
    assert env["commits"] == [(f"chore: add learning data {TODAY}", [str(terms), str(digest)])]
    assert result == {"term": "added", "oss": 1, "changed": [str(terms), str(digest)]}
    out = capsys.readouterr().out
    assert "[INFO]  learn: 用語 added new-term" in out
    assert "[INFO]  learn: OSS 1件" in out


def test_parts_receive_public_internet_session(env):
    _digest(env["data"])
    _run(env)
    assert isinstance(env["session"]["resolver"], collect.PublicInternetResolver)
    assert env["session"]["dns_cache"] is False
    assert env["session"]["user_agent"] == collect.USER_AGENT
    assert env["oss_session_is_safe"]


def test_oss_is_saved_when_term_fails(env, monkeypatch):
    async def boom(*args):
        raise RuntimeError("x")

    monkeypatch.setattr(learn, "add_article_term", boom)
    digest = _digest(env["data"])
    result = _run(env)
    assert result["term"] == "error"
    assert _read(env["data"] / "terms.json")["terms"] == []
    assert _read(digest)["articles"][0]["oss"] == GUIDE
    assert env["commits"][0][1] == [str(digest)]


def test_term_is_saved_when_oss_fails(env, monkeypatch):
    async def boom(*args):
        raise RuntimeError("x")

    monkeypatch.setattr(learn, "enrich", boom)
    digest = _digest(env["data"])
    before = digest.read_bytes()
    _run(env)
    terms = env["data"] / "terms.json"
    assert _read(terms)["terms"] == [{"id": "new-term"}]
    assert digest.read_bytes() == before
    assert env["commits"][0][1] == [str(terms)]


def test_guides_added_before_oss_failure_are_saved(env, monkeypatch):
    async def partial(client, session, token, articles, collected, budget, results):
        articles[0]["oss"] = GUIDE
        raise RuntimeError("x")

    monkeypatch.setattr(learn, "enrich", partial)
    digest = _digest(env["data"])
    result = _run(env)
    assert result["oss"] == 1
    assert _read(digest)["articles"][0]["oss"] == GUIDE
    assert str(digest) in env["commits"][0][1]


def test_no_changes_means_no_commit(env, monkeypatch):
    async def no_term(*args):
        return False, {"status": "not_added", "added_id": None}

    async def no_oss(*args):
        return 0

    monkeypatch.setattr(learn, "add_article_term", no_term)
    monkeypatch.setattr(learn, "enrich", no_oss)
    digest = _digest(env["data"])
    before = digest.read_bytes()
    assert _run(env)["changed"] == []
    assert env["commits"] == []
    assert digest.read_bytes() == before
    assert _read(env["data"] / "terms.json")["terms"] == []


@pytest.mark.parametrize("other_date", [None, "2026-12-22"])
def test_no_digest_for_today_changes_nothing(env, other_date, capsys):
    if other_date:
        _digest(env["data"], date=other_date)
    assert _run(env)["changed"] == []
    assert env["order"] == [] and env["commits"] == []
    assert "配信ファイルがない" in capsys.readouterr().out


def test_updates_only_latest_digest_file(env):
    old, new = _digest(env["data"], "07"), _digest(env["data"], "19")
    before = old.read_bytes()
    _run(env)
    assert old.read_bytes() == before
    assert _read(new)["articles"][0]["oss"] == GUIDE
    assert str(old) not in env["commits"][0][1]


@pytest.mark.parametrize("content", ["{", "[]", '{"articles": {}}'])
def test_broken_digest_changes_nothing(env, content):
    (env["data"] / f"{TODAY}_19.json").write_text(content, encoding="utf-8")
    assert _run(env)["changed"] == []
    assert env["order"] == [] and env["commits"] == []


@pytest.mark.parametrize("content", [None, "{", "{}"])
def test_missing_or_broken_collected_is_empty_list(env, content):
    _digest(env["data"])
    if content is None:
        env["collected"].unlink()
    else:
        env["collected"].write_text(content, encoding="utf-8")
    _run(env)
    assert env["term"]["collected"] == [] and env["oss"]["collected"] == []


def test_broken_terms_file_is_not_overwritten(env):
    digest = _digest(env["data"])
    terms = env["data"] / "terms.json"
    terms.write_text("{broken", encoding="utf-8")
    result = _run(env)
    assert terms.read_text(encoding="utf-8") == "{broken"
    assert env["order"] == ["oss"]
    assert result["term"] == "error"
    assert env["commits"][0][1] == [str(digest)]


def test_api_quota_in_term_part_skips_oss(env, monkeypatch, capsys):
    async def quota(*args):
        return False, {"status": "api_quota", "added_id": None}

    monkeypatch.setattr(learn, "add_article_term", quota)
    _digest(env["data"])
    assert _run(env)["oss"] == 0
    assert env["order"] == [] and env["commits"] == []
    assert "OSS を省略" in capsys.readouterr().out


def test_term_part_waits_for_the_seed_terms(env, capsys):
    digest = _digest(env["data"])
    terms = env["data"] / "terms.json"
    terms.unlink()
    result = _run(env)
    assert result["term"] == "waiting_for_seed"
    assert env["order"] == ["oss"] and not terms.exists()
    assert env["commits"][0][1] == [str(digest)]
    assert "waiting_for_seed" in capsys.readouterr().out


NASTY = "<img src=x>\n## 見出し | [a](https://evil.example) key_1"


def test_summary_lists_terms_and_oss(env, tmp_path, monkeypatch):
    summary = tmp_path / "summary.md"
    summary.write_text("前の手順\n", encoding="utf-8")
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    monkeypatch.setenv("GEMINI_API_KEY", "key_1")
    accepted = {"id": "new-term", "name": "新しい用語", "full_name": None, "aliases": [], "field": "AIの基礎",
                "short": f"一言 {NASTY}", "detail": "詳しい説明", "use_cases": ["会議での例"]}

    async def add_term(client, session, terms, *args):
        terms["terms"].append(accepted)
        return True, {"status": "added", "added_id": "new-term", "error": None, "candidates": [
            {"name": f"候補A {NASTY}", "status": "rejected", "errors": [f"違反 {NASTY}"],
             "evidence": [], "sources": []},
            {"name": "新しい用語", "status": "added", "errors": [], "different_meaning": [1],
             "sources": ["https://example.com/a", "https://example.com/b"],
             "evidence": [{"target": "short", "source_index": 0, "quote": f"引用した文 {NASTY}"}]},
        ]}

    async def enrich(client, session, token, articles, collected, budget, results):
        articles[0]["oss"] = GUIDE
        results += [
            {"url": "https://example.com/a", "repo": "o/n", "status": "added", "error": "",
             "guide": {"repo": "o/n", "what": f"できること {NASTY}", "install": ["pip install n"],
                       "examples": [{"description": "動かす", "code": "n run"}]}},
            {"url": "https://example.com/b", "repo": "o/bad", "status": "error", "error": f"失敗 {NASTY}"},
        ]
        return 1

    monkeypatch.setattr(learn, "add_article_term", add_term)
    monkeypatch.setattr(learn, "enrich", enrich)
    _digest(env["data"])
    _run(env)
    text = summary.read_text(encoding="utf-8")
    assert text.startswith("前の手順\n")
    for expected in ("候補A", "rejected", "違反", "new-term", "一言", "詳しい説明", "会議での例", "引用した文",
                     "- 資料 0: https://example.com/a", "o/n", "o/bad", "失敗", "できること", "pip install n", "n run"):
        assert expected in text, expected
    assert "<img" not in text and "\n## 見出し" not in text and "[a](" not in text
    assert "key_1" not in text and "key\\_1" not in text  # 秘密の値は伏せる


def test_summary_shows_errors_when_parts_fail(env, tmp_path, monkeypatch):
    async def boom(*args):
        raise RuntimeError("こわれた")

    summary = tmp_path / "summary.md"
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    monkeypatch.setattr(learn, "add_article_term", boom)
    monkeypatch.setattr(learn, "enrich", boom)
    _digest(env["data"])
    _run(env)
    assert summary.read_text(encoding="utf-8").count("こわれた") == 2


def test_summary_is_written_before_a_failing_push(env, tmp_path, monkeypatch):
    def fail(*args):
        raise SystemExit(1)

    summary = tmp_path / "summary.md"
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    monkeypatch.setattr(learn, "commit_and_push", fail)
    _digest(env["data"])
    with pytest.raises(SystemExit):
        _run(env)
    assert "added" in summary.read_text(encoding="utf-8")


def test_unwritable_summary_does_not_stop_the_commit(env, tmp_path, monkeypatch):
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(tmp_path / "missing" / "summary.md"))
    _digest(env["data"])
    _run(env)
    assert len(env["commits"]) == 1


def test_main_without_api_key_does_nothing(monkeypatch, capsys):
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    monkeypatch.setattr(learn, "run", lambda *a: pytest.fail("run は呼ばない"))
    learn.main()  # 正常終了（終了コード0）
    assert "[WARN]  learn: GEMINI_API_KEY" in capsys.readouterr().out


def _git(cwd, *args) -> str:
    return subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.com", *args],
                          cwd=cwd, check=True, capture_output=True, text=True).stdout


def test_push_conflict_is_retried_once(env, tmp_path, monkeypatch):
    """ローカルの git リポジトリで、別の push が先に入った場合を再現する。"""
    monkeypatch.setenv("GIT_CONFIG_GLOBAL", "/dev/null")
    monkeypatch.setenv("GIT_CONFIG_NOSYSTEM", "1")
    monkeypatch.setattr(learn, "commit_and_push", archive.commit_and_push)
    remote, work, other = tmp_path / "remote.git", tmp_path / "work", tmp_path / "other"
    _git(tmp_path, "init", "--bare", "-b", "main", str(remote))
    _git(tmp_path, "clone", str(remote), str(work))
    _digest(work / "docs" / "data")
    _write(work / "docs" / "data" / "index.json", {"digests": []})
    _write(work / "docs" / "data" / "terms.json", {"schema_version": 1, "terms": []})
    _git(work, "add", ".")
    _git(work, "commit", "-m", "chore: add daily digest")
    _git(work, "push", "-u", "origin", "HEAD:main")
    _git(tmp_path, "clone", str(remote), str(other))
    _write(other / "config.json", {})
    _git(other, "add", ".")
    _git(other, "commit", "-m", "settings")
    _git(other, "push")
    (work / "unrelated.txt").write_text("x", encoding="utf-8")

    real_run, commands = subprocess.run, []

    def spy(cmd, **kwargs):
        commands.append(cmd)
        return real_run(cmd, **kwargs)

    monkeypatch.setattr("archive.subprocess.run", spy)
    monkeypatch.chdir(work)
    env["data"] = Path("docs/data")
    _run(env)

    assert commands.count(["git", "push"]) == 2
    assert commands.count(["git", "pull", "--rebase"]) == 1
    assert _git(remote, "log", "--format=%s", "main").split("\n")[:3] == [
        f"chore: add learning data {TODAY}", "settings", "chore: add daily digest",
    ]
    changed = _git(remote, "show", "--name-only", "--format=", "main").split()
    assert changed == [f"docs/data/{TODAY}_19.json", "docs/data/terms.json"]
    assert _git(work, "rev-parse", "HEAD") == _git(remote, "rev-parse", "main")


def _steps() -> list[str]:
    return re.split(r"(?m)^      - name: ", WORKFLOW.read_text(encoding="utf-8"))[1:]


def test_daily_workflow_order():
    steps = _steps()
    names = [s.split("\n", 1)[0] for s in steps]
    i = names.index("Add learning data (terms and OSS)")
    assert names[i - 2:i] == ["Archive to GitHub Pages (FR-04)", "Notify iPhone (FR-13)"]
    assert names[i + 1] == "Retry Pages deployment if it fails"
    step = steps[i]
    assert "run: python scripts/learn.py\n" in step
    assert "continue-on-error: true\n" in step
    assert "timeout-minutes: 25\n" in step
    assert "GEMINI_API_KEY: ${{ secrets.GEMINI_API_KEY }}\n" in step
    assert "GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}\n" in step


def test_pages_retry_watches_remote_branch():
    step = _steps()[-1]
    assert step.startswith("Retry Pages deployment")
    assert "BRANCH: ${{ github.ref_name }}\n" in step
    assert 'SHA=$(git rev-parse "origin/$BRANCH")\n' in step


@pytest.mark.parametrize("outcome", ["pushed", "push_rejected", "rebase_failed"])
def test_watched_sha_is_on_remote(tmp_path, monkeypatch, outcome):
    """daily.yml の SHA の行を、ローカルの bare リポジトリで実行して確かめる。"""
    monkeypatch.setenv("GIT_CONFIG_GLOBAL", "/dev/null")
    monkeypatch.setenv("GIT_CONFIG_NOSYSTEM", "1")
    monkeypatch.setenv("BRANCH", "main")
    remote, work, other = tmp_path / "remote.git", tmp_path / "work", tmp_path / "other"
    _git(tmp_path, "init", "--bare", "-b", "main", str(remote))
    _git(tmp_path, "clone", str(remote), str(work))
    _git(work, "config", "remote.origin.fetch", "+refs/heads/*:refs/remotes/origin/*")
    _write(work / "data.json", [1])
    _git(work, "add", ".")
    _git(work, "commit", "-m", "digest")
    _git(work, "push", "-u", "origin", "HEAD:main")
    if outcome == "push_rejected":
        hook = remote / "hooks" / "pre-receive"
        hook.write_text("#!/bin/sh\nexit 1\n")
        hook.chmod(0o755)
    if outcome == "rebase_failed":
        _git(tmp_path, "clone", str(remote), str(other))
        _write(other / "data.json", [2])
        _git(other, "commit", "-am", "other")
        _git(other, "push")
    _write(work / "data.json", [3])
    monkeypatch.chdir(work)
    if outcome == "pushed":
        archive.commit_and_push("learn", ["data.json"])
    else:
        with pytest.raises(SystemExit):
            archive.commit_and_push("learn", ["data.json"])

    line = next(l.strip() for l in _steps()[-1].split("\n") if l.strip().startswith("SHA="))
    sha = subprocess.run(["bash", "-ec", f'{line}; echo "$SHA"'], cwd=work, check=True,
                         capture_output=True, text=True).stdout
    assert sha == _git(remote, "rev-parse", "main")
