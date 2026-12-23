"""Gemini 呼び出しの共通処理。

モデル名、JSON の生成、上限の検知、呼び出し回数の管理をまとめる。
"""

from __future__ import annotations

import json
import re
import time

from report_format import log_line

MODEL_NAME = "gemini-3.5-flash-lite"
_MATERIAL_END = re.compile(r"<\s*/\s*資料\s*>")


class QuotaExceeded(Exception):
    """API の上限（HTTP 429）または自分で決めた呼び出し回数の上限に達した。"""


class GeminiError(Exception):
    """上限以外の理由で、再試行しても JSON を得られなかった。"""


class CallBudget:
    """1回の実行で使える Gemini の呼び出し回数。"""

    def __init__(self, limit: int) -> None:
        self.limit = limit
        self.used = 0

    def spend(self) -> None:
        """呼び出しを1回分使う。残りが無ければ QuotaExceeded。"""
        if self.used >= self.limit:
            raise QuotaExceeded(f"呼び出し回数の上限（{self.limit}回）に達した")
        self.used += 1


def strip_material_end(text: str) -> str:
    """資料の囲みを閉じるタグを取り除く。除去後に再びタグができる入れ子も残さない。"""
    while True:
        text, count = _MATERIAL_END.subn("", text)
        if not count:
            return text


def generate_json(client, prompt: str, schema, *, budget: CallBudget | None = None,
                  timeout_s: int = 120, attempts: int = 2, wait_s: int = 10):
    """Gemini に JSON を生成させて、パースした値を返す。

    HTTP 429 は待たずに QuotaExceeded、ほかの失敗は attempts 回試して GeminiError。
    """
    from google.genai import types  # 遅延import（モジュール読込を軽量に保つ）

    for attempt in range(1, attempts + 1):
        if budget is not None:
            budget.spend()  # 再試行も1回に数える
        try:
            response = client.models.generate_content(
                model=MODEL_NAME,
                contents=prompt,
                config=types.GenerateContentConfig(
                    response_mime_type="application/json",
                    response_schema=schema,
                    http_options=types.HttpOptions(timeout=timeout_s * 1000),  # ミリ秒指定
                ),
            )
            return json.loads(response.text)
        except Exception as e:
            if getattr(e, "code", None) == 429:
                raise QuotaExceeded(f"Gemini API の上限に達した: {e}") from e
            print(f"[WARN]  gemini_client: Gemini API attempt {attempt}/{attempts} failed: {log_line(e)}")
            if attempt == attempts:
                raise GeminiError(f"Gemini API が {attempts} 回失敗した") from e
            time.sleep(wait_s)
