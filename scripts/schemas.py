"""共通型定義（TypedDict）。

ファイル名を ``types.py`` にすると Python 標準ライブラリの ``types`` モジュールを
``sys.path[0]`` でシャドーイングし、依存ライブラリ内部の ``import types`` を壊すため
``schemas.py`` とする（neura_architecture.md 参照）。
"""

from __future__ import annotations

from typing import NotRequired, Optional, TypedDict


class Source(TypedDict):
    """収集ソース定義（config.json の sources 要素）。"""

    name: str
    url: str
    type: str  # "hackernews" | "rss" | "zenn" | "hatena"
    enabled: bool


class Keywords(TypedDict):
    """AIキーワードフィルタ定義（config.json の keywords）。"""

    en: list[str]
    ja: list[str]


class NotifySchedule(TypedDict):
    """通知スケジュール1件（config.json の notify_schedules 要素）。"""

    hour: int               # JST 0〜23
    enabled: bool
    max_articles: int       # このスロットの通知件数上限（1〜10）
    genres: dict[str, bool] # このスロットで通知するジャンル
    cron_job_id: Optional[str]  # cron-job.org ジョブID（UI管理・Pythonスクリプトは不使用）


class AppConfig(TypedDict):
    """収集設定（config/config.json 全体）。"""

    sources: list[Source]
    keywords: Keywords
    gemini_prompt: str  # {articles} プレースホルダーを含む
    notify_schedules: list[NotifySchedule]  # 通知スケジュール（最大3件）


class CollectedArticle(TypedDict):
    """collect.py が出力する収集済み記事。"""

    title: str
    url: str
    source: str  # "HackerNews" | "RSS" | "Zenn" | "HatenaBookmark"
    score: int
    published_at: str  # ISO 8601 UTC
    body_text: Optional[str]
    feed: NotRequired[str]  # RSS のフィードURL。ニュースを収集元ごとに選ぶために使う


class OssExample(TypedDict):
    """OSS の使用例1件。"""

    description: str
    code: str  # README にある文字列


class OssGuide(TypedDict):
    """OSS の使い方（記事の oss 要素）。"""

    repo: str  # "owner/name"
    what: str  # 150字以内
    install: list[str]  # README にある導入コマンド。最大5件
    examples: list[OssExample]  # 最大3件
    license: Optional[str]  # GitHub API の spdx_id。取得できなければ None
    source_url: str


class Article(TypedDict):
    """summarize.py が出力する最終記事オブジェクト。"""

    title_ja: str
    headline_ja: NotRequired[str]  # iPhone への通知用の短い見出し。2026-12-25 以前の記事にはない
    summary_ja: str
    key_points: list[str]  # 最大3件。内容が薄い記事は1〜2件、本文取得不可時は空配列
    translation_ja: Optional[str]
    category: str  # "ニュース" | "研究" | "活用事例" | "ツール"
    importance: int  # 1〜5
    url: str
    source: str
    published_at: str
    oss: NotRequired[OssGuide]


class DigestTitle(TypedDict):
    """index.json の titles 要素（記事タイトル略称）。"""

    t: str  # title_ja（短縮）
    c: str  # category


class DailyDigest(TypedDict):
    """日次データ（docs/data/{YYYY-MM-DD}.json）。"""

    date: str  # YYYY-MM-DD
    time: str  # HH:00 JST（例: "13:00"）
    generated_at: str  # ISO 8601 UTC
    articles: list[Article]


class DigestMeta(TypedDict):
    """日付ごとのメタ情報（index.json の digests 要素）。"""

    date: str  # YYYY-MM-DD
    time: str  # HH:00 JST（例: "13:00"）
    file: str  # ファイルキー（例: "2026-06-26_13"）
    count: int  # その日の記事件数
    categories: dict[str, int]  # カテゴリ別件数（存在するカテゴリのみ）
    titles: list[DigestTitle]  # 先頭10件のタイトル略称（フロント検索用）


class DigestIndex(TypedDict):
    """日付インデックス（docs/data/index.json）。"""

    digests: list[DigestMeta]  # 降順・全件（件数の上限なし）


class TermSource(TypedDict):
    """用語の出典（terms.json の sources 要素）。"""

    title: str
    url: str  # https
    retrieved_at: str  # YYYY-MM-DD


class TermTable(TypedDict):
    """比較・方法一覧の表（列は4つまで）。"""

    columns: list[str]
    rows: list[list[str]]


class Term(TypedDict):
    """用語1件（docs/data/terms.json の terms 要素）。"""

    id: str  # 英小文字・数字・ハイフン。公開後は変えない
    name: str
    full_name: Optional[str]
    aliases: list[str]
    field: str  # terms_store.FIELDS のいずれか
    kind: str  # "term" | "comparison" | "methods"
    origin: str  # "base" | "article"
    order: Optional[int]  # 基礎リストの出題順。article は None
    short: str  # 80字以内
    detail: str  # 200〜400字
    use_cases: list[str]  # 1〜3件
    table: Optional[TermTable]  # comparison と methods は必須
    related_ids: list[str]
    source_article_url: Optional[str]  # article は必須
    sources: list[TermSource]  # 1件以上。comparison と methods は2件以上
    added_at: str  # YYYY-MM-DD
