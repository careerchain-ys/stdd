# STDD 立ち上げガイド（新規プロジェクト）

これから作るプロジェクト（コードがまだ無い）に STDD を入れて立ち上げるための手順と判断基準をまとめる。
**既に稼働しているコードベースへの導入**は [`guide-for-existing-project.md`](./guide-for-existing-project.md) を参照。

> **本ガイドと仕組みの関係**
> - 本ガイド = 「**なぜ**そうするか」「各ステップで**何を判断するか**」を示す reference（人間が読む）
> - `starting-new-with-stdd` スキル = セッションで立ち上げを**実際に駆動する仕組み**（次に何をするかを進める）
> - 立ち上げPLAN（`docs/common/plans/stdd-bootstrap.md`）= **進捗状態**を保持（どの feature まで作ったか等）
>
> 3 者は重複しない。skill は本ガイドを参照し、状態は立ち上げPLANに書く。

---

## 1. 基本の考え方

STDD の定常運用は **Spec → Test → 実装** の一方向。新規プロジェクトには既存実装が無いので、この流れをそのまま回していけばよい。既存プロジェクトで必要になる「実装から Spec を起こす」導入フェーズは無く、遡行スキル（`reverse-engineering-*`）も使わない。

| | 新規（本ガイド） | 既存（[guide-for-existing-project](./guide-for-existing-project.md)） |
| --- | --- | --- |
| SSoT | 最初から **Spec** | 導入時は実装 → 一巡後 Spec |
| common 階層 | **前方設計**（仮説として書き、feature で検証） | 実装から **逆生成** |
| 使う中心スキル | `documenting-requirements`・`documenting-tech-specs` / `auto-implement` | `reverse-engineering-*` |

ポイント:

- common 階層は**前方設計**：コードが無いので「目的・アクター・初期アーキ」を**仮説**として置き、feature を作りながら検証・更新する。確定していない箇所は**章を省略せず**、**要確認マーカー**（仮説とセットでユーザーに是非を確認させる注記。構文は `documenting-requirements` の「"To confirm" marker」を SSoT とする）を残し、確定したらマーカーを除去して埋める。
- 最初の feature を 1 本通した時点で立ち上げは実質完了し、以降は通常運用（既存機能の追加・変更）と地続き。

---

## 2. 立ち上げフロー全体

| step | 何をするか | 使うスキル | 人間判断 |
| ---- | ---------- | ---------- | -------- |
| **0** | scaffold / `.stdd.config.yml` 点検（common 階層前提で確認） | — | △ 構成確認 |
| **1** | **プロダクトコンセプトのヒアリング**（何を作るか / 要件概要を最低 1 レスポンス） | — | ★ どんなアプリ／要件概要 |
| **2** | アプリ骨組み生成（stack 固有） | （stack 手順へ委譲） | ★ 構成・コマンド疎通 |
| **3** | common 階層を**前方設計**（docs/common を埋める） | `documenting-requirements` → `documenting-tech-specs` | ★ 目的・アクター・初期アーキ |
| **4** | 最初の feature を順行 spec 化（P0 コアから 1 本） | `documenting-requirements` → `generating-wireframes` → `documenting-tech-specs` | ★ 粒度・スコープ |
| **5** | spec フォーマット策定 → テンプレ特化 | `tailoring-spec-format` | ★★ フォーマット |
| **6** | feature を順行 STDD でループ | `documenting-plans` → `auto-implement` → `verifying-consistency` | ★ 粒度（機能ごと） |
| **7** | 立ち上げ完了 → 通常運用へ地続き | `auto-implement`（以降） | 完了確認 |

★ = 人間主体の判断ポイント（skill はここで停止して確認する）。

---

## 3. 各ステップの判断観点

### step 0: セットアップ

- `npx @careerchain/stdd init` で導入済みなら `.stdd.config.yml`・`.claude/`・`docs/` が揃っている。点検のみ。
- 単一アプリか複数アプリかで `docs.layout` のパス規約が変わる。common 階層は既定で有効（`docs.layout.common_requirements` / `common_architecture`）。
- 開発フィードバックの起票と工程テレメトリは、GitHub を使うなら導入直後から使える（`.stdd.config.yml` の `feedback` / `telemetry` は既定値で動く）。最初の起票の前に `recording-dev-feedback` がラベルを作る（`dev-feedback.sh setup`）。仕組みは `feedback-loop.md`。

### step 1: プロダクトコンセプトのヒアリング ★

- **技術スタック等の確認より前に必ず実施する**。「どんなシステム／アプリ／サービスを作りたいか／要件の概要は？」を聞き、**最低 1 レスポンス**を得る。
- **詳細度は問わない**。1 レスポンス得たら、追加質問で深掘りせず次ステップへ進める（不足は step 3 で仮説＋要確認マーカーとして補い、feature 開発で検証して更新する前提）。
- 得た回答は立ち上げPLAN の「プロダクトコンセプト」セクションに**そのまま転記**し、step 2（stack 選定の判断材料）と step 3（common 階層前方設計の起点）の双方で参照する。

### step 2: アプリ骨組み生成（stack 固有）

