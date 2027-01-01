#!/bin/bash
# Python のテスト環境（.venv）が requirements と合っているかを確かめる。
#   引数なし: .claude/settings.json の SessionStart フックから呼ぶ
#     クラウド（CLAUDE_CODE_REMOTE が true）: 合っていなければ作り直す
#     Mac: 合っていなければ知らせるだけで、何も変えない
#   install: 作り直す。Mac では Claude か本人が打つ
# 引数なしでは、必ず終了コード 0 で終え、セッションを止めない。何も表示しなければ、合っている。
#
# フックはサンドボックスの外で動くので、サンドボックスの中から書き換えられない .claude/hooks/ に置く。
set -u
MODE="${1:-check}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)" && cd "$ROOT" || {
  echo "リポジトリのフォルダへ移れず、Python のテスト環境を確かめられなかった"
  [ "$MODE" = install ] && exit 1
  exit 0
}
SELF="$ROOT/.claude/hooks/session-start.sh"
VENV="$ROOT/.venv"
STAMP="$VENV/neura-requirements"
# 版は GitHub Actions（daily.yml）に合わせる
VERSION=3.11
PYTEST='pytest==9.2.0'
# requirements.txt が固定する cryptography には、Intel Mac 用の配布がない。Intel 用の最後の版に替える
INTEL_CRYPTOGRAPHY='cryptography==48.0.1'
# 設定されていると、.venv の外の Python に入ることがある
unset UV_PYTHON UV_SYSTEM_PYTHON

is_intel_mac() { [ "$(uname -sm)" = "Darwin x86_64" ]; }

# 今の requirements から決まる印。中身が変われば印も変わる
wanted() { cat requirements-build.txt requirements.txt "$SELF" | git hash-object --stdin; }

works() { "$VENV/bin/python" -c 'import aiohttp, cryptography, google.genai, pytest, trafilatura'; }

is_ready() {
  local want
  want="$(wanted 2>/dev/null)"
  [ -n "$want" ] && [ -x "$VENV/bin/python" ] && [ "$(cat "$STAMP" 2>/dev/null)" = "$want" ]
}

install() {
  local want add list
  rm -f "$STAMP"
  # 入れている間に requirements が変わったら合わないとみなせるように、先に計算する
  want="$(wanted)" && [ -n "$want" ] || return 1
  # pip は Mac のサンドボックスの中で証明書を確かめられないので、uv があれば uv だけで入れる
  if command -v uv >/dev/null; then
    export UV_NO_CACHE=1 UV_PYTHON_INSTALL_DIR="$ROOT/.venv-python"
    uv venv --clear --python "$VERSION" "$VENV" || return 1
    add=(uv pip install --quiet --python "$VENV/bin/python")
  else
    "python$VERSION" -m venv --clear "$VENV" || return 1
    add=("$VENV/bin/python" -m pip install --quiet --disable-pip-version-check --no-cache-dir)
  fi
  "${add[@]}" --require-hashes --only-binary :all: -r requirements-build.txt || return 1
  if is_intel_mac; then
    list="$VENV/requirements-intel.txt"
    awk '/^[a-z0-9]/ { skip = /^cryptography==/ } !skip' requirements.txt > "$list" || return 1
    "${add[@]}" --no-deps --require-hashes --no-build-isolation -r "$list" || return 1
    "${add[@]}" --only-binary :all: "$INTEL_CRYPTOGRAPHY" || return 1
  else
    "${add[@]}" --require-hashes --no-build-isolation -r requirements.txt || return 1
  fi
  "${add[@]}" --only-binary :all: "$PYTEST" || return 1
  works || return 1
  echo "$want" > "$STAMP"
}

if [ "$MODE" = install ]; then
  LOG="$(mktemp "${TMPDIR:-/tmp}/neura-python.XXXXXX")" || LOG=/dev/null
  if install >"$LOG" 2>&1; then
    echo "Python のテスト環境を .venv に作った"
    exit 0
  fi
  echo "Python のテスト環境を作れなかった。Python のテストの前に直す。ログ: $LOG"
  tail -5 "$LOG"
  exit 1
fi

is_ready && exit 0
if [ "${CLAUDE_CODE_REMOTE:-}" = true ]; then
  # フックの制限（300秒）で打ち切られると、何も表示されない。その前に自分で止めて知らせる
  if command -v timeout >/dev/null; then
    timeout 270 bash "$SELF" install || [ $? -ne 124 ] ||
      echo "Python のテスト環境が270秒で作り終わらなかった。bash .claude/hooks/session-start.sh install でやり直す"
  else
    bash "$SELF" install
  fi
else
  echo "Python のテスト環境（.venv）が無いか、requirements と違う。Python のコードを変えるときだけ、bash .claude/hooks/session-start.sh install で作る"
fi
exit 0
