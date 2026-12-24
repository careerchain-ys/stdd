# AGENTS.md

このファイルは [agents.md](https://agents.md/) 標準に準拠した、AI エージェント向けのプロジェクト情報です。Claude Code をはじめとする AI エージェントは、リポジトリ作業を始める前にまず本ファイルを参照してください。

---

## プロジェクト概要

**STDD (Spec and Test Driven Development)** は、AI エージェントと人間の開発者が協働し、仕様駆動・テスト駆動で開発を進めるための方法論・テンプレート・skill / agent 群を提供する OSS プロジェクトです。

- **対象**: あらゆる Web アプリケーションプロジェクト
- **想定読者**: stdd を導入する外部開発者 / プラグイン開発者 / リポジトリメンテナ / AI エージェント
- **言語**: ドキュメントは日本語。英訳は将来検討
- **ライセンス**: Apache License 2.0

エージェントが最初に読むべき参考資料:

- `README.md` — リポジトリの全体像
- `packages/core/docs/stdd-methodology.md` — STDD 方法論（開発フロー図を含む）
- `docs/plugin-separation-policy.md` — プラグイン分離方針

---

## セットアップ手順

リポジトリをクローン直後にエージェントが実行すべきセットアップは以下です。

```bash
# 1. リポジトリを取得
git clone https://github.com/careerchain-ys/stdd.git
cd stdd

# 2. JSON Schema 検証ツールを取得（ローカル検証で使用、任意）
npx -y ajv-cli@5 compile --spec=draft2020 -s packages/core/schema/.stdd.config.schema.json

# 3. プラグイン構造を確認
ls plugins/
```

stdd 本体はドキュメント・テンプレート・skill / agent 定義と、導入コマンド `packages/stdd`（`@careerchain/stdd`、TypeScript）で構成されます。`npm install` が要るのは `packages/stdd` をビルド・テストするときだけです。

下流プロジェクトに stdd を組み込む場合は、`README.md` の Quick Start に従って `.stdd.config.yml` を作成してください。

---

## ビルド・テスト・lint コマンド

導入コマンドは `npm test -w @careerchain/stdd`（ビルドを含む）で確かめます。それ以外は以下の **検証コマンド** で確かめます。

| 目的                          | コマンド                                                                       |
| ----------------------------- | ------------------------------------------------------------------------------ |
| JSON Schema の構文検証        | `npx -y ajv-cli@5 compile --spec=draft2020 -s packages/core/schema/.stdd.config.schema.json`      |
| `.stdd.config.yml` の妥当性検証 | YAML を JSON に変換してから `ajv-cli validate` で検証する。詳細手順は [`packages/core/README.md`](packages/core/README.md) の「JSON Schema のローカル検証」セクション（`js-yaml` を介した変換例を含む）を参照 |
| プラグインメタデータの構文検証 | `for f in plugins/*/plugin.json; do python3 -m json.tool "$f" > /dev/null && echo "OK $f"; done` |
| 禁止語監査                    | リポジトリの公開状態に応じて、旧名称・固有名詞が残っていないかを `grep -rI` で確認                                          |
| トレーサビリティ監査スクリプトの検証 | `bash test/trace-audit.test.sh`（`packages/core/hooks/trace-audit.sh` の順方向 gap 検知・逆方向影響範囲の振る舞いテスト）        |
| 設計書の表の突合の検証 | `bash test/trace-tables.test.sh`（layered の設計書一式を 1 か所ずつ壊し、レスポンスコード・行の ID・受入基準の突合が不合格にすることと、日英のテンプレートの例文を読めることを確かめる） |
| フィードバックの仕組みのスクリプトの検証 | `bash test/dev-feedback.test.sh` / `bash test/pr-telemetry.test.sh` / `bash test/collect.test.sh`（偽の `gh` と `jq` で、起票・再発・見送り・テレメトリの投稿と集計の振る舞いを確かめる） |
| PR 前レビューの台帳とゲートの検証 | `bash test/review-gate.test.sh`（担当の決定・処置の導出・ゲートの 3 条件と、`gh pr create` の直前のフック） |
| 並行作業の重なりの検出の検証 | `bash test/work-overlap.test.sh`（ほかの作業ツリー・作成中の PR との重なりの検出を確かめる） |
| 緊急モードのスクリプトとフックの検証 | `bash test/work-mode.test.sh`（申し出の記録・宣言・解除と、pre-push の緩和を確かめる） |
| 規律のフックの検証 | `bash test/agent-scope-guard.test.sh` / `bash test/worktree-lock.test.sh` / `bash test/test-scope-guard.test.sh`（reviewer の書き込みの制限・作業ツリーの突合・全件テストの抑止を確かめる） |
| レビューの起動の形の判定の検証 | `bash test/review-runner.test.sh`（agent teams が使えるかの判定。settings の env・環境変数・Codex を確かめる） |
| agent の役割の検査 | `node --test test/agent-roles.test.mjs`（配る agent が書き込みの道具を持たないか。基準は `packages/core/docs/skill-and-agent.md`） |
| モデルの使い分けの検査 | `node --test test/model-selection.test.mjs`（agent とメインの会話の既定が章 §2 どおり・固定の思考予算を配らない・Codex の生成物にモデルが無い・別名の一覧が生成器と導入コマンドと schema で一致することを確かめる。設定の上書きの振る舞いは `packages/stdd` の `npm test`） |
| skill / agent の強調の言葉の検査 | `node --test test/harness-wording.test.mjs`（「必ず」「絶対に」や `IMPORTANT` などを書いていないか。対象は `packages/core`・`plugins/`・本ファイル。規約は `docs/config-driven-authoring.md` §11） |
| skill / agent の文字数の検査 | `npm run check:harness-size`（1 本あたりの上限と総量の基準値。規約は `docs/config-driven-authoring.md` §7。スクリプトのテストは `node --test test/harness-size.test.mjs`） |
| 出力言語のルールの検査 | `node --test test/output-language.test.mjs`（会話と成果物の言語の決め方が rule と agent にあり、skill に日本語の決め打ちが無いことを確かめる。方針は `docs/i18n-plan.md`） |
| 設計書の構造定義の検査 | `node --test test/doc-structure.test.mjs`（テンプレートの章名・列名・版の宣言が `documenting-tech-specs/references/doc-structure.json` と一致するか。日英の両方） |
| テンプレートの日英の対応の検査 | `node --test test/template-languages.test.mjs`（`templates/` と `examples/` の英語版 `<名前>.en.<拡張子>` の欠落・構造と ID の食い違い・訳し残しを不合格にする。規約は `docs/config-driven-authoring.md` §12） |
| 改修の伝播と転記の検査の検証 | `bash test/spec-propagation.test.sh` / `bash test/state-claims.test.sh`（依存関係から直す文書を出すこと・古い記述の残りの検出・転記の検出と、STDD 自身の skill・agent・規約に転記が無いことを確かめる） |
| 生成物のドリフト検査          | `npm run check:adapters`（`.claude/` `.agents/` `.codex/` が `packages/core/` と一致するか検査。agent は共通の部品を差し込んだ結果で判定する）                          |
| agent の共通の部品の検査 | `node --test test/shared-parts.test.mjs`（部品の参照が壊れていれば生成が失敗すること・配る agent に部品へ寄せていない書き写しが無いこと。規約は `docs/config-driven-authoring.md` §10） |

> **Core + Adapter**: skill / agent / hook / spec-first ルールの SSoT は `packages/core/{skills,agents,hooks,rules}` です。`scripts/build-adapters.mjs`（`npm run build:adapters`）がこれを各エージェントのネイティブ形式へ生成します — Claude ビュー `.claude/`、Codex ビュー `.agents/skills`・`.codex/`（agents は TOML、hooks は `.codex/hooks.json` + 共有スクリプト）。生成物は committed です。**編集は `packages/core/` 側で行い**、`.claude/` 等の生成物を直接編集しないでください（`npm run check:adapters` がドリフトを検出します）。下流への導入は `stdd init --agent claude|codex|both` が担います。

下流プロジェクト側の `.stdd.config.yml` には `commands.typecheck` / `commands.test` / `commands.lint` を定義してください。stdd の skill / agent はこれらの設定を参照してコマンドを実行します。

---

## コードスタイル

- **言語**: ドキュメント・コメントは日本語を基本とする
- **Markdown**: 見出しは `#`（H1）から始まり、コード塊は ` ``` ` でフェンス
- **JSON**: インデント 2 スペース。`plugin.json` は各プラグインのメタデータ（`id` / `name` / `version` / `skills` / `description`）を記述する
- **YAML**: インデント 2 スペース。`.stdd.config.yml` のキーは snake_case（例: `primary_branch`）
- **ファイル名**: skill / agent / plugin の ID は kebab-case
- **Spec / PLAN ドキュメント**: `.claude/skills/documenting-requirements/templates/` ・ `.claude/skills/documenting-tech-specs/templates/` ・ `.claude/skills/documenting-plans/templates/` 配下の構造を踏襲

詳細は `.claude/skills/documenting-requirements/SKILL.md`（要件）・ `.claude/skills/documenting-tech-specs/SKILL.md`（技術設計）および `.claude/skills/documenting-plans/SKILL.md` を参照してください。

---

## テスト方針

STDD では **Spec → Test → Implementation** の順序で進めます（実装を先に直すと、Spec が SSoT として信用できなくなるため）。

1. **Spec 作成**: `REQUIREMENTS.md`（ビジネス要件）・`TECH_DESIGN.md`（技術設計）・`TEST_PLAN.md`（テスト戦略）を先に書く。技術系の設計書（`TECH_DESIGN` / `TEST_PLAN` と common の `ARCHITECTURE` / `TABLE_DEFINITION` / `API_SPEC` / `DESIGN`）は技術 spec (tech_specs) と総称する。テーブル・API は common の `TABLE_DEFINITION.md` / `API_SPEC.md` に集約し feature から参照する。UI を持つ機能では `generating-wireframes` スキルで HTML ワイヤーフレームを生成し、REQUIREMENTS.md の「2.4 UI/UX・画面」から参照する
2. **Test 作成**: TEST_PLAN.md のテスト戦略に基づきテストを書く（Red 状態の確認）
3. **Implementation**: テストが Green になるよう最小限の実装を行う

テスト層の責務分離:

| 層           | 責務                                                          |
| ------------ | ------------------------------------------------------------- |
| Unit         | 単一関数・コンポーネントの振る舞い                            |
| Integration | 複数モジュール間の連携（DB / API / Server Action 等）         |
| E2E          | ユーザー視点のシナリオ（Playwright を用いる場合は plugins/playwright を参照） |

stdd 本体（ドキュメント・テンプレート）は監査スクリプト（grep / JSON validation / schema validation）でテストを構成します。具体的な検証コマンドは本ファイルの「検証コマンド」セクションを参照してください。

---

## セキュリティ留意事項

- **シークレット**: API キー・トークン・パスワードをコミットしない（公開リポジトリなので、後から消しても漏えいは取り消せない）。`.env` 系ファイルは `.gitignore` で除外する
- **個人情報**: 個人を特定可能な情報（氏名・メールアドレス・内部ホスト名等）を含むサンプルをコミットしない
- **公開リポジトリで扱わない情報**: 社内プロジェクト固有の値・テストユーザー情報・本番ホスト名は持ち込まない
- **脆弱性報告窓口**: 脆弱性は公開せず [`SECURITY.md`](SECURITY.md) に記載の GitHub Private Vulnerability Reporting 経由で報告する

---

## コミット / 変更ガイドライン

> 本リポジトリは read-only 配布で、外部からの Issue / Pull Request は受け付けていません（[`README.md`](README.md) 参照）。以下はメンテナ内部の変更運用ルールです。

- **コミット粒度**: 1 コミット = 1 論理的変更。リファクタと機能追加は分離
- **コミットメッセージ**: 本文に「何を」「なぜ」を記載
- **検証**: 作業中は変更に関わる検証コマンドだけを実行し、PR を作る前に全項目を 1 回通す（このリポジトリには CI が無いため）
- **評価結果 (eval-result)**: skill / agent を変更する際は評価スコアの記録を **強く推奨**
- **破壊的変更**: schema / skill API / plugin interface の破壊的変更はコミット / リリースノートに明記する

---

## 参考: 主要ファイルの位置

| 種別                  | パス                                            |
| --------------------- | ----------------------------------------------- |
| 方法論ドキュメント（開発フロー図を含む） | `packages/core/docs/stdd-methodology.md` |
| フィードバックの収集と改善のループ | `packages/core/docs/feedback-loop.md` |
| 作業モードと適用限界 | `packages/core/docs/work-modes-and-limits.md` |
| 規律の自動化 | `packages/core/docs/discipline-automation.md` |
| PR 前レビュー | `packages/core/docs/review-process.md` |
| 並行作業の規律 | `packages/core/docs/parallel-work.md` |
| skill と agent の使い分け | `packages/core/docs/skill-and-agent.md` |
| 設計書のラインナップと章立て | `packages/core/docs/spec-lineup.md` |
| 仕様変更への追随 | `packages/core/docs/spec-revision.md` |
| ID チェーンの突合 | `packages/core/docs/id-chain.md` |
| skill / agent / hook / rule の SSoT | `packages/core/{skills,agents,hooks,rules}/`      |
| 要件テンプレート      | `packages/core/skills/documenting-requirements/templates/`             |
| 技術設計テンプレート  | `packages/core/skills/documenting-tech-specs/templates/tech-design.md` |
| PLAN テンプレート     | `packages/core/skills/documenting-plans/templates/plan.md`             |
| 設定 JSON Schema      | `packages/core/schema/.stdd.config.schema.json` |
| ビュー生成器          | `scripts/build-adapters.mjs`（`npm run build:adapters` / `check:adapters`） |
| Claude ビュー（生成物） | `.claude/skills/` `.claude/agents/`             |
| Codex ビュー（生成物）  | `.agents/skills/` `.codex/agents/*.toml` `.codex/hooks.json` `.codex/config.toml` |
| マルチエージェント対応 設計メモ | `docs/multi-agent-support.md`                 |
| プラグイン            | `plugins/`                                      |
