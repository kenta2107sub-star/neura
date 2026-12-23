"""FR-04：archive の index.json 更新ロジックの単体テスト。"""

import json
from pathlib import Path
from unittest.mock import MagicMock, patch

import pytest

import archive


def _article(cat):
    return {"title_ja": "t", "summary_ja": "s", "category": cat, "importance": 3,
            "url": "https://x.com/a", "source": "RSS", "published_at": "2026-06-18T00:00:00Z",
            "translation_ja": None}


def test_build_index_meta_counts_categories():
    arts = [_article("ニュース"), _article("ニュース"), _article("ツール")]
    meta = archive.build_index_meta("2026-06-18", "13:00", "2026-06-18_13", arts)
    assert meta["date"] == "2026-06-18"
    assert meta["time"] == "13:00"
    assert meta["file"] == "2026-06-18_13"
    assert meta["count"] == 3
    assert meta["categories"] == {"ニュース": 2, "ツール": 1}


def write_digest(path, articles=None, **override):
    """ファイル名（YYYY-MM-DD_HH.json）に合わせた日次JSONを書き出す。"""
    date, hour = path.stem.split("_")
    data = {"date": date, "time": f"{hour}:00", "articles": [_article("ニュース")] if articles is None else articles}
    data.update(override)
    path.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")


def test_rebuild_index_lists_every_digest_file():
    index = archive.rebuild_index("docs/data")
    files = {p.stem for p in Path("docs/data").glob("2*.json")}
    assert files
    assert {d["file"] for d in index["digests"]} == files
    keys = [(d["date"], d["time"]) for d in index["digests"]]
    assert keys == sorted(keys, reverse=True)


def test_rebuild_index_builds_entry_from_digest_fields(tmp_path):
    arts = [_article("ニュース"), _article("ツール")]
    write_digest(tmp_path / "2026-12-22_19.json", arts)
    assert archive.rebuild_index(str(tmp_path)) == {
        "digests": [archive.build_index_meta("2026-12-22", "19:00", "2026-12-22_19", arts)]
    }


def test_rebuild_index_sorts_by_date_and_time_and_keeps_empty_digest(tmp_path):
    write_digest(tmp_path / "2026-12-22_19.json")
    write_digest(tmp_path / "2026-12-23_13.json", [])
    write_digest(tmp_path / "2026-12-23_19.json")
    (tmp_path / "collect_status.json").write_text("{}", encoding="utf-8")
    (tmp_path / "index.json").write_text('{"digests": []}', encoding="utf-8")
    digests = archive.rebuild_index(str(tmp_path))["digests"]
    assert [d["file"] for d in digests] == ["2026-12-23_19", "2026-12-23_13", "2026-12-22_19"]
    assert digests[1]["count"] == 0


def test_rebuild_index_has_no_upper_limit(tmp_path):
    for month in range(1, 6):
        for day in range(1, 29):
            write_digest(tmp_path / f"2026-{month:02d}-{day:02d}_19.json")
    assert len(archive.rebuild_index(str(tmp_path))["digests"]) == 140


def test_rebuild_index_skips_broken_file(tmp_path, capsys):
    write_digest(tmp_path / "2026-12-22_19.json")
    (tmp_path / "2026-12-23_19.json").write_text("{", encoding="utf-8")
    assert len(archive.rebuild_index(str(tmp_path))["digests"]) == 1
    assert "[WARN]" in capsys.readouterr().out


@pytest.mark.parametrize(
    "content",
    [
        b"\xff\xfe",  # 文字コード不正
        b"[]",  # オブジェクトではない
        b'{"time": "19:00", "articles": []}',  # date が無い
        b'{"date": null, "time": "19:00", "articles": []}',
        b'{"date": "2026-12-23", "time": "19:00"}',  # articles が無い
        b'{"date": "2026-12-23", "time": "19:00", "articles": ["x"]}',
        b'{"date": "2026-12-23", "time": "19:00", "articles": {}}',  # articles が配列ではない
        b'{"date": "2026-12-23", "time": "19:00", "articles": ""}',
    ],
)
def test_rebuild_index_skips_malformed_digest(tmp_path, capsys, content):
    write_digest(tmp_path / "2026-12-22_19.json")
    (tmp_path / "2026-12-23_19.json").write_bytes(content)
    assert [d["file"] for d in archive.rebuild_index(str(tmp_path))["digests"]] == ["2026-12-22_19"]
    assert "[WARN]" in capsys.readouterr().out


def test_rebuild_index_skips_unreadable_file(tmp_path, capsys):
    write_digest(tmp_path / "2026-12-22_19.json")
    (tmp_path / "2026-12-23_19.json").mkdir()  # 開くと OSError になる
    assert len(archive.rebuild_index(str(tmp_path))["digests"]) == 1
    assert "[WARN]" in capsys.readouterr().out


