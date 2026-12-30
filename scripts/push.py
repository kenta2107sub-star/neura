"""配信した記事の見出しを、Apple の通知サーバー（APNs）経由で iPhone のアプリに知らせる。

``/tmp/neura_summarized.json`` を読む。設定が1つでも欠けていれば、送らずに正常終了する。
署名は openssl、通信は curl で行う（Python の標準機能は HTTP/2 と ES256 に対応していないため）。
"""

from __future__ import annotations

import base64
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import uuid

INPUT_PATH = "/tmp/neura_summarized.json"
# Mac から直接入れたアプリには、開発用のサーバーから送る
HOST = "https://api.sandbox.push.apple.com"
SETTINGS = ("APNS_KEY", "APNS_KEY_ID", "APNS_TEAM_ID", "APNS_TOPIC", "APNS_DEVICE_TOKEN")
PAYLOAD_LIMIT = 4096
# 1件の長い見出しで、ほかの記事の見出しが消えないようにする
HEADLINE_LIMIT = 60
EXPIRES_AFTER = 6 * 60 * 60
# notify.py と同じ絵文字
CATEGORY_EMOJI = {"ニュース": "🗞️", "研究": "🔬", "活用事例": "💡", "ツール": "🛠️"}
RETRY_WAITS = (5, 20)
RETRY_STATUSES = (429, 500, 503)
BAD_ADDRESS_REASONS = ("BadDeviceToken", "Unregistered")


class PushError(Exception):
    """ログに出してよい文面だけを持つ。"""


def load_json(path: str):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def _line(article: dict) -> str:
    """分野の絵文字と見出し。1行に収まりやすいように、短い見出しと記事のタイトルの短いほうを使う。"""
    texts = [" ".join(str(article.get(name) or "").split()) for name in ("headline_ja", "title_ja")]
    text = min(filter(None, texts), key=len, default="")
    if len(text) > HEADLINE_LIMIT:
        text = text[:HEADLINE_LIMIT - 1] + "…"
    return f"{CATEGORY_EMOJI.get(article.get('category', ''), '📄')} {text}"


def build_payload(articles: list[dict]) -> bytes:
    """重要度の高い順に見出しを並べる。上限を超える分は、後ろから省く。"""
    ordered = sorted(articles, key=lambda a: a.get("importance", 0), reverse=True)
    lines = [_line(article) for article in ordered]
    for count in range(len(lines), -1, -1):
        payload = json.dumps({"aps": {
            "alert": {"title": f"今日の記事 {len(lines)}本", "body": "\n".join(lines[:count])},
            "sound": "default",
            # アプリの拡張機能が、届いたときに今日の用語を加える
            "mutable-content": 1,
        }}, ensure_ascii=False).encode()
        if len(payload) <= PAYLOAD_LIMIT:
            break
    return payload


def _base64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def raw_signature(der: bytes) -> bytes:
    """openssl の署名（DER）を、JWT で使う r と s を32バイトずつ並べた形に直す。"""
    raw, position = b"", 2
    for _ in range(2):
        length = der[position + 1]
        number = der[position + 2:position + 2 + length]
        raw += int.from_bytes(number, "big").to_bytes(32, "big")
        position += 2 + length
    return raw


