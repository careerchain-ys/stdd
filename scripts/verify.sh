#!/bin/bash
# AGENTS.md の検証コマンドをまとめて実行する。手元と CI（.github/workflows/verify.yml）の両方がこれを呼ぶ。
#
#   npm run verify
#
# - 検査は互いに独立なので並列に実行する（既定 4。VERIFY_JOBS で変える）。
# - 途中で失敗しても残りを実行し、最後に失敗した検査を並べて非ゼロで終わる。
# - test/ のテストは名前（*.test.sh / *.test.mjs）で集めるので、足したときにここへ書き加えなくてよい。
# - 必要な道具が無いときは失敗にする（jq が無いと読み飛ばして成功で終わるテストがあるため）。
# - 先に `npm ci` が要る。禁止語監査は判断を伴うので含めない。
# - macOS 既定の bash 3.2 で動くように書く。

set -u
cd "$(dirname "$0")/.." || exit 1

for tool in git jq node npm npx python3; do
    command -v "$tool" >/dev/null 2>&1 || { echo "verify: $tool が見つかりません" >&2; exit 1; }
done

DIR=$(mktemp -d "${TMPDIR:-/tmp}/stdd-verify.XXXXXX") || exit 1
trap 'rm -rf "$DIR"' EXIT
COUNT=0

# 検査を 1 件積む（実行は最後にまとめて行う）
run() {
    COUNT=$((COUNT + 1))
    printf '%s' "$*" >"$DIR/$(printf '%03d' "$COUNT").cmd"
}

run npx -y ajv-cli@5 compile --spec=draft2020 -s packages/core/schema/.stdd.config.schema.json
for f in plugins/*/plugin.json; do run python3 -m json.tool "$f"; done
run npm run check:adapters
run npm run check:harness-size
run npm run check:doc-translations
for f in test/*.test.mjs; do run node --test "$f"; done
for f in test/*.test.sh; do run /bin/bash "$f"; done
run npm test -w @careerchain/stdd

# 成功した検査は 1 行だけ、失敗した検査は出力もすべて出す。結果は .ok の有無で残す
printf '%s\n' "$DIR"/*.cmd | xargs -n 1 -P "${VERIFY_JOBS:-4}" /bin/bash -c '
    base=${1%.cmd}; cmd=$(cat "$1"); start=$SECONDS
    if /bin/bash -c "$cmd" >"$base.log" 2>&1 </dev/null; then
        touch "$base.ok"
        echo "OK    $cmd ($((SECONDS - start))s)"
    else
        { echo "FAIL  $cmd ($((SECONDS - start))s)"; cat "$base.log"; } >"$base.out"
        cat "$base.out"
    fi
' _

echo ""
FAILED=0
for f in "$DIR"/*.cmd; do
    [ -f "${f%.cmd}.ok" ] && continue
    [ "$FAILED" -eq 0 ] && echo "verify: 失敗した検査（全 $COUNT 件中）"
    FAILED=$((FAILED + 1))
    echo "  $(cat "$f")"
done
[ "$FAILED" -eq 0 ] || exit 1
echo "verify: 全 $COUNT 件の検査に通りました"
