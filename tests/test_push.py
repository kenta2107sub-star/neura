"""push（iPhone への通知）の単体テスト。APNs とは通信しない。署名は本物の openssl で確かめる。"""

import base64
import json
import subprocess
from pathlib import Path

import pytest

import push

ADDRESS = "ab" * 32
WORKFLOW = Path(__file__).resolve().parent.parent / ".github" / "workflows" / "daily.yml"


@pytest.fixture(scope="module")
def key_pair(tmp_path_factory):
    """使い捨ての鍵。"""
    folder = tmp_path_factory.mktemp("key")
    private, public = folder / "k.p8", folder / "k.pub"
    subprocess.run(["openssl", "genpkey", "-algorithm", "EC", "-pkeyopt", "ec_paramgen_curve:P-256",
                    "-out", str(private)], check=True, capture_output=True)
    subprocess.run(["openssl", "pkey", "-in", str(private), "-pubout", "-out", str(public)],
                   check=True, capture_output=True)
    return private.read_text(), public


@pytest.fixture
def ready(monkeypatch, tmp_path, key_pair):
    """設定と記事がそろった状態。概要の書き込み先を返す。"""
    values = {"APNS_KEY": key_pair[0], "APNS_KEY_ID": "KEYID12345", "APNS_TEAM_ID": "TEAMID1234",
              "APNS_TOPIC": "com.example.neura", "APNS_DEVICE_TOKEN": ADDRESS}
    for name, value in values.items():
        monkeypatch.setenv(name, value)
    summary = tmp_path / "summary.md"
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    articles = tmp_path / "articles.json"
    articles.write_text(json.dumps([{"title_ja": "記事A", "importance": 3}]), encoding="utf-8")
    monkeypatch.setattr(push, "INPUT_PATH", str(articles))
    monkeypatch.setattr(push.time, "sleep", lambda seconds: None)
    return summary


@pytest.fixture
def curl(monkeypatch):
    """curl だけを偽物にする。answers に（終了コード, 本文, 状態）を順に入れる。"""
    real, calls, answers = subprocess.run, [], []

    def run(command, **options):
        if command[0] != "curl":
            return real(command, **options)
        config = options["input"].decode()
        payload_path = config.split('data-binary = "@')[1].split('"')[0]
        with open(payload_path, encoding="utf-8") as f:
            calls.append({"command": command, "config": config, "payload": json.load(f)})
        code, body, status = answers.pop(0)
        return subprocess.CompletedProcess(command, code, f"{body}\n{status}".encode(), b"")

    monkeypatch.setattr(push.subprocess, "run", run)
    return calls, answers


def _alert(articles):
    return json.loads(push.build_payload(articles))["aps"]["alert"]


def _decode(text):
    return base64.urlsafe_b64decode(text + "=" * (-len(text) % 4))


def _der_number(raw):
    number = raw.lstrip(b"\0") or b"\0"
    number = b"\0" + number if number[0] & 0x80 else number
    return bytes([2, len(number)]) + number


def test_headlines_are_ordered_by_importance():
    articles = [{"title_ja": "低い", "importance": 2, "category": "ニュース"},
                {"title_ja": "見出しより長い題名", "headline_ja": "高い\n記事", "importance": 5, "category": "研究"},
                {"title_ja": "同じ低さ", "importance": 2, "category": "活用事例"},
                {"title_ja": "最後", "importance": 1, "category": "ツール"}]
    assert _alert(articles) == {"title": "今日の記事 4本", "body": "🔬 高い 記事\n🗞️ 低い\n💡 同じ低さ\n🛠️ 最後"}


@pytest.mark.parametrize("headline, shown", [
    ("見出し", "見出し"), ("題名より長い見出し", "記事の題名"), (" \n", "記事の題名"), (None, "記事の題名"),
])
def test_shorter_of_headline_and_title_is_shown(headline, shown):
    assert _alert([{"title_ja": "記事の題名", "headline_ja": headline}])["body"] == f"📄 {shown}"


def test_extension_can_change_the_notice():
    aps = json.loads(push.build_payload([{"title_ja": "A"}]))["aps"]
    assert aps["mutable-content"] == 1


@pytest.mark.parametrize("length, shown", [(60, "長" * 60), (61, "長" * 59 + "…"), (5000, "長" * 59 + "…")])
def test_long_headline_is_shortened(length, shown):
    assert _alert([{"title_ja": "長" * length, "headline_ja": "長" * length}])["body"] == f"📄 {shown}"


def test_long_headline_does_not_remove_the_others():
    long = {"title_ja": "長" * 5000, "headline_ja": "長" * 5000, "importance": 5}
    others = [{"title_ja": f"記事{i}", "importance": 3} for i in range(9)]
    lines = _alert([long, *others])["body"].split("\n")
    assert lines[1:] == [f"📄 記事{i}" for i in range(9)]


def test_lines_over_the_limit_are_dropped_from_the_end():
    articles = [{"title_ja": f"{i}" + "長" * 50, "importance": 5} for i in range(40)]
    payload = push.build_payload(articles)
    assert len(payload) <= push.PAYLOAD_LIMIT
    alert = json.loads(payload)["aps"]["alert"]
    assert alert["title"] == "今日の記事 40本"
    assert alert["body"].startswith("📄 0長") and 0 < len(alert["body"].split("\n")) < 40


def test_short_numbers_in_the_signature_are_padded():
    der = bytes([0x30, 7, 2, 1, 5, 2, 2, 0, 0x80])
    assert push.raw_signature(der) == bytes(31) + b"\x05" + bytes(31) + b"\x80"


