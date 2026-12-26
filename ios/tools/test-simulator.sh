#!/bin/bash
# シミュレーターでビルドし、テストを動かす。本人がターミナルで実行する。
# Claude Code のサンドボックスの中では、xcodebuild もシミュレーターも動かない。
#
# 使い方:
#   bash ios/tools/test-simulator.sh                            単体テスト
#   bash ios/tools/test-simulator.sh all                        画面のテストも含めて全部
#   bash ios/tools/test-simulator.sh NeuraUITests/ScreensUITests  指定したものだけ
# 書き込む場所は ~/neura-build だけ。test.log が全文、test.done が結果。
set -u
export LC_ALL=en_US.UTF-8
IOS="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$HOME/neura-build"
DEVICE="iPhone 15 Plus"

if pgrep -x xcodebuild >/dev/null; then echo "ほかの xcodebuild が動いています。終わってからやり直してください"; exit 2; fi
FREE=$(df -m "$HOME" | awk 'END { print $4 }')
[ "$FREE" -ge 6000 ] || { echo "空き容量が ${FREE}MB です。6000MB 要ります"; exit 2; }
SIM=$(xcrun simctl list devices available | grep -F "$DEVICE (" | grep -oE '[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}' | head -1)
[ -n "$SIM" ] || { echo "シミュレーターに $DEVICE がありません"; exit 2; }

only=(-only-testing:NeuraTests)
case "${1:-}" in
  "") ;;
  all) only=() ;;
  *) only=(); for name in "$@"; do only+=("-only-testing:$name"); done ;;
esac

mkdir -p "$OUT"; rm -f "$OUT/test.done"
WAS_ON=$(xcrun simctl list devices | grep "$SIM" | grep -c Booted)
xcrun simctl bootstatus "$SIM" -b >/dev/null || exit 1
RESULT="$OUT/test-$(date +%Y%m%d-%H%M%S).xcresult"
echo "== ビルドとテストを始めます（$(date +%H:%M)）"
caffeinate -i xcodebuild test -project "$IOS/Neura.xcodeproj" -scheme Neura -configuration Debug \
  -destination "platform=iOS Simulator,id=$SIM" -derivedDataPath "$OUT/dd" -resultBundlePath "$RESULT" \
  -parallel-testing-enabled NO -testLanguage ja -testRegion JP ${only[@]+"${only[@]}"} \
  CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO >"$OUT/test.log" 2>&1
RC=$?
grep -aE '(^|[^a-zA-Z])error:|^Test Case .* failed|Executed [0-9]+ tests' "$OUT/test.log" | awk '!seen[$0]++' | tail -20
[ "$WAS_ON" = 0 ] && xcrun simctl shutdown "$SIM"
COMMIT=$(git -C "$IOS" rev-parse --short HEAD)
[ $RC = 0 ] && R="成功" || R="失敗（終了コード ${RC}）"
echo "結果: ${R}、コミット ${COMMIT}、記録 ${RESULT}" | tee "$OUT/test.done"
exit $RC