def make_token(key: str, key_id: str, team_id: str, folder: str, now: int) -> str:
    """APNs に送る署名付きのトークン（JWT、ES256）を作る。"""
    parts = [{"alg": "ES256", "kid": key_id}, {"iss": team_id, "iat": now}]
    unsigned = ".".join(_base64url(json.dumps(part).encode()) for part in parts)
    key_path = os.path.join(folder, "key.p8")
    with open(os.open(key_path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w", encoding="utf-8") as f:
        f.write(key.strip() + "\n")
    result = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", key_path], input=unsigned.encode(), capture_output=True, timeout=30)
    if result.returncode != 0:
        raise PushError("APNS_KEY で署名できない（.p8 ファイルの中身を、BEGIN と END の行も含めて登録する）")
    return f"{unsigned}.{_base64url(raw_signature(result.stdout))}"


def send_once(address: str, topic: str, token: str, payload_path: str, notice_id: str, expires: int) -> tuple[int, str]:
    """1回送り、HTTP の状態と失敗の理由を返す。つながらなければ状態は 0。"""
    config = "\n".join([
        f'url = "{HOST}/3/device/{address}"',
        f'header = "authorization: bearer {token}"',
        f'header = "apns-topic: {topic}"',
        'header = "apns-push-type: alert"',
        'header = "apns-priority: 10"',
        f'header = "apns-expiration: {expires}"',
        # 届いたのに応答を受け取れず送り直したとき、2つ並ばないようにする
        f'header = "apns-collapse-id: {notice_id}"',
        f'data-binary = "@{payload_path}"',
    ])
    # 宛先と署名は、プロセスの一覧に出る引数ではなく標準入力で渡す
    result = subprocess.run(
        ["curl", "--silent", "--http2", "--max-time", "20", "--write-out", "\n%{http_code}", "--config", "-"],
        input=config.encode(), capture_output=True, timeout=30)
    if result.returncode != 0:
        return 0, f"curl の終了コード {result.returncode}"
    body, _, status = result.stdout.decode(errors="replace").rpartition("\n")
    try:
        reason = str(json.loads(body)["reason"])
    except (ValueError, KeyError, TypeError):
        reason = ""
    return int(status), reason if re.fullmatch(r"[A-Za-z]{1,60}", reason) else ""


def send(settings: dict[str, str], payload: bytes) -> tuple[int, str]:
    """混雑や一時的な失敗のときだけ、3回まで送る。"""
    now = int(time.time())
    notice_id = str(uuid.uuid4())
    with tempfile.TemporaryDirectory() as folder:
        token = make_token(
            settings["APNS_KEY"], settings["APNS_KEY_ID"], settings["APNS_TEAM_ID"], folder, now)
        payload_path = os.path.join(folder, "payload.json")
        with open(payload_path, "wb") as f:
            f.write(payload)
        for wait in (*RETRY_WAITS, None):
            status, reason = send_once(
                settings["APNS_DEVICE_TOKEN"], settings["APNS_TOPIC"], token, payload_path, notice_id,
                now + EXPIRES_AFTER)
            if wait is None or (status != 0 and status not in RETRY_STATUSES):
                break
            print(f"[WARN]  push: 送れなかったので {wait} 秒後に送り直す（{status} {reason}）")
            time.sleep(wait)
    return status, reason


def check_settings(settings: dict[str, str]) -> None:
    """curl の設定に書く値なので、使える文字だけに限る。値そのものはログに出さない。"""
    patterns = {
        "APNS_KEY_ID": r"[A-Z0-9]{10}", "APNS_TEAM_ID": r"[A-Z0-9]{10}",
        "APNS_TOPIC": r"[A-Za-z0-9.-]+", "APNS_DEVICE_TOKEN": r"[0-9a-fA-F]+",
    }
    wrong = [name for name, pattern in patterns.items() if not re.fullmatch(pattern, settings[name])]
    if wrong:
        raise PushError(f"値の形が正しくない: {', '.join(wrong)}")


def write_summary(text: str) -> None:
    """GitHub Actions の実行の概要に書く。書けなくても処理は続ける。"""
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if not path:
        return
    try:
        with open(path, "a", encoding="utf-8") as f:
            f.write(f"## iPhone への通知\n\n{text}\n")
    except OSError as e:
        print(f"[WARN]  push: 概要を書き込めない: {type(e).__name__}")


def main() -> None:
    settings = {name: os.environ.get(name, "").strip() for name in SETTINGS}
    missing = [name for name, value in settings.items() if not value]
    if missing:
        print(f"[INFO]  push: 設定がないため送らない（{', '.join(missing)}）")
        return

    articles = load_json(INPUT_PATH)
    if not articles:
        print("[INFO]  push: 記事が0件のため送らない")
        return

    try:
        check_settings(settings)
        status, reason = send(settings, build_payload(articles))
    except PushError as e:
        print(f"[ERROR] push: {e}")
        write_summary(f"送れませんでした。{e}")
        sys.exit(1)

    if status == 200:
        print(f"[INFO]  push: iPhone への通知を送った（{len(articles)}件）")
        return
    print(f"[ERROR] push: 送れなかった（{status} {reason}）")
    if reason in BAD_ADDRESS_REASONS:
        write_summary(
            f"宛先が無効です（{reason}）。アプリの設定で「宛先をコピー」を押し、"
            "Secrets の `APNS_DEVICE_TOKEN` に登録し直してください。")
    else:
        write_summary(f"送れませんでした（{status} {reason}）。")
    sys.exit(1)


if __name__ == "__main__":
    main()
