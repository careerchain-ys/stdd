# STDD (Spec and Test Driven Development) — 方法論ガイド

## 1. STDD とは

### 1.1 定義

仕様 (Spec) を先に定義し、その仕様に基づいてテストを作成し、テストを通すために実装する開発手法。

### 1.2 特徴ともたらされるメリット

STDD は次の 2 つを特徴とする。

- 仕様の事実ごとに SSoT (Single Source of Truth) が 1 か所あり、常に最新の状態に維持される。SSoT の多くは自然言語の Spec だが、実装より先に決めるコード（contract のコード）が SSoT になる事実もある（→ 3.5）
- 開発を Spec → テスト → 実装 の一方向で進め、Spec / テスト / 実装 の一貫性を保つ

これらは次のメリットをもたらす。

- 「ドキュメントの陳腐化」が起こらず、AI エージェントやステークホルダーは Spec（と Spec が所在を示す contract のコード）を読めば常に最新仕様を把握できる
- Specレビュー段階で開発の方向性を確定でき、手戻りを最小化できる
- 実装のコードのレビューコストが大幅に低下する
- Spec と実装の乖離が構造的に発生せず、デグレを気にせず内部実装をいかようにもリファクタリングできる

### 1.3 AI エージェントとの協働

STDD は AI エージェント (Claude Code / OpenAI Codex 等) との協働を前提に設計されている。役割分担は次のとおり。

- 人間は「何を作るか (What)」を Spec に固定する。実装より先に決める「どう作るか」（データの形・API contract など）も、contract のコードとして固定する
- AI は残りの「どう作るか (How)」をテストと実装で実現する

AI は Spec を入力として、Test Strategy に沿ったテスト作成から実装まで行う。ただし、自然言語の仕様に意図をすべて書き切ることはできない。
書かれていない組み合わせや境界を AI が黙って決めないよう、組み合わせは判定表で書き、決まらない行は要確認として What を決める人に確かめる（→ 3.5）。
人間がレビューするのは Spec（自然言語の要件・判定表・contract のコード）であり、実装のコードはテストで確かめる。

### 1.4 各成果物の役割

3 つの成果物は、それぞれ次の役割を担い、相互に整合し続ける。

- Spec: ビジネス要件 / 技術仕様の SSoT。常に最新の「What / Why」を保持する。自然言語の文書と、文書が所在を示す contract のコードからなる
- テスト: 仕様の実行可能な証明。Spec の要求を機械的に検証できる形に落とす
- 実装: テストを通すための手段。テストが緑になることで仕様の充足を証明する

---

## 2. CORE: 常に Spec を起点とした一方向のウォーターフォール

STDD の中核は、Spec → テスト → 実装 という一方向の流れを崩さないことにある。矢印は決して遡行しない。

これにより、

- Spec と実装の乖離が構造的に発生しなくなる
- AI エージェントやステークホルダーは Spec だけ読めば最新仕様を把握できる

```mermaid
flowchart LR
    subgraph SSoT["Single Source of Truth (Spec)"]
        Req[REQUIREMENTS.md<br/>What & Why]
        WF[ワイヤーフレーム<br/>HTML / 画面の合意]
        Tech[TECH_DESIGN.md / TEST_PLAN.md<br/>How + Test Strategy]
        Req --> WF
        WF --> Tech
    end

    Tech --> Test[テスト<br/>E2E / Integration / Unit]
    Test --> Impl[実装]
```

---

## 3. Spec ドキュメントの構成

Spec は、用途による 2 種別（要件 spec / 技術 spec (tech_specs)）と、適用範囲による 2 階層（common / feature）で整理される。階層は 3.1、種別は 3.2〜3.3 で述べる。

### 3.1 Spec の 2 階層構造 (common / feature)

Spec は、プロジェクト全体を見る common 階層と、機能単位を見る feature 階層の 2 つに分かれる。テーブル定義や API 仕様のような横断的な要素は common に集約し、feature 側はそれを参照する。

| 階層    | ドキュメント                                                                                                                                            | 配置例                  |
| ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------- |
| common  | `REQUIREMENTS.md`（業務要件）/ `ARCHITECTURE.md`（システム概要）/ `TABLE_DEFINITION.md`（テーブル定義）/ `API_SPEC.md`（API 仕様）/ `DESIGN.md`（任意） | `docs/common/`          |
| feature | `REQUIREMENTS.md` / `TECH_DESIGN.md` / `TEST_PLAN.md`                                                                                                   | `docs/<app>/<feature>/` |

common 階層の役割は次のとおり。