def test_main_rebuilds_index_from_digest_files(tmp_path, monkeypatch):
    data_dir = tmp_path / "data"
    data_dir.mkdir()
    write_digest(data_dir / "2026-01-01_19.json")  # index.json に未掲載の過去分
    input_path = tmp_path / "summarized.json"
    input_path.write_text(json.dumps([_article("ツール")]), encoding="utf-8")
    monkeypatch.setattr(archive, "INPUT_PATH", str(input_path))
    monkeypatch.setattr(archive, "STATUS_SRC_PATH", str(tmp_path / "missing.json"))
    monkeypatch.setattr(archive, "DATA_DIR", str(data_dir))
    monkeypatch.setattr(archive, "INDEX_PATH", str(data_dir / "index.json"))
    with patch("archive.subprocess.run", return_value=_proc(0)):
        archive.main()
    digests = json.loads((data_dir / "index.json").read_text(encoding="utf-8"))["digests"]
    assert len(digests) == 2
    assert digests[-1]["file"] == "2026-01-01_19"


def test_commit_and_push_uses_given_message_and_paths():
    with patch("archive.subprocess.run", return_value=_proc(0)) as mock_run:
        archive.commit_and_push("chore: x", ["a.json", "b/"])
    assert [c.args[0] for c in mock_run.call_args_list] == [
        ["git", "config", "user.email", "github-actions[bot]@users.noreply.github.com"],
        ["git", "config", "user.name", "github-actions[bot]"],
        ["git", "add", "a.json", "b/"],
        ["git", "commit", "-m", "chore: x"],
        ["git", "push"],
    ]


def test_run_git_commands_commits_data_dir():
    with patch("archive.commit_and_push") as mock_commit:
        archive.run_git_commands("2026-07-08")
    mock_commit.assert_called_once_with("chore: add daily digest 2026-07-08", ["docs/data/"])


def _proc(returncode=0, stderr=""):
    return MagicMock(returncode=returncode, stderr=stderr)


def test_run_git_commands_push_succeeds_without_retry():
    """通常時：push が一発で成功すれば pull --rebase は呼ばれない。"""
    with patch("archive.subprocess.run", return_value=_proc(0)) as mock_run:
        archive.run_git_commands("2026-07-08")
    calls = [c.args[0] for c in mock_run.call_args_list]
    assert ["git", "push"] in calls
    assert ["git", "pull", "--rebase"] not in calls


def test_run_git_commands_retries_push_after_rebase_on_non_fast_forward():
    """push が non-fast-forward で失敗しても、pull --rebase 後の再pushが成功すれば正常終了する。"""
    # config x2, add, commit succeed → push fails → pull --rebase succeeds → push(retry) succeeds
    results = [_proc(0), _proc(0), _proc(0), _proc(0), _proc(1, "rejected"), _proc(0), _proc(0)]
    with patch("archive.subprocess.run", side_effect=results) as mock_run:
        archive.run_git_commands("2026-07-08")  # sys.exit を呼ばずに正常終了すること
    calls = [c.args[0] for c in mock_run.call_args_list]
    assert calls.count(["git", "push"]) == 2
    assert ["git", "pull", "--rebase"] in calls


def test_run_git_commands_exits_when_rebase_fails():
    import pytest
    results = [_proc(0), _proc(0), _proc(0), _proc(0), _proc(1, "rejected"), _proc(1, "conflict")]
    with patch("archive.subprocess.run", side_effect=results):
        with pytest.raises(SystemExit) as exc:
            archive.run_git_commands("2026-07-08")
    assert exc.value.code == 1


def test_run_git_commands_exits_when_retry_push_also_fails():
    import pytest
    results = [_proc(0), _proc(0), _proc(0), _proc(0), _proc(1, "rejected"), _proc(0), _proc(1, "rejected again")]
    with patch("archive.subprocess.run", side_effect=results):
        with pytest.raises(SystemExit) as exc:
            archive.run_git_commands("2026-07-08")
    assert exc.value.code == 1


def test_save_json_keeps_format(tmp_path):
    path = tmp_path / "sub" / "a.json"
    archive.save_json(str(path), {"k": "値", "n": [1]})
    assert path.read_bytes() == '{\n  "k": "値",\n  "n": [\n    1\n  ]\n}'.encode("utf-8")


def test_save_json_failure_keeps_old_file_and_no_temp(tmp_path):
    import pytest
    path = tmp_path / "a.json"
    path.write_text('{"old": true}', encoding="utf-8")
    with pytest.raises(TypeError):
        archive.save_json(str(path), {"k": "v", "bad": object()})
    assert path.read_text(encoding="utf-8") == '{"old": true}'
    assert list(tmp_path.iterdir()) == [path]