def test_signature_is_valid(key_pair, tmp_path):
    private, public = key_pair
    head, body, signature = push.make_token(private, "KEYID12345", "TEAMID1234", str(tmp_path), 100).split(".")
    assert json.loads(_decode(head)) == {"alg": "ES256", "kid": "KEYID12345"}
    assert json.loads(_decode(body)) == {"iss": "TEAMID1234", "iat": 100}
    raw = _decode(signature)
    assert len(raw) == 64
    numbers = _der_number(raw[:32]) + _der_number(raw[32:])
    der = tmp_path / "signature"
    der.write_bytes(bytes([0x30, len(numbers)]) + numbers)
    checked = subprocess.run(["openssl", "dgst", "-sha256", "-verify", str(public), "-signature", str(der)],
                             input=f"{head}.{body}".encode(), capture_output=True)
    assert checked.returncode == 0


@pytest.mark.parametrize("name", push.SETTINGS)
def test_missing_setting_sends_nothing(ready, curl, monkeypatch, capsys, name):
    monkeypatch.setenv(name, "")
    push.main()
    assert not curl[0]
    assert name in capsys.readouterr().out


def test_sends_to_the_development_server(ready, curl, capsys):
    calls, answers = curl
    answers.append((0, "", 200))
    push.main()
    config = calls[0]["config"]
    assert f'url = "https://api.sandbox.push.apple.com/3/device/{ADDRESS}"' in config
    assert 'header = "apns-topic: com.example.neura"' in config
    assert 'header = "apns-push-type: alert"' in config
    assert calls[0]["payload"]["aps"]["alert"]["body"] == "📄 記事A"
    assert "通知を送った" in capsys.readouterr().out
    assert not ready.exists()


def test_secrets_stay_out_of_arguments_logs_and_summary(ready, curl, capsys, key_pair):
    calls, answers = curl
    answers.append((0, '{"reason":"BadDeviceToken"}', 400))
    with pytest.raises(SystemExit):
        push.main()
    captured = capsys.readouterr()
    token = calls[0]["config"].split("bearer ")[1].split('"')[0]
    shown = captured.out + captured.err + ready.read_text(encoding="utf-8") + " ".join(calls[0]["command"])
    key_line = key_pair[0].splitlines()[1]
    for secret in (ADDRESS, token, key_line, "KEYID12345", "TEAMID1234"):
        assert secret not in shown


@pytest.mark.parametrize("status, reason", [(400, "BadDeviceToken"), (410, "Unregistered")])
def test_bad_address_asks_to_register_again(ready, curl, status, reason):
    calls, answers = curl
    answers.append((0, json.dumps({"reason": reason}), status))
    with pytest.raises(SystemExit) as stopped:
        push.main()
    assert stopped.value.code == 1
    assert len(calls) == 1
    assert "APNS_DEVICE_TOKEN" in ready.read_text(encoding="utf-8")


def test_temporary_failures_are_sent_again(ready, curl):
    calls, answers = curl
    answers.extend([(28, "", "000"), (0, '{"reason":"ServiceUnavailable"}', 503), (0, "", 200)])
    push.main()
    assert len(calls) == 3
    # 同じ通知として送り直す
    assert len({line for call in calls for line in call["config"].splitlines() if "collapse-id" in line}) == 1


def test_gives_up_after_three_times(ready, curl):
    calls, answers = curl
    answers.extend([(0, '{"reason":"TooManyRequests"}', 429)] * 3)
    with pytest.raises(SystemExit):
        push.main()
    assert len(calls) == 3
    assert "TooManyRequests" in ready.read_text(encoding="utf-8")


def test_wrong_key_is_not_sent_again(ready, curl):
    calls, answers = curl
    answers.append((0, '{"reason":"InvalidProviderToken"}', 403))
    with pytest.raises(SystemExit):
        push.main()
    assert len(calls) == 1


def test_broken_key_explains_how_to_register(ready, curl, monkeypatch, capsys):
    monkeypatch.setenv("APNS_KEY", "壊れた鍵")
    with pytest.raises(SystemExit):
        push.main()
    assert not curl[0]
    out = capsys.readouterr().out
    assert "BEGIN" in out and "壊れた鍵" not in out


@pytest.mark.parametrize("name, value", [
    ("APNS_DEVICE_TOKEN", 'ab"\nurl = "https://example.com'), ("APNS_TOPIC", "com.example neura"),
    ("APNS_KEY_ID", "short"), ("APNS_TEAM_ID", "teamid1234")])
def test_wrong_values_are_named_without_showing_them(ready, curl, monkeypatch, capsys, name, value):
    monkeypatch.setenv(name, value)
    with pytest.raises(SystemExit):
        push.main()
    assert not curl[0]
    out = capsys.readouterr().out
    assert name in out and value not in out


def test_unexpected_answer_is_not_shown(ready, curl, capsys):
    curl[1].append((0, "<html>::error::x</html>", 502))
    with pytest.raises(SystemExit):
        push.main()
    assert "html" not in capsys.readouterr().out


def test_no_articles_sends_nothing(ready, curl, monkeypatch, tmp_path):
    empty = tmp_path / "empty.json"
    empty.write_text("[]", encoding="utf-8")
    monkeypatch.setattr(push, "INPUT_PATH", str(empty))
    push.main()
    assert not curl[0]


def test_workflow_sends_right_after_archiving_and_never_stops_the_delivery():
    steps = WORKFLOW.read_text(encoding="utf-8").split("\n      - name: ")
    index = next(i for i, step in enumerate(steps) if "python scripts/push.py" in step)
    assert "python scripts/archive.py" in steps[index - 1]
    assert "continue-on-error: true" in steps[index]
    assert "timeout-minutes: 3" in steps[index]
    for name in push.SETTINGS:
        assert f"{name}: ${{{{ secrets.{name} }}}}" in steps[index]