- サービスの目的・アクター・アプリ構成 (REQUIREMENTS) を記述する
- システム概要として構成・スタック・連携・セキュリティ・インフラ (ARCHITECTURE) を記述する
- 複数の feature が前提とする横断的な文脈を一箇所に集約する SSoT として機能する

feature 階層の役割は次のとおり。

- 個々の機能の要件 (REQUIREMENTS)・技術設計 (TECH_DESIGN)・テスト戦略 (TEST_PLAN) を記述する

命名と配置の補足。

- 配置は `.stdd.config.yml` の `docs.layout.common_*` で設定する（任意。common 階層を使わないプロジェクトでは省略可）
- テンプレートは `.claude/skills/documenting-requirements/templates/`（`requirements-common.md`）と `.claude/skills/documenting-tech-specs/templates/`（`architecture-common.md` / `table-definition-common.md` / `api-spec-common.md` / `design-common.md`）を参照する

### 3.2 要件 spec (REQUIREMENTS.md)

「何を・なぜ作るか」をユーザー視点で記述する。解決する問題・対象ユーザー・ビジネス目標、Priority (P0 / P1 / P2) 付きのユースケース、UI / UX、成功基準など。

読者: ステークホルダー、PM、デザイナー、エンジニア

### 3.3 技術 spec (tech_specs)

「どう作るか」を技術視点で記述する設計書の総称。次のファイルで構成される。

- `ARCHITECTURE.md` — システム全体の構成・スタック・連携（common）
- `TECH_DESIGN.md` — 機能単位の技術設計：概要・設計判断・画面項目定義・ロジック設計・エラーハンドリング（feature）
- `TABLE_DEFINITION.md` — 全テーブル定義（common）
- `API_SPEC.md` — API contract（common）
- `TEST_PLAN.md` — テスト戦略：どのユースケースをどのテストレベルで担保するか（feature）
- `DESIGN.md` — デザイン標準（common・任意）

読者: エンジニア、AI エージェント、アーキテクト

### 3.4 設計書のラインナップ

feature の技術 spec の構成は `.stdd.config.yml` の `docs.lineup` で選ぶ。`single`（省略時）は上の `TECH_DESIGN.md` と `TEST_PLAN.md` の 2 本、
`layered`（新規導入の既定）はバックエンドの `API_DESIGN.md`・`API_TEST_DESIGN.md`、フロントエンドの `SCREEN_DESIGN.md`・`SCREEN_TEST_DESIGN.md`、
機能全体のテストの担保を持つ `TEST_DESIGN.md` に分ける。`layered` では API の応答の分岐ごとにレスポンスコードを付け、画面設計がすべてのコードを受ける。
文書の分担・行の ID・レスポンスコード体系・章名と列名の定義は [`spec-lineup.md`](spec-lineup.md) を参照。

### 3.5 SSoT の置き場所（自然言語とコード）

SSoT は「1 つの文書」ではなく「1 つの事実につき 1 か所」と読む。SSoT は自然言語の文書・判定表・スキーマ・型・デザインデータのいずれでもよい。
ほかの場所はそれを参照するか、そこから生成し、書き写さない。

**What と How**。事実を、それが決めることで 2 つに分ける。

- What（何を作るか）: 目的・業務ルール・利用者から見た結果・見た目
- How（どう作るか）: データの形・API の contract・計算の手順・内部構造

誰が What と How を決めるかはプロジェクトのメンバー構成で変わり、STDD は役割を定めない（プロダクトオーナー・依頼者・デザイナー・開発者などは例であり、1 人が兼ねることもある）。

**置き場所の選び方**。SSoT は、それを決める人とレビューする人が誤読せずに読める形に置く。

- What をコードや形式言語に置くと、決める人が誤読したまま承認し、誤った仕様が正しく実装される
- How を自然言語に置くと、厳密さが落ち、コードとの二重管理でずれる

What を決める人がコードを読めるプロジェクトでも、What は自然言語と判定表に置く。AI やあとから加わる人が、実装から意図を読み取らずに済むようにするためである。

| 事実の種類 | What / How | SSoT の置き場所 |
| --- | --- | --- |
| 目的・背景・スコープ・振る舞いの流れ | What | 自然言語（REQUIREMENTS） |
| 業務ルールの組み合わせ・境界 | What | 判定表（REQUIREMENTS の受入基準）。各行に受入基準の ID を振り、そのままテストにする |
| 計算の規則（丸め・按分など） | 不変条件は What、手順は How | 不変条件は自然言語、手順は contract のコードと性質ベースのテスト |
| データの形・API の contract | How | スキーマ・型・OpenAPI などの contract のコード。設計書には方針と SSoT の所在を書き、一覧はコードから生成する |
| 画面の見た目 | What | デザインデータ・ワイヤーフレーム |
| 実装の内部構造 | How | 実装のコードのみ（Spec に書かない） |

