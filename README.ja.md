[English](README.md) | 日本語

# STDD (Spec and Test Driven Development)

[![npm version](https://img.shields.io/npm/v/@careerchain/stdd)](https://www.npmjs.com/package/@careerchain/stdd)
[![npm downloads](https://img.shields.io/npm/dm/@careerchain/stdd)](https://www.npmjs.com/package/@careerchain/stdd)
[![license](https://img.shields.io/npm/l/@careerchain/stdd)](LICENSE)

STDD は、AI エージェントと人間の開発者が協働して仕様駆動・テスト駆動でソフトウェアを開発するための **方法論・テンプレート・skill / agent 群** を提供する OSS プロジェクトです。

```bash
npx @careerchain/stdd init   # 既存・新規どちらのプロジェクトにも STDD を導入
```

「**Spec → Test → Implementation**」を一方向に流す開発フローを軸に、Spec / Plan / Test / Code の整合性を AI エージェントが継続的に検証することで、プロジェクトの規模が拡大し、開発が長期にわたり継続しても、一貫したドキュメントとプロジェクトが両立できる開発体験を目指しています。

---

## STDD の始め方

**新規・既存のどちらでも手順は同じ**です。STDD を導入して Claude Code または Codex に「導入して」と伝えるだけ。
新規 / 既存の判定はルータースキル (`setup-stdd`) が自動で行い、適切な駆動スキルへ振り分けます。

```bash
cd my-project                 # 既存プロジェクト、または新規の空ディレクトリ
npx @careerchain/stdd init    # ① STDD 一式を導入（既定で Claude/Codex 両対応。--agent claude|codex|both）
claude                        # ② Claude Code（または codex）を起動
# ③ 「STDD を導入して」と伝える
```

3 ステップの内訳:

1. **`npx @careerchain/stdd init`** — 選んだエージェントのビューと `.stdd.config.yml`・`docs/` を**現在のディレクトリ**に配置します（`--agent claude|codex|both`、既定 both）。Claude ビューは `.claude/`（skill / agent / hook / settings）、Codex ビューは `.agents/skills`・`.codex/`（agents / hooks / config）と `AGENTS.md`（spec-first ルール注入）。いずれもファイル単位で**非破壊マージ**（既存設定やユーザー自作ファイルを汚染しない／`settings.json` は deep-merge・`AGENTS.md` はマーカーブロックのみ更新）。導入物は manifest（`.claude/.stdd/manifest.json` / `.stdd/codex-manifest.json`）で STDD 由来と判別できます。
2. **`claude`（または `codex`）** — AI コーディングエージェントを起動します。
3. **「STDD を導入して」** — `setup-stdd` ルーターがコードの有無を調べ、確認のうえ次へ委譲します。

| 判定 | 委譲先スキル | 駆動するフロー | 手順ガイド |
| --- | --- | --- | --- |
| **新規**（コードなし） | `starting-new-with-stdd` | アプリ骨組み → common 設計 → 最初の feature → フォーマット策定 → feature ループ | [`guide-for-new-project.md`](packages/core/docs/guide-for-new-project.md) |
| **既存**（コードあり） | `introducing-stdd` | 共通spec 逆生成 → 機能インベントリ → 代表機能リバース → フォーマット策定 → 機能ループ → 順行運用 | [`guide-for-existing-project.md`](packages/core/docs/guide-for-existing-project.md) |

進捗は `docs/common/plans/`（新規=`stdd-bootstrap.md` / 既存=`stdd-introduction.md`）に保持され、セッションを跨いで再開できます。
新規 / 既存が明確な場合は、ルーターを介さず `starting-new-with-stdd` / `introducing-stdd` を直接指名しても構いません。

### 以前の版から更新するとき

`npx @careerchain/stdd init` を再実行すると、配布から外れたファイルは、編集していなければ削除され、編集していれば残して報告されます。
要件・技術設計・PLAN の writer と `implementer` の agent は配布をやめ、メインのセッションが skill を使って書く形に変わりました
（[`skill-and-agent.md`](packages/core/docs/skill-and-agent.md)）。編集していて残った `requirements-writer` / `tech-specs-writer` /
`plan-writer` / `implementer` の定義は `auto-implement` から呼ばれないので、不要なら削除してください。

---

## ディレクトリ構成

```
stdd/
├── README.md / README.ja.md   # 本ファイル（英語 / 日本語）
├── AGENTS.md                  # AI エージェント設定（agents.md 標準準拠）
├── LICENSE                    # Apache License 2.0
├── NOTICE                     # 著作権表記
├── packages/
│   ├── core/                  # SSoT（エージェント非依存）— 各ビューの生成元
│   │   ├── docs/  schema/     # 方法論 / 導入ガイド / JSON Schema
│   │   └── skills/ agents/ hooks/ rules/  # skill / agent / hook / spec-first ルール
│   └── stdd/                  # 導入 CLI（npm パッケージ `@careerchain/stdd`）
├── scripts/
│   └── build-adapters.mjs     # core → 各エージェントビュー生成器（--check でドリフト検査）
├── templates/                 # 参照用プロジェクトテンプレート
│   ├── minimal/               # 最小構成テンプレート
│   └── nextjs-supabase-starter/ # Next.js + Supabase スターター（プラグイン同梱）
├── plugins/                   # 技術スタック別プラグイン
│   ├── nextjs-supabase/       # Next.js + Supabase 向け skill
│   ├── playwright/            # Playwright E2E 向け skill
│   └── worktree/              # git worktree + devcontainer 向け skill
├── .claude/                   # Claude ビュー（core から生成・committed）: agents / skills / hooks / rules
├── .agents/skills/            # Codex ビュー: skills（同一 SKILL.md 標準・生成）
├── .codex/                    # Codex ビュー: agents(TOML) / hooks / config（生成）
└── docs/                      # 方針・オーサリング規約・設計メモ
```

`.claude/` ・ `.agents/` ・ `.codex/` は `packages/core/` から `scripts/build-adapters.mjs` が生成する committed 生成物です（編集は core 側で行い、`npm run check:adapters` でドリフトを検査）。各プラグインディレクトリには `plugin.json`（プラグインメタデータ）と `skills/` が含まれます。プラグインの分離方針は [`docs/plugin-separation-policy.md`](docs/plugin-separation-policy.md) を参照してください。

---

## 関連ドキュメント

**導入ガイド（ユースケース別）**

- [`packages/core/docs/guide-for-new-project.md`](packages/core/docs/guide-for-new-project.md) — 新規プロジェクトの立ち上げ（最初から順行）
- [`packages/core/docs/guide-for-existing-project.md`](packages/core/docs/guide-for-existing-project.md) — 既存プロジェクトへの導入（遡行ブートストラップ → 順行）

**方法論**

- [`packages/core/docs/stdd-methodology.md`](packages/core/docs/stdd-methodology.md) — STDD 方法論（Spec 起点の一方向フロー・Spec の 2 階層構造・テスト戦略・開発フロー図）

**開発・運用の参考**

- [`AGENTS.md`](AGENTS.md) — AI エージェント向けのプロジェクト情報
- [`packages/core/README.md`](packages/core/README.md) — core パッケージ・`.stdd.config.yml` の詳細
- [`docs/plugin-separation-policy.md`](docs/plugin-separation-policy.md) — プラグイン分離方針・core skill 一覧
- [`docs/config-driven-authoring.md`](docs/config-driven-authoring.md) — skill / agent / hook の設定駆動オーサリング規約
- [`SECURITY.md`](SECURITY.md) — セキュリティ脆弱性の報告経路

---

## 現状の制約

- **対象は「ブラウザで操作する Web アプリ」に限定**しています。方法論・テンプレート自体は技術スタック非依存で、任意の Web フレームワーク（Next.js / Rails / Django / Laravel など）で立ち上げられますが、QA フローのブラウザ動作確認（Playwright MCP）やワイヤーフレーム / UI キャプチャが**ブラウザ UI を前提**とするため、ネイティブモバイルアプリ（React Native 等）や UI を持たない CLI / バックエンド専用サービスは現状の主対象外です。
- **方法論としての適用限界**があります。STDD は既定で品質を優先するため、要件が頻繁に変わる段階や速度が求められる段階では負担が大きくなります。速さが必要な場面のための緊急モード（ユーザーが明示したときだけ入る）と、STDD をそのまま当てるべきでない局面の判断の目安は [`作業モードと適用限界`](packages/core/docs/work-modes-and-limits.md) にまとめています。
- 公式に対応している AI エージェントは **Claude Code** と **OpenAI Codex** です。単一の SSoT（`packages/core`）から各エージェントのネイティブ形式（Claude=`.claude/`、Codex=`.agents/skills`・`.codex/`・`AGENTS.md`）を生成します。`npx @careerchain/stdd init --agent claude|codex|both`（既定 both）で選択できます。Claude Code では Opus 5.6（別名 `opus`）を既定のモデルとし、v2.1.354 以降を推奨します（詳細は [`model-selection.md`](packages/core/docs/model-selection.md)）。他エージェントも agents.md 標準の `AGENTS.md` を提供しているため随時対応を検討中です。

---

## コントリビューションについて

本リポジトリは **read-only 配布** です。外部からの Issue / Pull Request / コミュニティ貢献は受け付けていません（Apache License 2.0 の範囲で自由に fork・利用できます）。

例外として、**セキュリティ脆弱性の報告のみ** [`SECURITY.md`](SECURITY.md) に記載の GitHub Private Vulnerability Reporting 経由で受け付けます。

---

## ライセンス

[Apache License 2.0](LICENSE)

著作権表記は [`NOTICE`](NOTICE) を参照してください。
