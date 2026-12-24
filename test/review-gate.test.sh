#!/bin/bash
# PR 前レビューの台帳とゲートの振る舞いテスト。
#   - reviewing-changes/scripts/review-ledger.sh   担当の決定・処置の導出・台帳・ゲートの 3 条件
#   - hooks/review-gate.sh                          gh pr create の直前にゲートを呼ぶフック
#
#   bash test/review-gate.test.sh
#
# このディレクトリ（test/）は配布対象外。

set -u
. "$(dirname "$0")/lib/hook-common.sh"
LEDGER_SRC="$REPO_ROOT/packages/core/skills/reviewing-changes/scripts/review-ledger.sh"
WM_SRC="$REPO_ROOT/packages/core/skills/choosing-work-mode/scripts/work-mode.sh"
PROMPT_HOOK="$REPO_ROOT/packages/core/hooks/work-mode-prompt.sh"
H=review-gate.sh

# 作業用のリポジトリ: main にハーネス（skill のスクリプト）を置き、ブランチ claude/test で src/a.ts を足す
#   $1 = ディレクトリ、$2 = workflow: の下に足す行、$3 = 末尾に足す YAML
new_repo() {
    D="$1"
    make_repo "$D" "${2:-}"
    (
        cd "$D" || exit 1
        [ -n "${3:-}" ] && printf '%s\n' "$3" >> .stdd.config.yml
        mkdir -p .claude/skills/reviewing-changes/scripts .claude/skills/choosing-work-mode/scripts
        cp "$LEDGER_SRC" .claude/skills/reviewing-changes/scripts/
        cp "$WM_SRC" .claude/skills/choosing-work-mode/scripts/
        git add -A && git commit -qm harness
        git checkout -qb claude/test
        mkdir -p src && echo 'export const a = 1' > src/a.ts
        git add -A && git commit -qm feat
    )
}
L() { OUT=$(cd "$D" && bash .claude/skills/reviewing-changes/scripts/review-ledger.sh "$@" 2>&1); RC=$?; }
commit() { ( cd "$D" && f="${2:-src/a.ts}" && mkdir -p "$(dirname "$f")" && echo "$1" >> "$f" && git add -A && git commit -qm "$1" ); }
assert_rc()       { [ "$RC" -eq "$2" ] && ok "$1" || ng "$1 (want rc=$2)"; }
assert_contains() { printf '%s' "$OUT" | grep -qF -- "$2" && ok "$1" || ng "$1"; }
# 担当の報告をすべて「指摘なし」で記録する
report_all_none() { for r in $(lines_of launch); do L report --role "$r" --ids none; done; }
lines_of() { awk -F'\t' -v t="$1" -v n="$(awk -F'\t' '$1=="round"{n=$2} END{print n}' "$D"/.git/stdd-review/*.tsv)" '$1 == t && $2 == n { print $3 }' "$D"/.git/stdd-review/*.tsv; }

echo "review-gate tests"

echo "[処置の導出]"
new_repo "$TMP_ROOT/derive"
L derive --role cross --frequency always --impact major --target "src/a.ts"
assert_contains "常時 × 単一 → 中、プロダクト × 中 × 支障 → 直す" "scope single / likelihood medium / disposition: fix"
L derive --role cross --frequency conditional --impact major --target "src/a.ts"
assert_contains "条件付き × 単一 → 低、プロダクト × 低 × 支障 → 起票" "likelihood low / disposition: file"
L derive --role cross --frequency conditional --impact major --target "src/a.ts, src/b.ts"
assert_contains "影響先が 2 つ以上なら範囲は複数" "scope multiple / likelihood medium / disposition: fix"
L derive --role cross --frequency rare --impact minor --target "認可の判定"
assert_contains "全体の語を含めば範囲は全体（稀 × 全体 → 中 → 見送り可）" "scope global / likelihood medium / disposition: may-defer"
L derive --role cross --frequency always --impact minor --target "docs/common/REQUIREMENTS.md"
assert_contains "全体のパスを含めば範囲は全体（高 × 軽微 → 起票）" "scope global / likelihood high / disposition: file"
L derive --role cross --frequency rare --impact critical --target "src/a.ts"
assert_contains "致命は起こりやすさに関わらず直す" "disposition: fix"
L derive --role security --impact minor --target "src/a.ts" --evidence 4
assert_contains "セキュリティは頻度を見ず、軽微でも起票" "likelihood - / disposition: file"
L add --id X --role security --frequency rare --impact minor --trigger t --target src/a.ts --evidence 4
assert_rc "セキュリティの指摘に頻度を書けば拒否する" 1

H2="$TMP_ROOT/harness"; new_repo "$H2"
( cd "$H2" && git checkout -q main && git checkout -qb claude/harness && mkdir -p .claude/skills/x && echo a > .claude/skills/x/SKILL.md && git add -A && git commit -qm harness-only )
D="$H2"; L derive --role cross --frequency conditional --impact major --target "src/a.ts, src/b.ts"
assert_contains "差分がハーネスだけなら種別はハーネス（中 × 支障 → 見送り可）" "kind harness / scope multiple / likelihood medium / disposition: may-defer"

C="$TMP_ROOT/config"; new_repo "$C" "" $'review:\n  global_words: "決済"\n  harness_paths: "^src/"'
D="$C"; L derive --role cross --frequency rare --impact major --target "決済の画面"
assert_contains "設定の global_words で範囲を決める" "scope global"
L derive --role cross --frequency rare --impact major --target "認可の判定"
assert_contains "設定で上書きした既定の語は使わない" "scope single"
L derive --role cross --frequency rare --impact major --target "x"
assert_contains "設定の harness_paths で種別を決める" "kind harness"

echo "[表の全セル]"
D="$TMP_ROOT/derive"
L table
EXPECTED='Likelihood (frequency x scope)
  always       global:high multiple:high single:medium
  conditional  global:high multiple:medium single:low
  rare         global:medium multiple:low single:low
Disposition (kind x likelihood x impact)
  product high critical:fix major:fix minor:file
  product medium critical:fix major:fix minor:may-defer
  product low critical:fix major:file minor:may-defer
  harness high critical:fix major:fix minor:may-defer
  harness medium critical:fix major:may-defer minor:may-defer
  harness low critical:fix major:may-defer minor:may-defer
  security (frequency is not assessed) critical:fix major:fix minor:file'
[ "$OUT" = "$EXPECTED" ] && ok "処置の表と起こりやすさの表の全セルが決めた値と一致する" || ng "表のセル"
L derive --role cross --frequency always --impact major --target "src/a.ts"
L derive --role code-quality --frequency always --impact major --target "src/a.ts"
assert_rc "実行で確かめる担当の derive は --evidence を求める" 1

echo "[担当の決定]"
D="$TMP_ROOT/derive"
L plan
assert_contains "横断は常に起動する" "cross             qa-engineer"
assert_contains "コードの差分でセキュリティを起動する" "security          code-reviewer"
assert_contains "要件の差分が無ければ起動しない" "skip   requirements"
P="$TMP_ROOT/plan"; new_repo "$P" "" $'review:\n  triggers:\n    code: never'
D="$P"; commit "# 要件" docs/app/x/REQUIREMENTS.md
L plan
assert_contains "要件の差分で requirements-reviewer を起動する" "requirements      requirements-reviewer"
assert_contains "triggers の never で起動しない" "skip   code-quality      disabled by configuration"
L round start --skip "requirements=auto-implement の Phase 1a で承認済み"
assert_contains "起動しない担当と理由を記録する" "skip   requirements      auto-implement の Phase 1a で承認済み"
L round start --skip "nope=x"
assert_rc "知らない担当は拒否する" 1

echo "[ラウンドの上限]"
M="$TMP_ROOT/maxr"; new_repo "$M" "" $'review:\n  max_rounds: 2'; D="$M"
L round start; L round end; L round start; L round end
L round start
assert_rc "上限（review.max_rounds）を超えるラウンドは始めない" 1
assert_contains "上限を超えたらユーザーに判断を仰ぐよう促す" "ask the user to decide"
L round start --beyond-limit "ユーザーが続行を承認（同じ論点が 2 回）"
assert_rc "理由を付ければ上限を超えて始められる" 0
assert_contains "理由を台帳に残す" "Reason for going beyond the limit"
L round start --beyond-limit "  "
assert_rc "空の理由は受け付けない" 1
M3="$TMP_ROOT/maxr3"; new_repo "$M3"; D="$M3"
L round start; L round end; L round start; L round end; L round start; L round end
L round start
assert_rc "既定の上限は 3 ラウンド" 1

echo "[台帳への記録]"
D="$TMP_ROOT/derive"
L round start --independent yes
L add --id R1-cq-1 --role code-quality --trigger "空の入力" --frequency always --impact major --target src/a.ts --evidence 3
assert_contains "コードの担当の「直す」は、実行で確かめていなければ（段 3 以下）未確認にする" "disposition: unconfirmed"
L raise --id R1-cq-1 --evidence 2
assert_rc "確信の段階は下げられない" 1
L raise --id R1-cq-1 --evidence 4
assert_contains "実行で確かめたら（段 4）直すになる" "disposition: fix"
L add --id R1-cq-2 --role code-quality --trigger "空の入力" --frequency conditional --impact major --target src/a.ts --evidence 2
assert_contains "コードの担当でも「直す」以外は段 2 のまま載せる" "disposition: file"
L derive --role test --frequency always --impact major --target src/a.ts --evidence 3
assert_contains "derive も同じ規則で未確認を出す（Phase 2.5 のレビュー）" "disposition: unconfirmed"
L derive --role requirements --frequency always --impact major --target docs/a/REQUIREMENTS.md --evidence 2
assert_contains "Spec の担当は段 2 でも直すになる" "disposition: fix"
L add --id R1-cross-1 --role cross --trigger "空の入力" --frequency conditional --impact minor --target src/a.ts --evidence 2
assert_rc "横断の担当は段 2 でも載せられる" 0
assert_contains "処置を表示する" "disposition: may-defer"
L add --id R1-cross-1 --role cross --trigger x --frequency always --impact minor --target src/a.ts --evidence 2
assert_rc "同じ ID は二重に載せない" 1
L raise --id R1-cross-1 --impact minor --frequency rare
assert_rc "4 項目は下げられない" 1
L raise --id R1-cross-1 --impact critical
assert_contains "4 項目を上げると処置を導き直す" "disposition: fix"
L raise --id R1-cross-1 --impact minor
assert_rc "影響だけを下げる raise も拒否する" 1
L raise --id R1-cross-1 --frequency rare
assert_rc "頻度だけを下げる raise も拒否する" 1
L defer --id R1-cross-1 --reason "後で"
assert_rc "処置が直すの指摘は見送れない" 1

echo "[ゲート: 条件 1 レビューされている]"
G="$TMP_ROOT/g1"; new_repo "$G"; D="$G"
L gate
assert_rc "記録が無ければ不合格" 1
assert_contains "条件 1 として知らせる" "Condition 1: there is no review record"
L round start; report_all_none; L round end
L gate
assert_rc "全担当が指摘なしで報告すれば合格" 0
commit "unreviewed"
L gate
assert_rc "レビューの後の、修正でないコミットは不合格" 1
assert_contains "どのコミットかを知らせる" "unreviewed"
G2="$TMP_ROOT/g1b"; new_repo "$G2"; D="$G2"
L round start
L add --id R1-sec-1 --role security --trigger "未認証の要求" --impact major --target src/a.ts --evidence 4
for r in $(lines_of launch); do [ "$r" = security ] && L report --role security --ids R1-sec-1 || L report --role "$r" --ids none; done
L round end
commit "fix"
L gate
assert_rc "修正を対応づけていなければ不合格" 1
L fixed --id R1-sec-1 --commit HEAD
L gate
assert_rc "修正済みの指摘が指す修正だけなら合格" 0
( cd "$D" && git checkout -q main && echo b > b.txt && git add -A && git commit -qm main-change && git checkout -q claude/test && git merge -q --no-edit main )
L gate
assert_rc "主ブランチの取り込みは修正でなくても通す" 0
( cd "$D" && git reset -q --hard HEAD~1 && git commit -q --amend -m "fix (amended)" )
L gate
assert_rc "レビューした時点のコミットを書き換えたら（修正の amend でも）不合格" 1
( cd "$D" && git rebase -q main 2>/dev/null )
L gate
assert_rc "rebase でレビューした時点が祖先でなくなれば不合格" 1
assert_contains "回し直しを促す" "is not an ancestor of HEAD"

echo "[ゲート: 条件 2 直すべき指摘が残っていない]"
G="$TMP_ROOT/g2"; new_repo "$G"; D="$G"
L round start
L add --id R1-cross-1 --role cross --trigger t --frequency always --impact major --target src/a.ts --evidence 2
L add --id R1-cross-2 --role cross --trigger t --frequency conditional --impact major --target src/a.ts --evidence 2
L add --id R1-cross-3 --role cross --trigger t --frequency rare --impact minor --target src/a.ts --evidence 2
for r in $(lines_of launch); do [ "$r" = cross ] && L report --role cross --ids "R1-cross-1, R1-cross-2、R1-cross-3" || L report --role "$r" --ids none; done
L round end
L gate
assert_rc "直す・起票が残っていれば不合格" 1
assert_contains "直すの指摘を知らせる" "Condition 2: the disposition for R1-cross-1 is fix"
assert_contains "起票の指摘を知らせる" "Condition 2: the disposition for R1-cross-2 is file"
printf '%s' "$OUT" | grep -q "R1-cross-3" && ng "見送り可は条件にしない" || ok "見送り可は条件にしない"
L filed --id R1-cross-2 --issue 12
commit "fix"; L fixed --id R1-cross-1 --commit HEAD
L gate
assert_rc "直すを修正し、起票を issue にすれば合格" 0

G="$TMP_ROOT/g2b"; new_repo "$G"; D="$G"
L round start
L add --id R1-cross-1 --role cross --trigger t --frequency always --impact critical --target src/a.ts --evidence 2
L add --id R1-cross-2 --role cross --trigger t --frequency conditional --impact major --target src/a.ts --evidence 2
for r in $(lines_of launch); do [ "$r" = cross ] && L report --role cross --ids "R1-cross-1,R1-cross-2" || L report --role "$r" --ids none; done
L round end
L filed --id R1-cross-1 --issue 3
L filed --id R1-cross-2 --issue 4
L gate
assert_rc "処置が直すの指摘を起票済みにしても不合格" 1
assert_contains "直すの指摘を知らせる" "Condition 2: the disposition for R1-cross-1 is fix"
L fixed --id R1-cross-1 --commit HEAD
assert_rc "レビューした時点のコミットを修正のコミットにできない" 1
L fixed --id R1-cross-1 --commit HEAD~1
assert_rc "レビューより前のコミットを修正のコミットにできない" 1
L filed --id R1-cross-2 --issue '#'
assert_rc "番号の無い issue は記録しない" 1
L filed --id R1-cross-2 --issue '1#2'
assert_rc "番号でない issue は記録しない" 1
commit "fix"; L fixed --id R1-cross-1 --commit HEAD
L gate
assert_rc "レビューの後の修正のコミットなら合格" 0
( cd "$D" && git checkout -q -b claude/other HEAD~1 && echo z > z.ts && git add -A && git commit -qm other && git checkout -q claude/test )
L fixed --id R1-cross-1 --commit claude/other
assert_rc "HEAD に含まれないコミットを修正のコミットにできない" 1

echo "[ゲート: 2 回目のラウンド]"
G="$TMP_ROOT/g2r"; new_repo "$G"; D="$G"
L round start; report_all_none; L round end
commit "after-round-1"
L gate
assert_rc "ラウンド 1 の後のコミットは不合格" 1
L round start; report_all_none; L round end
L gate
assert_rc "最後のラウンド（2 回目）の時点で判定する" 0

echo "[ゲート: マージのコミット]"
G="$TMP_ROOT/gm"; new_repo "$G"; D="$G"
L round start; report_all_none; L round end
( cd "$D" && git checkout -q main && echo m > m.txt && git add -A && git commit -qm main && git checkout -q claude/test \
    && git merge -q --no-commit main && echo EVIL >> src/a.ts && git add -A && git commit -qm "merge main" )
L gate
assert_rc "マージのコミットに足した変更は不合格" 1
assert_contains "マージの変更を知らせる" "files that differ from the primary branch version"

echo "[基準と置き場]"
NB="$TMP_ROOT/nobase"; mkdir -p "$NB"; ( cd "$NB" && git init -q -b trunk && git config user.email t@e.com && git config user.name t \
    && echo a > a.ts && git add -A && git commit -qm i && git checkout -qb f && echo b > b.ts && git add -A && git commit -qm f )
OUT=$(cd "$NB" && bash "$LEDGER_SRC" plan 2>&1); RC=$?
assert_rc "差分の基準が決まらなければ担当を決めない" 1
assert_contains "基準の指定を案内する" "cannot determine the diff base"
OUT=$(cd "$NB" && bash "$LEDGER_SRC" round start 2>&1); RC=$?
assert_rc "差分の基準が決まらなければラウンドを始めない" 1
D="$TMP_ROOT/gm"; ( cd "$D" && git checkout -q --detach HEAD )
L gate
assert_rc "detached HEAD では不合格" 1
assert_contains "detached HEAD を案内する" "detached HEAD"
( cd "$D" && git checkout -q claude/test )

echo "[ゲート: 条件 3 指摘が記録から漏れていない]"
G="$TMP_ROOT/g3"; new_repo "$G"; D="$G"
L round start
L add --id R1-cp-1 --role code-performance --trigger t --frequency always --impact critical --target src/a.ts --evidence 3
for r in $(lines_of launch); do
    case "$r" in
        code-performance) L report --role "$r" --ids "R1-cp-1" ;;
        code-quality) printf '## 指摘\n...\n\n指摘 ID: R1-cq-9\n' > "$TMP_ROOT/report.md"; L report --role "$r" --file "$TMP_ROOT/report.md" ;;
        security) ;;
        *) L report --role "$r" --ids none ;;
    esac
done
L round end
L gate
assert_rc "報告の ID が台帳に無ければ不合格" 1
assert_contains "載っていない ID を知らせる" "R1-cq-9, which is not in the ledger"
assert_contains "報告の無い担当を知らせる" "no report recorded for security"
printf '%s' "$OUT" | grep -q "R1-cp-1" && ng "未確認の指摘は終わりの条件に数えない" || ok "未確認の指摘は終わりの条件に数えない"
printf 'no ids\n' > "$TMP_ROOT/bad.md"; L report --role security --file "$TMP_ROOT/bad.md"
assert_rc "報告の末尾に ID の一覧が無ければ記録しない" 1

echo "[英語の語と旧来の日本語の値]"
D="$TMP_ROOT/derive"
for t in "Authorization check" "all screens" "tenant isolation"; do
    L derive --role cross --frequency rare --impact minor --target "$t"
    assert_contains "英語の全体の語でも範囲は全体: $t" "scope global"
done
for t in "src/session.ts" "src/permissions/list.ts" "sessional"; do
    L derive --role cross --frequency rare --impact minor --target "$t"
    assert_contains "パスや別の語の一部は全体の語として数えない: $t" "scope single"
done
L derive --role cross --frequency 条件付き --impact 支障 --target "src/a.ts"
assert_contains "日本語の値も受け付け、英語に揃える" "likelihood low / disposition: file"
L derive --role cross --frequency often --impact major --target "src/a.ts"
assert_rc "知らない値は拒否する" 1

G="$TMP_ROOT/legacy"; new_repo "$G"; D="$G"
L round start
LF=$(ls "$D"/.git/stdd-review/*.tsv)
# 以前の版が書いた日本語の行を、そのまま台帳に置く
printf 'finding\tR1-cross-1\t1\tcross\t常時\t支障\tプロダクト\t単一\t中\t直す\t2\tt\tsrc/a.ts\n' >> "$LF"
printf 'finding\tR1-cross-2\t1\tcross\t条件付き\t支障\tプロダクト\t単一\t低\t起票\t2\tt\tsrc/a.ts\n' >> "$LF"
printf 'finding\tR1-cross-3\t1\tcross\t稀\t軽微\tプロダクト\t単一\t低\t見送り可\t2\t直す\tsrc/a.ts\n' >> "$LF"
printf 'finding\tR1-cq-1\t1\tcode-quality\t常時\t支障\tプロダクト\t単一\t中\t未確認\t3\tt\tsrc/a.ts\n' >> "$LF"
printf 'state\tR1-cross-2\t起票済み\t12\n' >> "$LF"
printf 'state\tR1-cross-3\t見送り\t後で\n' >> "$LF"
L add --id R1-cross-4 --role cross --trigger t --frequency rare --impact minor --target src/a.ts --evidence 2
for r in $(lines_of launch); do case "$r" in
    cross) printf '# Report\n\nFinding IDs: R1-cross-1, R1-cross-2, R1-cross-3, R1-cross-4\n' > "$TMP_ROOT/en.md"; L report --role cross --file "$TMP_ROOT/en.md" ;;
    code-quality) L report --role "$r" --ids R1-cq-1 ;;
    *) printf 'Finding IDs: none\n' > "$TMP_ROOT/en0.md"; L report --role "$r" --file "$TMP_ROOT/en0.md" ;;
esac; done
assert_rc "英語の報告の末尾の行も読む" 0
L round end
L gate
assert_contains "日本語の台帳の「直す」が残っていれば不合格" "Condition 2: the disposition for R1-cross-1 is fix"
printf '%s' "$OUT" | grep -qE "R1-cross-[234]|R1-cq-1" && ng "日本語の台帳の起票済み・見送り・未確認は条件にしない" || ok "日本語の台帳の起票済み・見送り・未確認は条件にしない"
L raise --id R1-cross-1 --frequency rare
assert_rc "日本語の値で載せた指摘も下げられない" 1
L raise --id R1-cross-3 --impact critical
assert_contains "日本語の値で載せた指摘も上げられる" "disposition: fix"
( cd "$D" && echo fix >> src/a.ts && git add -A && git commit -qm fix )
printf 'state\tR1-cross-1\t修正済み\t%s\n' "$(git -C "$D" rev-parse HEAD)" >> "$LF"
L fixed --id R1-cross-3 --commit HEAD
L gate
assert_rc "日本語と英語の記録が混ざった台帳で合格できる" 0
L summary --json
printf '%s' "$OUT" | jq -e '.findings == {total:5,fix:2,file:1,may_defer:1,unconfirmed:1} and .states == {fixed:2,filed:1,deferred:0,open:2}' >/dev/null \
    && ok "日本語と英語の記録を同じ区分で数える" || ng "混ざった台帳の集計"

echo "[集計]"
D="$TMP_ROOT/g3"
L summary --json
printf '%s' "$OUT" | jq -e '.rounds == 1 and .independent == false and .unconfirmed["code-performance"] == 1 and .findings.unconfirmed == 1' >/dev/null \
    && ok "テレメトリ用の集計にラウンド・独立性・未確認の件数が入る" || ng "テレメトリ用の集計"

echo "[フック]"
pr() { hook_input Bash "$(jq -cn --arg c "$1" '{command:$c}')" "" "$D"; }
B="$TMP_ROOT/hb"; new_repo "$B" '  enforce_review_gate: "block"'; D="$B"
run_hook $H "$(pr "gh pr view")" "$D"; expect_silent "gh pr create 以外は見ない"
run_hook $H "$(pr "gh pr create --title x --body-file b.md")" "$D"; expect_deny "block では条件を満たさない PR 作成を止める"
expect_out_contains "理由に条件を書く" "Condition 1"
expect_out_contains "例外の前置を案内する" "STDD_REVIEW_GATE_SKIP_REASON="
run_hook $H "$(pr "git push && gh pr create --fill")" "$D"; expect_deny "連結したコマンドの中の gh pr create も見る"
for c in "gh -R o/r pr create --fill" "gh pr new --fill" "gh pr create;echo done" "bash -c 'gh pr create --fill'" "/usr/local/bin/gh pr create" "(gh pr create --fill)"; do
    run_hook $H "$(pr "$c")" "$D"; expect_deny "PR を作る別の書き方も見る: $c"
done
run_hook $H "$(pr "gh pr create --body \"例: STDD_REVIEW_GATE_SKIP_REASON=\\\"誤字\\\"\"")" "$D"; expect_deny "本文の中の例外の文字列では通さない"
run_hook $H "$(pr 'STDD_REVIEW_GATE_SKIP_REASON=$EMPTY gh pr create')" "$D"; expect_deny "変数の値を理由にしては通さない"
run_hook $H "$(pr "echo STDD_REVIEW_GATE_SKIP_REASON=x && gh pr create")" "$D"; expect_deny "別のコマンドの中の例外の文字列では通さない"
run_hook $H "$(pr "gh pr list && gh issue create")" "$D"; expect_silent "PR を作らない gh は見ない"
run_hook $H "$(pr "STDD_REVIEW_GATE_SKIP_REASON=\"誤字の修正だけ\" gh pr create --fill")" "$D"; expect_silent "理由を前置すれば通す"
run_hook $H "$(pr "STDD_REVIEW_GATE_SKIP_REASON= gh pr create --fill")" "$D"; expect_deny "空の理由では通さない"
L round start; report_all_none; L round end
run_hook $H "$(pr "gh pr create --fill")" "$D"; expect_silent "条件を満たせば通す"
W="$TMP_ROOT/hw"; new_repo "$W"; D="$W"
run_hook $H "$(pr "gh pr create --fill")" "$D"; expect_warn "既定の warn では知らせるだけ"
O="$TMP_ROOT/ho"; new_repo "$O" '  enforce_review_gate: "off"'; D="$O"
run_hook $H "$(pr "gh pr create --fill")" "$D"; expect_silent "off では何もしない"
E="$TMP_ROOT/he"; new_repo "$E" '  enforce_review_gate: "block"'; D="$E"
( cd "$D" && jq -n '{session_id: "s", cwd: ".", prompt: "緊急モードで進めて"}' | bash "$PROMPT_HOOK" >/dev/null 2>&1 \
    && bash .claude/skills/choosing-work-mode/scripts/work-mode.sh declare --reason "障害対応" >/dev/null )
run_hook $H "$(pr "gh pr create --fill")" "$D"; expect_warn "緊急モードのブランチでは block でも警告にとどめる"
expect_out_contains "緊急モードの節への記載を促す" "Emergency mode"
NC="$TMP_ROOT/hnc"; mkdir -p "$NC"; ( cd "$NC" && git init -q ); D="$NC"
run_hook $H "$(pr "gh pr create --fill")" "$D"; expect_silent "設定が無ければ通す"

echo "[表は 1 か所だけ]"
F='`?(常時|条件付き|稀|always|conditional|rare)`?'; K='`?(高|中|低|high|medium|low)`?'
A='`?(直す|起票|見送り可|fix|file|may-defer)`?'
C1="\\|[[:space:]]*$F[[:space:]]*\\|[[:space:]]*$K[[:space:]]*\\|"
C2="\\|[[:space:]]*$A[[:space:]]*\\|[[:space:]]*$A[[:space:]]*\\|"
FOUND=$(grep -rnE "$C1|$C2" \
    "$REPO_ROOT/packages/core/skills" "$REPO_ROOT/packages/core/agents" "$REPO_ROOT/packages/core/docs" --include='*.md')
OUT="$FOUND"; RC=0
[ -z "$FOUND" ] && ok "処置の表と起こりやすさの表を文書に転記していない（正本は review-ledger.sh）" || ng "表の転記"


echo "[重大度と reviewer の総合判定を使わない]"
FOUND=$(grep -rnE '重要度:|Hard Threshold|NEEDS CHANGES|CRITICAL ISSUES|\[(Critical|High|Medium|Low|HIGH|MEDIUM|LOW)[]/]|(Critical|High|Medium|HIGH|MEDIUM) severity|総合(判定|評価): ' \
    "$REPO_ROOT/packages/core/agents" "$REPO_ROOT/packages/core/skills/auto-implement" "$REPO_ROOT/packages/core/skills/reviewing-changes" \
    --include='*.md')
OUT="$FOUND"; RC=0
[ -z "$FOUND" ] && ok "agent・auto-implement・reviewing-changes に重大度と総合判定の書式が無い" || ng "重大度の書式が残っている"

finish
