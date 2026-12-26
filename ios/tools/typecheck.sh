#!/bin/bash
# アプリ、通知の拡張機能、テストの Swift の型を検査する。アプリは作らず、テストも動かさない。
#
# 使い方:
#   /bin/bash ios/tools/typecheck.sh       全部。テストと iPhone 向けも含む
#   /bin/bash ios/tools/typecheck.sh app   アプリ（シミュレーター向け）だけ。直している間に使う
#
# シミュレーター向けと iPhone 向けの両方を調べる。片方だけで失敗するコードがあるため
# （例: Double と CGFloat の混ざった式の cos。iPhone 向けでだけ「ambiguous use」になる）。
# NeuraCore のテストは Swift 6 以降が要るので、GitHub Actions に任せる。
# xcodebuild を使わないので、Claude Code のサンドボックスの中でも動く。
set -u
MODE="${1:-all}"
case "$MODE" in all|app) ;; *) echo "使えるのは app だけです: $MODE"; exit 2 ;; esac
[ "$(uname)" = Darwin ] || { echo "Mac でだけ動きます"; exit 2; }
IOS="$(cd "$(dirname "$0")/.." && pwd)"
cd "$IOS" || exit 2
OUT="${TMPDIR:-/tmp}/neura-typecheck"
DEV=/Applications/Xcode.app/Contents/Developer
SWIFTC="$DEV/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
SIM="$DEV/Platforms/iPhoneSimulator.platform/Developer"
PHONE="$DEV/Platforms/iPhoneOS.platform/Developer"
PLUGINS="$DEV/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host/plugins"
[ -x "$SWIFTC" ] || { echo "Xcode が見つかりません: $DEV"; exit 2; }
mkdir -p "$OUT/sim" "$OUT/phone" "$OUT/cache"

# 検査するファイルを並べる。@Model と #Predicate（SwiftData）は直接読み込めないので、仮の実装に置き換えた写しを使う。
# 保存の形式が正しいかは調べられない。シミュレーターの RecordStoreTests で確かめる
sources() {
  mkdir -p "$2"
  find "$1" -name '*.swift' | sort | while IFS= read -r file; do
    if grep -qE '^ *@Model|#Predicate<' "$file"; then
      awk '
        /^ *@Model *$/ { model = 1; print ""; next }
        model && /class / {
          name = $0; sub(/.*class /, "", name); sub(/[ :{].*/, "", name)
          sub(/ *\{ *$/, ": PersistentModel {"); model = 0
          printf "%s init(backingData: any BackingData<%s>) { fatalError() }; ", $0, name
          printf "var persistentBackingData: any BackingData<%s> { get { fatalError() } set {} }; ", name
          print "static var schemaMetadata: [Schema.PropertyMetadata] { [] }"; next
        }
        {
          gsub(/@Attribute\([^)]*\) */, "")
          while (match($0, /#Predicate<[A-Za-z]+> *\{[^}]*\}/)) {
            found = substr($0, RSTART, RLENGTH); type = found; sub(/#Predicate</, "", type); sub(/>.*/, "", type)
            $0 = substr($0, 1, RSTART - 1) "Predicate<" type ">.true" substr($0, RSTART + RLENGTH)
          }
          print
        }' "$file" > "$2/$(basename "$file")"
      printf '%s\0' "$2/$(basename "$file")"
    else
      printf '%s\0' "$file"
    fi
  done
}

# check <名前> <sim|phone> <モジュール名> <フォルダ> [swiftc への追加の指定...]
check() {
  local label="$1" kind="$2" module="$3" folder="$4" sdk target log code
  shift 4
  if [ "$kind" = sim ]; then
    sdk="$SIM/SDKs/iPhoneSimulator.sdk"; target="$(uname -m)-apple-ios17.0-simulator"
  else
    sdk="$PHONE/SDKs/iPhoneOS.sdk"; target=arm64-apple-ios17.0
  fi
  log="$OUT/$kind-$module.log"
  # マクロは、部品を直接読み込んで展開する。既定の方法は別のプロセスを使い、サンドボックスの中では起動できない
  sources "$folder" "$OUT/$kind/$module" | xargs -0 "$SWIFTC" \
    -swift-version 5 \
    -Xfrontend -load-plugin-library -Xfrontend "$PLUGINS/libObservationMacros.dylib" \
    -sdk "$sdk" -target "$target" \
    -module-cache-path "$OUT/cache" -I "$OUT/$kind" -module-name "$module" "$@" > "$log" 2>&1
  code=$?
  echo "$label: 終了 $code、エラー $(grep -c 'error:' "$log")件、警告 $(grep -c 'warning:' "$log")件"
  grep -E 'error:|warning:' "$log" | sort -u | sed "s#$IOS/##" | head -20
  [ $code = 0 ]
}

simulator() {
  check "NeuraCore（シミュレーター）" sim NeuraCore NeuraCore/Sources \
    -D DEBUG -emit-module -emit-module-path "$OUT/sim/NeuraCore.swiftmodule" || return 1
  check "アプリ（シミュレーター）" sim Neura Neura \
    -D DEBUG -enable-testing -emit-module -emit-module-path "$OUT/sim/Neura.swiftmodule" || return 1
  [ "$MODE" = app ] && return 0
  local bad=0
  check "単体テスト" sim NeuraTests NeuraTests -D DEBUG -typecheck \
    -F "$SIM/Library/Frameworks" -I "$SIM/usr/lib" || bad=1
  check "画面のテスト" sim NeuraUITests NeuraUITests -D DEBUG -typecheck \
    -F "$SIM/Library/Frameworks" -I "$SIM/usr/lib" || bad=1
  return $bad
}

phone() {
  check "NeuraCore（iPhone）" phone NeuraCore NeuraCore/Sources \
    -O -wmo -emit-module -emit-module-path "$OUT/phone/NeuraCore.swiftmodule" || return 1
  local bad=0
  check "アプリ（iPhone）" phone Neura Neura -O -wmo -emit-sil -o /dev/null || bad=1
  check "通知の拡張機能（iPhone）" phone NeuraNotification NeuraNotification \
    -typecheck -application-extension || bad=1
  return $bad
}

result=0
if [ "$MODE" = app ]; then
  simulator || result=1
else
  simulator & first=$!
  phone & second=$!
  wait $first || result=1
  wait $second || result=1
fi
[ $result = 0 ] && echo "結果: 成功" || echo "結果: 失敗（全文は $OUT）"
exit $result