**contract のコード**。contract は API contract・contract-first・design by contract と同じ意味で使い、実装より先に決めて実装が満たすべき取り決め
（データの形・入出力・事前条件・事後条件・不変条件）を指す。それをコードで表したものが contract のコードである。

- contract のコードは Spec としてレビューし、変更は Spec の変更として扱う。STDD の「コードを読まなくてよい」は実装のコードにだけ当てはまる
- 宣言の既定はファイル内の注釈（`@stdd-contract`）。`.stdd.config.yml` の `traceability.contract` で glob による宣言に切り替えるか、併用できる
- 設計書は中身を書き写さず、`**SSoT**: <パス>` の行で所在を示す。コードから生成した文書は既定でコミットし、ずれを検査で検出する
- contract のコードにも ID を付け（`@stdd UC-<feature>-NN`）、ID チェーンに通す（→ 6.2）

**レビューの分担**。What を決める人は、自然言語の要件と判定表をレビューする。要件と contract のコードの一致（判定表の各行が contract とテストに落ちているか、
性質のコードが不変条件と一致しているか、要件に無い振る舞いを contract が決めていないか）は、コードを読める人と reviewer の agent が確かめる。
曖昧さが見つかれば、What を決める人に確かめて要件の側を直す。

**先にコードを書いてよい場合**。How は、contract のコードを先に書いて Spec としてレビューしてよい。振る舞いを確かめる試作も書いてよいが、
分かったことを判定表や要件に落としてレビューを通すまで、試作のコードは SSoT として扱わない。What を、要件や判定表を経ずにコードで決めてはいけない。
What が実装する人や AI によって黙って決まり、それを決めるべき人の読めない場所に埋まるからである。

形式検証（Lean など）の命題も contract のコードとして扱える。STDD 本体は形式検証を前提にせず、命題の生成や検証の実行の支援はプラグインで行う。

---

## 4. テスト戦略

STDD においては、テストは仕様の実行可能な証明であり、どのユースケースをどのテストレベルで担保するかを実装時ではなく Spec の段階で決める。REQUIREMENTS.md のユースケースに付けた Priority (P0 / P1 / P2) がテスト構成を決定し、その対応づけを TEST_PLAN.md に記録する。

### 4.1 テストレベル

| レベル      | 対象                                        | 目的                                   |
| ----------- | ------------------------------------------- | -------------------------------------- |
| E2E         | 機能 (feature) またはページ (page) 単位     | Critical Paths のみ                    |
| Integration | ページ以下のコンポーネント / モジュール統合 | エラーケース、コンポーネント間結合     |
| Unit        | 関数 / メソッド単体                         | 詳細ロジック、バリデーション、純粋関数 |

### 4.2 Priority と推奨テスト構成

| Priority | 定義                                                                                                 | 推奨テスト構成                                     |
| -------- | ---------------------------------------------------------------------------------------------------- | -------------------------------------------------- |
| P0       | Critical Path<br>ビジネス直結、頻度が非常に高い、複数システム統合、データ損失 / セキュリティに関わる | E2E 必須 + Integration + Unit                      |
| P1       | Important<br>重要だが Critical ではない、頻度が高い、エラーケースの大半                              | E2E 検討（複雑さ・コストで判断）+ Integration 必須 |
| P2       | Nice to Have<br>エッジケース、頻度が低い、UX 改善                                                    | E2E 不要 + Integration 検討 + Unit                 |

### 4.3 「E2E は P0 のみ」の原則

- E2E は実行コストもメンテナンスコストも高い
- すべてのユースケースを E2E で網羅すると、テストが壊れやすくなり、CI が長時間化する
- P0 のフローのみ E2E で守り、それ以外は Integration / Unit に役割を譲る

### 4.4 エラーケースもユースケースとして記述する

- エラーは「その他」ではなく、正規のユースケースとして REQUIREMENTS.md に書く
- こうすることで、エラー時の挙動（メッセージ・回復導線）が暗黙仕様にならず、テストにマッピングできる

---

## 5. 開発フロー

### 5.1 新機能開発