- **STDD は stack 非依存**。特定フレームワークに縛られず、ユーザーが選んだ任意の stack（Next.js / Rails / Django / Laravel / Vite+React など）で立ち上げられる。**本ガイドにはコマンドを書かない**。
- `starting-new-with-stdd` スキルが、ユーザーの stack 指定で 3 通りに分岐して対話駆動する（step 1 のコンセプトを判断材料に使う）:
  - **Next.js / Supabase を指定** → 同梱の `nextjs-supabase-starter`（playwright 込み）を SSoT に立ち上げ。
  - **それ以外の stack を指定** → そのフレームワーク公式の scaffold CLI を SSoT に汎用駆動。
  - **未指定** → コンセプトに適合する stack を踏み込んで提案。素直な Web アプリなら同梱 `nextjs-supabase` をデフォルト候補として一押しし、別 stack が適すれば理由つきで推奨する。
- 骨組み生成後、`apps[].path` / `commands.*` を実体に合わせて確認（実際に `commands.test` / `typecheck` が動くか）。stack により `commands.typecheck` は `tsc` とは限らない（例: `mypy` / `rubocop` / 省略可）。
- コマンドが動いたら `setting-up-ci` で CI を設定し、以降の PR が検査を通るようにする（→ [`discipline-automation.md`](discipline-automation.md) §3.4）。

### step 3: common 階層の前方設計 ★

- `docs/common/REQUIREMENTS.md`（サービス目的・登場アクター・アプリ構成）と `ARCHITECTURE.md`（システム概要：システム構成・レイヤ規約）を人間と起こす。データモデルは `TABLE_DEFINITION.md`、API contract は `API_SPEC.md`（API がある場合）に分けて起こす。`ARCHITECTURE` / `TABLE_DEFINITION` / `API_SPEC` は技術 spec (tech_specs) の common 分（→ `stdd-methodology.md` §3）。step 1 のコンセプトを起点にする。
- **前方設計ゆえ「実装が真実」は効かない**。確定し切らない部分は**仮説**として置き、**要確認マーカー**を添えてユーザーに是非を確認させる。テンプレートの章は省略せず仮説で埋めて網羅性を保ち、feature 開発で検証して更新する（過度に作り込まない）。

### step 4: 最初の feature

- P0 のコア機能を 1 つ選び、順行で spec 化（REQUIREMENTS → 必要なら wireframe → 技術 spec。`layered` は API_DESIGN / SCREEN_DESIGN と各テスト設計、`single` は TECH_DESIGN / TEST_PLAN）。
- ここで作った spec が step 5 のフォーマット策定の素材になる。**まず 1 本通してから一般化**する（Rule of Three）。
- **Spec 粒度（どの画面・機能を 1 Spec にまとめるか）は必ず確認**。

### step 5: フォーマット策定とテンプレ特化 ★★

- step 3・4 の実物を見ながら、このプロジェクト固有の spec フォーマットを決め反映する。`tailoring-spec-format` スキルが駆動する。
- 新規では common 階層がまだ薄い前提で、決定は仮置きでよい（step 7 以降の運用で `tailoring-spec-format` を再実行して育てる）。

### step 6: feature ループ

- `documenting-plans` で PLAN を切り、テスト（Red）→ 実装（Green）。`auto-implement` で駆動できる。
- 各 feature 完了で `verifying-consistency`（spec ⇔ test ⇔ 実装）。E2E は P0 のみ等は `stdd-methodology.md` §4 に従う。

### step 7: 通常運用への地続き化

- feature が回り始めたら立ち上げは完了。以降の追加・変更は通常の順行 STDD（`stdd-methodology.md` §5）と同じ。立ち上げPLAN は役目を終える。

### チームに導入する場合の注意

STDD を作った本人以外の開発者が使うと、負担が大きくなりやすい。判断の目安は `work-modes-and-limits.md` §3 を参照。

- **最初に使い方を説明する時間を取る。** skill は手順を抽象化したもので、なぜその手順なのかという背景は使う人に伝わらない。
  「ここは人が適宜判断する」という前提は通じないので、チームの開発フローと、判断が要る箇所の決め方を先に説明する。
- **判断が要る箇所を減らす。** `tailoring-spec-format` で文書の構成と既定値を決め、迷う箇所を表や設定で決めておく。
- **緊急モードの扱いを決めておく。** 障害対応などで速さが要るときは、ユーザーが明示して緊急モードを使える
  （`choosing-work-mode`）。緊急モードの PR が増え続けるなら、通常の進め方が重すぎる兆候として見直す。
- **要件の担当と実装の担当を分けるチームでは、分担のしかたを先に決める。** 現在の STDD は、開発者が要件から関わることを前提にしている。

---

## 4. 既存導入との違い 早見表

| 観点 | 新規（本ガイド） | 既存 |
| --- | --- | --- |
| 遡行（逆生成） | **無し** | 有り（導入時のみ） |
| common 階層 | 前方設計（仮説） | 逆生成（実装が真実） |
| 最初の向き | 順行 | 遡行 → 順行 |
| 固有 step | アプリ骨組み生成 | 機能インベントリ + 優先順 |
| 駆動スキル | `starting-new-with-stdd` | `introducing-stdd` |

---

## 5. 関連ドキュメント

- セッションで立ち上げを駆動する仕組み: `.claude/skills/starting-new-with-stdd/SKILL.md`
- 既存プロジェクトへの導入: [`guide-for-existing-project.md`](./guide-for-existing-project.md)
- 順行の通常フロー・テスト戦略: `stdd-methodology.md`（§4 テスト戦略 / §5 開発フロー・フロー図）
- フィードバックの収集と改善のループ: [`feedback-loop.md`](./feedback-loop.md)
- 作業モードと適用限界: [`work-modes-and-limits.md`](./work-modes-and-limits.md)
- スタック別の骨組み手順: 使用テンプレートの README（例: `nextjs-supabase-starter`）/ 各プラグイン
