# STDD 導入ガイド（既存プロジェクト）

既に稼働しているコードベースへ STDD を導入するための手順と判断基準をまとめる。
**新規プロジェクト（コードがまだ無い）の立ち上げ**は [`guide-for-new-project.md`](./guide-for-new-project.md) を参照。

> **本ガイドと仕組みの関係**
> - 本ガイド = 「**なぜ**そうするか」「各ステップで**何を判断するか**」を示す reference（人間が読む）
> - `introducing-stdd` スキル = セッションで導入を**実際に駆動する仕組み**（次に何をするかを進める）
> - 導入PLAN（`docs/common/plans/stdd-introduction.md`）= **進捗状態**を保持（どの機能がリバース済みか等）
>
> 3 者は重複しない。skill は本ガイドを参照し、状態は導入PLANに書く。

---

## 1. 基本の考え方 — 導入は「遡行ブートストラップ」

STDD の定常運用は **Spec → Test → 実装** の一方向（順行）。
だが既存プロジェクトには実装が先に存在するため、**導入時だけ** 矢印を逆に流し、
**実装 → Spec → Test** で「動いている実装を SSoT 化（ドキュメント化・テスト化）」する。

| フェーズ | 方向 | SSoT（真実の出所） | 使うスキル |
| --- | --- | --- | --- |
| **導入（ブートストラップ）** | 実装 → Spec → Test | **実装** | `reverse-engineering-common-spec` / `reverse-engineering-feature-spec` |
| **運用（定常）** | Spec → Test → 実装 | **Spec** | `auto-implement` |

ポイント:

- 遡行は **導入時の一度きり**。一巡したら順行に切り替わる。
- 遡行フェーズでは「実装が真実」。理想論や推測で Spec を書かず、必ず実装・設定・型定義を確認する。
- 確信が持てない箇所は**要確認マーカー**（`**⚠️要確認**｜仮説: … ／確認: …`）を残す。逆生成でも「実装からこう読めた」という**仮説とセット**で置き、人間レビューで是非を確定したら除去する。構文は `documenting-requirements` の「"To confirm" marker」を SSoT とする。

---

## 2. 導入フロー全体

| step | 何をするか | 使うスキル | 人間判断 |
| ---- | ---------- | ---------- | -------- |
| **0** | セットアップ（`.stdd.config.yml` 作成、テンプレ・skill 配置） | — | △ 構成確認 |
| **1** | コードベース全体 → common 階層生成 | `reverse-engineering-common-spec` | △ 要確認マーカーの解消 |
| **1.5** | 機能インベントリ作成 + 優先順決定 → 導入PLAN 作成 | — | ★ 優先順 |
| **2** | 代表機能 1 つをリバース（spec + test） | `reverse-engineering-feature-spec` | ★ 粒度・スコープ |
| **3-4** | spec フォーマット策定 → テンプレへ反映（テーラリング） | `tailoring-spec-format` | ★★ フォーマット |
| **5** | 残り機能を導入PLANの優先順でループ | `reverse-engineering-feature-spec` | ★ 粒度（機能ごと） |
| **6** | 以降の新機能は順行 STDD で実装 | `auto-implement` | 通常運用 |
| **7** | フォーマット・テンプレを運用しながらブラッシュアップ | `tailoring-spec-format` | ★ 随時 |

★ = 人間主体の判断ポイント（skill はここで停止して確認する）。

---

## 3. 各ステップの判断観点

### step 0: セットアップ

- `.stdd.config.yml` をプロジェクト構成に合わせて作成（`apps[]`, `commands`, `docs.layout`）。
- 単一アプリか複数アプリかで `docs.layout` のパス規約が変わる。
- common 階層を使うなら `docs.layout.common_requirements` / `common_architecture` を設定。
- 具体的な対話手順（点検 → 草案 → 確認 → 書き込み → schema 検証）は `introducing-stdd` スキルの「step 0: interactive setup」を参照。
- 開発フィードバックの起票と工程テレメトリは、GitHub を使うなら導入直後から使える（`.stdd.config.yml` の `feedback` / `telemetry` は既定値で動く）。最初の起票の前に `recording-dev-feedback` がラベルを作る（`dev-feedback.sh setup`）。仕組みは `feedback-loop.md`。

### step 1: common spec のリバース

- `reverse-engineering-common-spec` を実行し `docs/common/REQUIREMENTS.md` + `ARCHITECTURE.md`（システム概要）+ `TABLE_DEFINITION.md`（テーブル定義）+ `API_SPEC.md`（API がある場合）を生成。
- 出力の**要確認マーカー**は「人間に確認すべき項目（仮説つき）」として後で潰す。

### step 1.5: 機能インベントリと優先順 ★

- ルーティング・ページ・主要ドメインから「機能の一覧」を洗い出す。
- **どの順でリバースするか**を決める（P0 のビジネス中核機能から先に）。全機能を一括でやらない。
- 結果を**導入PLAN**に落とす（チェックリスト化）。