```mermaid
flowchart TD
    Start([新機能の着手])
    Req[REQUIREMENTS.md 作成<br/>ユースケース + Priority]
    WF[ワイヤーフレーム生成<br/>HTML / 低忠実度]
    StakeholderReview{ステークホルダー<br/>レビュー}
    Tech[TECH_DESIGN.md + TEST_PLAN.md 作成<br/>技術設計 + Test Strategy]
    ArchReview{アーキテクト<br/>レビュー}
    Plan[PLAN ドキュメント作成<br/>セッションスコープ合意]
    Red[テスト作成 — Red 状態]
    RedCheck{Red 確認<br/>テストが失敗するか}
    Green[実装 — テストを通す最小限のコード]
    GreenCheck{Green 確認<br/>テスト全件パス}
    Refactor["リファクタ<br/>必要に応じて"]
    CodeReview{PR 前レビュー<br/>ゲート 3 条件}
    PR[PR 作成]
    Merge([マージ])

    Start --> Req
    Req --> WF
    WF --> StakeholderReview
    StakeholderReview -- 修正必要 --> Req
    StakeholderReview -- 承認 --> Tech
    Tech --> ArchReview
    ArchReview -- 修正必要 --> Tech
    ArchReview -- 承認 --> Plan
    Plan --> Red
    Red --> RedCheck
    RedCheck -- PASS してしまう --> RedFix[テスト修正<br/>アサーション強化]
    RedFix --> RedCheck
    RedCheck -- FAIL を確認 --> Green
    Green --> GreenCheck
    GreenCheck -- FAIL --> Green
    GreenCheck -- PASS --> Refactor
    Refactor --> CodeReview
    CodeReview -- 修正 --> Green
    CodeReview -- 合格 --> PR
    PR --> Merge
```

ワイヤーフレーム生成は UI を持つ機能のみ。テスト作成は Unit → Integration → E2E の順で進める。

### 5.2 既存機能への追加 / 変更

変更であっても起点は Spec である (→ 2)。ただし作成済みの機能では、新規開発と同じ全工程を通すのではなく、
**変わる文書だけを、漏らさずに直す**。下の文書は上の文書に忠実に書かれているので、上の文書の 1 文が古いまま残ると、
すべての検査が通ったまま古い記述に従った実装になるためである。

- 入口は 2 つある。要件が変わった場合と、実装中に設計の欠陥が見つかった場合である。後者は、欠陥がどの文書に属するかを先に決める。
- 直す文書は人に列挙させず、`docs.lineup` と `docs.layout` から引いた文書間の依存関係で候補を出し、1 件ずつ直すか決める。
- 変わった決定は ID と変更前の語の両方で探し、同じ修正の文をすべての文書に当て、直し終えたら同じ検索で古い記述の残りが無いことを確かめる。
- レビューの強さは変更の重さで 3 段階から選ぶ（自動検査だけ・まとめて 1 回・文書ごと）。自動検査だけで通すのは、意味を変えない追随に限る。
- 件数・一覧・しきい値は正本の文書だけが持ち、ほかの文書は参照する（転記しない）。

手順は `revising-specs`、詳細は [`spec-revision.md`](spec-revision.md) を参照。

```mermaid
flowchart TD
    R([要件が変わった])
    E([実装中に設計の欠陥が見つかった])
    Owner{欠陥はどの文書に属するか}
    Kind[変更の種類を決める]
    Targets[依存関係から直す文書の候補を出す<br/>ID と変更前の語で探す]
    Strength[レビューの強さを選ぶ<br/>自動検査だけ / まとめて 1 回 / 文書ごと]
    Fix[依存の順に文書を直す<br/>同じ修正の文をすべてに当てる]
    Residual{同じ検索で<br/>古い記述が 0 件か}
    Red[テスト作成 / 更新 — Red 状態]
    Green[実装 — Green 状態]
    Verify[検証<br/>テスト全件パス]
    PreReview{PR 前レビュー<br/>ゲート 3 条件}
    PR[PR 作成]
    Merge([マージ])

    R --> Kind
    E --> Owner
    Owner -- 要件の誤り --> Kind
    Owner -- 設計書・テスト設計の誤り --> Targets
    Owner -- 実装だけの誤り --> Red
    Kind --> Targets
    Targets --> Strength
    Strength --> Fix
    Fix --> Residual
    Residual -- 残っている --> Fix
    Residual -- 0 件 --> Red
    Red --> Green
    Green --> Verify
    Verify --> PreReview
    PreReview -- 修正 --> Green
    PreReview -- 合格 --> PR
    PR --> Merge
```

### 5.2.1 変更が壊しうるものを確かめる

