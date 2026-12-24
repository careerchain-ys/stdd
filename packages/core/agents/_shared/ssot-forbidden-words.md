### Required check: grep for words that tend to signal history

Grep the whole document under review for the words below and read the sentences that match. **Report only sentences that describe the history of a change, the reason for a change, or a reorganization from a past structure**;
do not report explanations of the current specification, structure or reasons for adoption (the source of truth is the Self-check in `documenting-requirements`).

- Report: "This time we added search to the existing screen" ("今回、既存の画面に検索を追加した")
- Do not report: "Authentication platform: reuse the existing one" ("認証基盤: 既存流用"), "Errors are consolidated into the common error codes" ("エラーは共通エラーコードに集約する")

Words for Japanese documents:

```text ja
# 履歴・経緯・過程の記述
今回 | 既存 | 新規追加 | 実装済み | 変更前 | 変更後 | 更新前 | 更新後
変更理由 | 削除理由 | 旧仕様 | issue # | Closes # | リバースエンジニアリング
本対応 | 本issue | 今回のスコープ | 今回の変更

# 再構成の履歴を暗示するフレーミング
に統合 | を統合 | に集約 | を集約 | にまとめ | をまとめ | にマージ | をマージ
別テストに分割 | テストを分けた | 元々は | 当初は | 以前は
```

Words for English documents:

```text
# Descriptions of history, background or process
this time | existing | newly added | already implemented | before the change | after the change | before the update | after the update
reason for the change | reason for removal | old specification | issue # | Closes # | reverse engineer
this work | this issue | scope of this work | this change

# Framing that implies a history of restructuring
integrated into | integrate | consolidated into | consolidate | combined into | combine | merged into | merge
split into separate tests | separated the tests | originally | initially | previously | used to
```