### step 2: 代表機能のリバース

- まず 1 機能だけ `reverse-engineering-feature-spec` で通す。
- ここで得た spec の形が、step 3-4 のフォーマット策定の素材になる。
- **Spec 粒度（どの画面・機能を 1 Spec にまとめるか）は必ず開発者に確認**。

### step 3-4: フォーマット策定とテンプレ特化 ★★（ガイドの肝）

step 1・2 の実物を見ながら、このプロジェクト固有の spec フォーマットを決め、テンプレに反映する。
この策定〜反映は `tailoring-spec-format` スキルが駆動する（決定は人間、skill は選択肢提示・記録・反映を担う）。
**テーラリング・チェックリスト**:

```
□ 必須/任意の spec ファイルを決める（feature 必須: REQUIREMENTS〔要件 spec〕と、`docs.lineup` で選ぶ技術 spec〔`layered`（新規導入の既定）: API_DESIGN・SCREEN_DESIGN と各テスト設計・TEST_DESIGN ／ `single`: TECH_DESIGN・TEST_PLAN〕、任意: wireframes。common: REQUIREMENTS と ARCHITECTURE / TABLE_DEFINITION / API_SPEC / DESIGN〔技術 spec、DESIGN は任意〕。技術系の設計書の総称が技術 spec (tech_specs)。画面項目定義は SCREEN_DESIGN（`single` では TECH_DESIGN）のセクション）
□ common ARCHITECTURE（システム概要）にプロジェクト固有セクションを足すか（認証・認可 / RLS / 通知 / 権限境界 等）。データモデルは TABLE_DEFINITION、API contract は API_SPEC に分離
□ docs.layout のパス規約を確定（単一/複数アプリ、feature_path の切り方）
□ Priority(P0/P1/P2) 基準をこのプロジェクトのビジネス優先度に合わせて言語化
□ テスト層の責務分担（E2E は P0 のみ 等）を既存テスト資産に合わせて調整
□ 命名・用語をプロジェクト固有語彙に揃える（テンプレのプレースホルダを実値へ）
□ 決定事項は導入PLANの「フォーマット決定ログ」に残す
```

- テンプレ本体（`.claude/skills/*/templates/`）は壊さず、自プロジェクトの `docs/` 配下にコピーして特化するのが基本。

### step 5: 機能ループ

- 導入PLANの優先順で、残り機能を `reverse-engineering-feature-spec` で順に処理。
- 機能ごとに粒度・スコープを確認（バッチ全自動にしない）。
- 各機能完了で導入PLANのチェックを更新。`/verifying-consistency` で spec ⇔ test ⇔ 実装 を確認。

### step 6: 順行運用へ

- 移行の前に `setting-up-ci` で CI を設定し、以降の PR が検査を通るようにする（→ [`discipline-automation.md`](discipline-automation.md) §3.4）。
- 既存機能の spec が一通り揃ったら、以降の新機能・変更は `auto-implement`（Spec → Test → 実装）で進める。
- ここで導入（遡行）フェーズは終了。

### step 7: ブラッシュアップ ★

- 運用しながらフォーマットの過不足を調整。変更はテンプレと運用中 spec の両方に反映。
- step 3-4 と同じ `tailoring-spec-format` スキルを再実行する（運用中 spec への影響洗い出しを含む）。
- SSOT 原則を守る（履歴・経緯・「今回の変更」を spec に書かない）。

### チームに導入する場合の注意

STDD を作った本人以外の開発者が使うと、負担が大きくなりやすい。判断の目安は `work-modes-and-limits.md` §3 を参照。

- **最初に使い方を説明する時間を取る。** skill は手順を抽象化したもので、なぜその手順なのかという背景は使う人に伝わらない。
  「ここは人が適宜判断する」という前提は通じないので、チームの開発フローと、判断が要る箇所の決め方を先に説明する。
- **判断が要る箇所を減らす。** `tailoring-spec-format` で文書の構成と既定値を決め、迷う箇所を表や設定で決めておく。
- **緊急モードの扱いを決めておく。** 障害対応などで速さが要るときは、ユーザーが明示して緊急モードを使える
  （`choosing-work-mode`）。緊急モードの PR が増え続けるなら、通常の進め方が重すぎる兆候として見直す。
- **要件の担当と実装の担当を分けるチームでは、分担のしかたを先に決める。** 現在の STDD は、開発者が要件から関わることを前提にしている。

---

## 4. 関連ドキュメント

- セッションで導入を駆動する仕組み: `.claude/skills/introducing-stdd/SKILL.md`
- 2 階層構造と方法論: `stdd-methodology.md` §3.1
- 開発フロー図: `stdd-methodology.md` §5
- フィードバックの収集と改善のループ: `feedback-loop.md`
- 作業モードと適用限界: `work-modes-and-limits.md`
- common 階層のリバース: `.claude/skills/reverse-engineering-common-spec/SKILL.md`
- 機能単位のリバース: `.claude/skills/reverse-engineering-feature-spec/SKILL.md`