既存のコードを変えるときは、ID の逆引き（→ 6.3）で Spec 側の影響を確かめたうえで、差分の外で壊れうるもの
（ライブラリの実装、実行のタイミング、データの形）を調べる。変更の安全性が依存している事実を 1〜2 個に絞り、
説明を書くだけでなく、実際にコードを動かして確かめる。確かめたスクリプトは、可能ならテストとして残す
（`assessing-change-impact`）。

### 5.2.2 PR 前レビュー

レビューは PR を作る前に回す。差分から担当を決めて並列に起動し、指摘ごとに発生条件・頻度・影響・影響先を書かせ、
処置（`fix` 直す・`file` 起票・`may-defer` 見送り可）はスクリプトが表から決め、処置が `fix`の指摘が 0 件になったら進む。重大度は使わない。テストとコードの `fix`の指摘は、実行で確かめたもの（確信の段階 4 以上）だけを数える。
止める場所は PR を作る直前の 1 か所で、確かめる条件は 3 つ（レビューされている・直すべき指摘が残っていない・
指摘が記録から漏れていない）に絞る。テストと機械検査は CI に任せる（`reviewing-changes`）。詳細は
[`review-process.md`](review-process.md) を参照。

### 5.3 Red-Green-Refactor サイクル (1 タスク単位)

```mermaid
flowchart LR
    Spec[Spec の該当ユースケース] --> Write[テストを書く]
    Write --> Run1{テスト実行}
    Run1 -- FAIL を確認 --> Impl[実装を書く]
    Run1 -- PASS してしまう --> Fix[テスト修正<br/>アサーション強化]
    Fix --> Run1
    Impl --> Run2{テスト実行}
    Run2 -- FAIL --> Impl
    Run2 -- PASS --> Refactor[リファクタ]
    Refactor --> Run3{テスト実行}
    Run3 -- FAIL --> Refactor
    Run3 -- PASS --> Done([完了])
```

- テストが Red にならず PASS してしまう場合は、テストが実装の振る舞いを観察できていない。アサーションを強化してから実装に進む
- リファクタ後も必ずテストを再実行し、Green を維持する

### 5.4 セッション分割と PLAN ドキュメント

Spec が「常に最新の仕様」を保持するのに対し、PLAN は「1 セッション分の作業計画」を保持する。大きな機能を複数セッションに分割して進めるときに使う。

- 1 つの REQUIREMENTS.md / TECH_DESIGN.md に対して、PLAN は複数発行される
- Priority 順 (P0 → P1 → P2) でセッションを切ると、最重要部分が早期に動く
- 各 PLAN セッション中に Spec の修正が必要になったら、即座に Spec 側を更新する (PLAN だけ独走させない)

配置パスは `.stdd.config.yml` の `docs.layout.plan` で設定する。デフォルト例は `docs/<app>/<feature_path>/plans/<yyyy-mm-dd>.md`。PLAN を作らない体系では `docs.layout.plan` を書かない（任意項目）。そのときは PLAN の作成を飛ばし、TEST_PLAN.md のテスト戦略から直接実装に入る。

---

## 6. トレーサビリティ（ID による Spec⇄テスト⇄実装の担保）

STDD は Spec → テスト → 実装の一方向フロー（→ 2）で整合性を保つが、「どの要件が・どの設計で実現され・どこでテストされ・どこに実装されたか」を**機械的に**辿れなければ、抜け漏れ（テストの無い要件、要件に紐づかないテスト等）は人手のレビューに頼るしかない。ユースケース**名の一致**でリンクする方式はリネームで静かに切れる。

そこで STDD は、追跡単位に**安定 ID** を振り、その ID を技術設計・テスト・実装へ貫通させることで、対応関係と抜け漏れを機械判定できるようにする。

### 6.1 ID 体系

安定な追跡単位は **ユースケース**（REQUIREMENTS ↔ TEST_PLAN を 1:1 で追う単位）。ID は名前と分離し、リネームしても不変に保つ。

| 種別 | ID 形式 | 例 | 由来 |
| --- | --- | --- | --- |
| ユースケース | `UC-<feature>-NN` | `UC-applies-01` | REQUIREMENTS §2.1 の各ユースケース |
| その他処理フロー | `FL-<feature>-NN` | `FL-applies-01` | TECH_DESIGN §4.2 のその他処理フロー |
| 受入基準（任意粒度） | `AC-<feature>-NN-k` | `AC-applies-01-2` | 既定は UC 粒度。AC 粒度の追跡は任意 |

