# 日英の用語集

skill・agent・rule（英語が原文）と、人向けドキュメント（日本語が原文、英語が翻訳版）で同じ語を使うための対訳。
Spec の章名・列名・語彙は [`doc-structure.json`](../packages/core/skills/documenting-tech-specs/references/doc-structure.json) が正本で、ここには写さない。

## 1. 用語

| 日本語 | 英語 |
| --- | --- |
| 要件 / 要件定義 | requirements |
| 技術設計 / 技術 spec | technical design / technical specs (tech_specs) |
| テスト設計（統括 / 層別） | test design (overall / per-layer) |
| feature 階層 / common 階層 | feature level / common level |
| 受入基準 | acceptance criterion (criteria) |
| 業務ルール / 機能ルール | business rule / feature rule |
| 状態遷移 / その他処理フロー | state transition / other process flow |
| 操作 / 判定表 | operation / decision table |
| 担保する / 担保先 | cover / what covers it（列名は Covered by） |
| 振る舞い | behavior |
| 正本・SSoT | single source of truth (SSoT) |
| 転記 / 転記せず参照する | copied fact / refer, do not copy |
| 要確認マーカー | "To confirm" marker（印は `⚠️To confirm` / `⚠️要確認`） |
| 前方設計 / 逆生成 | forward design / reverse engineering |
| 順行運用 / 通常運用 | forward operation / regular operation |
| 導入 / 立ち上げ | introduction / bootstrap |
| 導入先 | the project that installs STDD (target project) |
| テーラリング | tailoring |
| 作業ツリー / 主ブランチ | worktree / primary branch |
| 作業モード（通常 / 緊急） | work mode (normal / emergency) |
| 規律 / 規約 | discipline / convention |
| 指摘 / 処置 / 台帳 | finding / disposition / ledger |
| 発生条件・頻度・影響・影響先 | trigger, frequency, impact, affected parties |
| 重大度 / 確信の段階 | severity / confidence level |
| 起票 / 再発 / 見送り | file (an issue) / recurrence / deferral |
| 工程 / 工程テレメトリ | phase / process telemetry |
| 改善施策 / 登録簿 / 棄却 | improvement measure / registry / rejected |
| 効いた / 部分 / 効いていない / 打ち消された / 測れない / 未判定 | worked / partial / did not work / offset / not measurable / pending |
| 棚卸し | stocktaking |
| 節目（ユーザーの承認を待つ） | checkpoint |
| 呼び出し元 | caller |
| 方法論 | methodology |
| 観点 | review aspect |

## 2. ほかの文書から名前で参照される見出し

| 場所 | 日本語 | 英語 |
| --- | --- | --- |
| `rules/stdd-spec-first.md` | 言語 / 確かめる量 | Language / How much to verify |
| `documenting-requirements` | 絶対ルール: SSOT原則 | SSoT principle |
| `documenting-requirements` | 要確認マーカー | "To confirm" marker |
| `documenting-requirements` | Priority（優先度）ガイドライン | Priority guidelines |
| `documenting-requirements/guides/stdd-violations.md` | 要確認マーカーの例 / 具体例 | "To confirm" marker examples / Examples |
| `documenting-tech-specs` | 1. 構成（ラインナップ）を確かめる | 1. Check the lineup |
| `auto-implement/references/phases.md` | reviewer の使い方 | How to use reviewers |
| `auto-implement/references/phases.md` | 依頼と判定 | Requests and verdicts |
| `auto-implement/references/phases.md` | 起動の仕方 | How to launch |
| `auto-implement/references/phases.md` | 作業ツリーを分ける | Separate worktrees |
| `auto-implement/references/phases.md` | 工程の記録（工程テレメトリ） | Phase records (process telemetry) |
| `reviewing-changes/references/reporting.md` | 確かめて問題が無かったもの / 気づき | Checked and found no problem / Observations |
| `assessing-change-impact` | 何が変わったか | What changed |
| `create-pr`（PR 本文） | 緊急モード / 備考 | Emergency mode / Notes |
| `introducing-stdd`・`starting-new-with-stdd` | 初回フロー / step 0: 対話的セットアップ | First-run flow / step 0: interactive setup |
| agent | 報告の書式 / 参照すべきスキル / レビュー観点 / 編集の範囲 | Report format / Skills to refer to / Review aspects / Editing scope |