**ID は見出しの名前には含めない**（見出しは日本語の説明テキストのみ）。ユースケースの ID は見出し直下の `**ID**:` 行に Priority と併記し、その他処理フローの ID はフロー見出し直下の `**ID**:` 行に置く。

### 6.2 トレーサビリティ・チェーン（ID の貫通）

1. **REQUIREMENTS §2.1** — 各ユースケース見出しの直下に ID を書く: `**ID**: UC-applies-01 ／ **Priority**: P0`
2. **TECH_DESIGN §1.1** 対応ユースケース表に **要件ID 列**を持たせる（設計リンク）。§4.2 の各フローに `**ID**: FL-...` を付与
   - **contract のコード**（→ 3.5）— 実装と同じ注釈 `@stdd UC-applies-01` を付ける。監査は contract のコードを実装と分けて「contract」の層として数え、変更を Spec の変更として報告する
3. **TEST_PLAN §1 / §2** の表に **対象ID 列**（UC / FL）を持たせる（テスト計画リンク）
4. **テストコード** — タイトルに ID を含める（**必須**）: `describe('[UC-applies-01] ...')`。フレームワーク非依存で grep 可・テストレポートにも表示される。`stdd init` の雛形は、テスト名の先頭に置いた ID だけを数える（[`id-chain.md`](id-chain.md) §5）
5. **実装** — 任意で注釈コメント `@stdd UC-applies-01` を付し、実装位置を特定できるようにする

```mermaid
flowchart LR
    REQ["REQUIREMENTS §2.1<br/>**ID**: UC-applies-01"]
    TD["TECH_DESIGN §1.1/§4<br/>要件ID: UC-applies-01"]
    TP["TEST_PLAN §1<br/>対象ID: UC-applies-01"]
    TEST["テスト<br/>describe('[UC-applies-01] …')"]
    IMPL["実装<br/>// @stdd UC-applies-01"]
    REQ --> TD --> TP --> TEST --> IMPL
    IMPL -. "逆引き（影響範囲）" .-> REQ
```

### 6.3 双方向トレース

ID は全レイヤで共有されるため、監査は中核データ構造として**双方向インデックス** `ID → { requirements, design, tests[], impl[] }` を構築し、そこから 2 方向の検知を導く。

- **順方向（抜け漏れ検知）** — 要件起点で設計・テスト・実装が揃っているかを検査する。検知する抜け漏れ:
  - 設計漏れ: REQUIREMENTS の UC が TECH_DESIGN §1.1 で参照されていない
  - テスト計画漏れ: UC / FL が TEST_PLAN に無い
  - テスト実装漏れ: TEST_PLAN で計画（✅）なのに、その ID を持つテストが存在しない
  - 実装未注釈 / 実装漏れ: UC に `@stdd` 注釈がどこにも無い（注釈は任意なので既定は警告。`require_impl_annotation: true` で抜け漏れに昇格）
  - 孤児テスト / 孤児注釈: 実在しない ID を参照するテスト・注釈
  - ID 重複 / 形式不正
- **逆方向（影響範囲精査）** — **テスト / 実装起点**の改修に対し、変更ファイルが持つ ID を抽出して、その ID にぶら下がる全リンク先（対応要件・技術設計箇所・同じ ID を共有する他テスト / 他実装）を列挙する。「このテスト改修は `UC-applies-01` に紐づき、その要件は REQUIREMENTS §2.1 / TECH_DESIGN §4.1 で規定され、他に N 個のテスト・M 個の実装が同じ ID を共有する」と機械的に提示できる。

### 6.4 spec-first 原則との補完関係

STDD は「テスト・実装の改修も必ず Spec 起点で行う」ことをルール（`rules/stdd-spec-first.md`）とフック（`spec-first-check.sh`）で促してきた。ID 逆引きはこれを**機械的に補完**する。

- 従来のフックは「その変更で Spec を触ったか」を促すだけだった。
- ID 逆引きにより、テスト / 実装の改修が**どの要件 ID に紐づくか**まで辿れる。
- どの要件 ID にも解決しないテスト / 実装変更は **追跡不能変更**として検知され、spec-first 逸脱（Spec を起点にしていない改修）の機械的な裏付けになる。

### 6.5 監査と強制レベル

トレーサビリティ監査は **`verifying-consistency` スキル**（対話的・順方向 + 逆方向）と、その共通スキャナである **`hooks/trace-audit.sh`**（bash スクリプト。pre-push / CI から呼べる。設計書の表の突合だけは `jq` が要る）で実行する。挙動は `.stdd.config.yml` の `traceability` で設定する。

- `traceability.enabled` — トレーサビリティ監査の有効化
- `traceability.enforce` — `off` / `warn`（既定・レポートのみ）/ `block`（抜け漏れで pre-push・CI を失敗させる）
- `traceability.patterns` — テストタグ・実装注釈の正規表現（プロジェクトのテストフレームワークに合わせて調整可能）
- `traceability.scan` — テスト / 実装のスキャン対象 glob

`enforce` は spec-first フックの `workflow.enforce_spec_first` と同じ流儀で、導入初期は `warn`、成熟後に `block` へ引き上げる運用を推奨する。

### 6.6 設計書の表どうしの突合

`docs.lineup: layered` の構成では、`trace-audit.sh` が ID の追跡に加えて設計書の表どうしを突き合わせる。API 設計のレスポンスコードを
画面設計のレスポンス処理とテスト設計が受けているか、要件の受入基準が統括テスト設計で 1 つずつ担保されているかなどを確かめる。
検査の一覧と、検査では見つけられないこと（意味の一致など）は [`id-chain.md`](id-chain.md) にある。

---

## 7. ベストプラクティス

- 仕様レビューを最優先する。実装前に Spec を凍結し、後工程の手戻りを最小化する
- セッション開始時にスコープを確認する。大きな機能は複数の PLAN に分割する
- 要件・テスト・実装に ID を貫通させ、抜け漏れと影響範囲を機械的に検知できる状態を保つ（→ 6）
- 件数・一覧・しきい値は正本の文書だけに書き、ほかの文書は参照する。作成済みの機能の改修では、直す文書を依存関係から決めて漏らさない（→ 5.2）
- 開発プロセス自体の課題を作業のたびに集め、定期的に効果を測って改善する（→ 8）
- 局面に応じて適用の強さを選ぶ。速さが必要なときはユーザーが明示して緊急モードを使い、あとで通常の工程で見直す（→ 9）
- 規律を足すときは、それを確かめる自動化（フック・検査スクリプト・skill の手順）を一緒に用意する（→ 10）
- 書く作業はメインのセッションが skill を使って行い、subagent はレビュー・長い出力の隔離・並行作業・道具の制限に限って使う（→ 12）
- 並行して作業するときは、1 つのセッションにつき 1 つの作業ツリーを使い、着手前にほかの作業ツリーや作成中の PR との重なりを確かめる。共有している作業ツリーでは、変更を退避・破棄するコマンド（`git stash` など）を使わない（→ [`parallel-work.md`](parallel-work.md)）
- 判断が要る作業は性能の高いモデルで行い、検索・要約などの機械的な作業は軽いモデルの subagent に任せる（→ 11）

---

## 8. フィードバックの収集と改善のループ

Spec・テスト・実装の一貫性を保つ仕組みも、使ううちに足りない指示や繰り返す手戻りが見えてくる。STDD は、
作業単位（1 PR）ごとにプロセス上の課題を GitHub issue として起票し（`recording-dev-feedback`）、PR ごとに
工程テレメトリ（規模・所要時間・レビューの回数・棚卸しの結果）を PR コメントとして投稿する（`create-pr`）。
これらを定期的に集計し、前回の改善が効いたかを判定してから次の改善を決める（`measuring-dev-process`）。

起票よりも反映のほうがボトルネックになるため、起票の上限と見送りの規則を一緒に置く。詳細は
[`feedback-loop.md`](feedback-loop.md) を参照。

---

## 9. 作業モードと適用限界

STDD は既定で品質を優先しており、そのぶん開発の速度は落ちる。障害対応のように速さを優先すべき場面のために、
**緊急モード**を用意する。緊急モードはユーザーが着手時に明示したときだけ入り（AI が自分の判断で切り替えることはしない）、
reviewer によるレビュー・品質ゲートの合格を必須にしない。Spec → テスト → 実装の順序は守り、
PR 本文に緊急モードで作ったことを明記する（`choosing-work-mode`）。

あわせて、要件が頻繁に変わる段階やゼロから作る段階のように、STDD をそのまま当てると負担が大きい局面と、その判断の目安を
書く。詳細は [`work-modes-and-limits.md`](work-modes-and-limits.md) を参照。

---

## 10. 規律の自動化

文章で書いた規律は、agent や工程が増えるほど守られにくくなる。STDD では、規約や skill に規律を足すときに、それを確かめる
手段を同時に検討する。手段はフック・検査スクリプト・skill の確認手順・文章のみ、の順に検討し、文章だけにとどめる
規律には理由を残す。操作を止める検査は数を絞り、既定は警告にして、誤検知が無いことを確かめてから止める設定に上げる。

エージェントが繰り返す間違いは、指示を足すのではなく、構造・型・lint・テスト・文書の順にできるだけ上の段で塞ぐ
（`correcting-repeated-mistakes`）。あわせて、reviewer の書き込みの制限・作業ツリーの突合・全件テストの抑止のフックを用意する。詳細は
[`discipline-automation.md`](discipline-automation.md) を参照。

---

## 11. subagent と skill のモデルの使い分け

要件・技術設計の作成、コードの編集、レビューのように判断が要る作業は性能の高いモデルで行い、広い範囲の検索やログの要約の
ような機械的な作業は軽いモデルの subagent に任せる。STDD が配る agent は役割ごとに既定のモデルを決め、判断が中心の
reviewer と qa-engineer は `opus` にする。メインの会話の既定も `opus` にする。agent ごとのモデルは `.stdd.config.yml` の `models` で上書きできる（Claude Code 向けのみ）。詳細は
[`model-selection.md`](model-selection.md) を参照。

---

## 12. skill と agent の使い分け

作業は、既定ではメインのセッションが skill を使って行う。要件・技術設計・PLAN・テスト・実装を書く作業は、ユーザーとの
やりとりと前の成果物に依存して順に進むので、subagent に分けない。subagent にするのは、書いた経緯を見ていない目での
レビュー・長い出力の隔離・独立した作業の並行・道具の制限の 4 つの場面に限る。STDD が配る agent は reviewer 4 つと
`qa-engineer` で、どれもレビューされる作業ツリーを書き換えない。`test-reviewer`・`code-reviewer` は自分の作業ツリーで再現を実行し、処置が `fix`に当たりうる指摘に再現のコマンドと出力を付ける。レビューは観点ごと・文書ごとに既定で並列に起動し、agent teams が使えるなら
既定でそれを使う。ファイルが重ならない機能の開発のような、レビュー以外の並行は条件を満たすときに行う。詳細は [`skill-and-agent.md`](skill-and-agent.md) を参照。

---

## 13. 関連ドキュメント

- `guide-for-existing-project.md` — 既存プロジェクトへの STDD 導入手順（遡行ブートストラップ → 順行運用）
- `guide-for-new-project.md` — 新規プロジェクトの STDD 立ち上げ手順（最初から順行）
- `feedback-loop.md` — フィードバックの収集と改善のループ（課題の起票・工程テレメトリ・定期の効果測定）
- `work-modes-and-limits.md` — 作業モードと適用限界（緊急モード・STDD が向かない局面と判断の目安）
- `discipline-automation.md` — 規律の自動化（規律を足すときの方針・フックの一覧と限界）
- `parallel-work.md` — 並行作業の規律（1 セッション 1 作業ツリー・重なりの検出・共有作業ツリーで使わないコマンド）
- `model-selection.md` — subagent と skill のモデルの使い分け（作業の性質ごとのモデル・agent ごとの既定・設定での上書き）
- `review-process.md` — PR 前レビュー（担当の起動・指摘の 4 項目と処置・`fix` の指摘の実行での確認・台帳とラウンド・PR 作成前のゲート）
- `skill-and-agent.md` — skill と agent の使い分け（subagent にする場面・並行にする条件・STDD の構成・agent を足すときの基準）
- `id-chain.md` — ID チェーンの突合（要件・設計・テスト設計・レスポンスコードを ID でつなぐ検査の一覧と、検査で見つけられないこと）
- `spec-lineup.md` — 設計書のラインナップと章立て（single / layered の構成・文書の分担・行の ID・レスポンスコード体系・章名と列名）
- `spec-revision.md` — 仕様変更への追随（改修の 2 つの入口・依存関係から直す文書を決める・レビューの強さ・変更の伝播・転記せず参照する）
- `.claude/skills/documenting-requirements/templates/` — 要件テンプレ（feature: `requirements.md`、common: `requirements-common.md`）
- `.claude/skills/documenting-tech-specs/templates/` — 技術 spec テンプレ（feature: `tech-design.md` / `test-plan.md`、layered: `api-design.md` / `screen-design.md` / `api-test-design.md` / `screen-test-design.md` / `test-design.md`、common: `architecture-common.md` / `table-definition-common.md` / `api-spec-common.md` / `design-common.md`）
- `.claude/skills/documenting-plans/templates/plan.md` — 実装計画テンプレ
- `../schema/.stdd.config.schema.json` — プロジェクト設定の JSON Schema
