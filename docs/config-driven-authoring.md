# 設定駆動オーサリング規約（config-driven authoring）

stdd の skill / agent / hook は、下流プロジェクト固有の値（アプリのパス、ビルド/テストコマンド、PR ターゲットブランチ等）を**ハードコードしてはならない**。これらは利用者プロジェクトのルートにある `.stdd.config.yml` に宣言され、各 skill / agent / hook が**実行時に読み取って**使用する。

本ドキュメントは、その記述方法（オーサリング規約）を定める。markdown（skill / agent）と bash（hook）でアプローチが異なる。

---

## 1. 原則

- **唯一の真実源は `.stdd.config.yml`**。スキーマは [`packages/core/schema/.stdd.config.schema.json`](../packages/core/schema/.stdd.config.schema.json)。
- skill / agent（markdown, AI が読む）は「`.stdd.config.yml` を読み、該当キーの値を使う」と**指示文として**記述する。具体コマンドや固有パスを断定的に書かない。
- hook（bash, 決定的に実行）は `.stdd.config.yml` を**実行時にパース**して値を使う（`yq` があれば利用、無ければ軽量フォールバック）。
- 例示が必要な場合は、特定プロジェクト固有名（`user_app` / `admin_app` / `npx tsc --noEmit` / `develop` 等）ではなく、**中立なプレースホルダ**（`<app.path>` / `<commands.test>` 等）か、汎用例（`web` / `apps/web`）を使う。

---

## 2. ハードコード → config キー 対応表

| ハードコード値（禁止） | 読み取る config キー | 備考 |
| --- | --- | --- |
| `user_app` / `admin_app`（アプリのパス） | `apps[].path` | 複数アプリは `apps[]` をループ |
| `user_app` / `admin_app`（アプリの識別子） | `apps[].id` | レポート見出し等 |
| `npx tsc --noEmit` | `commands.typecheck` | |
| `npm test` / `npm test --no-cache` 等 | `commands.test` | |
| `npm run build` | `commands.build` | |
| `npm run lint` | `commands.lint` | 任意 |
| `develop`（PR/push ターゲット） | `project.primary_branch` | |
| `claude/`（作成ブランチの接頭辞） | `workflow.branch_prefix` | 既定 `claude/` |
| `docs/user_app/<feature>/REQUIREMENTS.md` 等 | `docs.layout.requirements` 等 | パステンプレートは `docs.layout.*` を使う |

---

## 3. markdown（skill / agent）の記述パターン

### 3.1 コマンド実行

**Before（禁止）:**
```bash
cd user_app && npm test --no-cache
cd admin_app && npm test --no-cache
```

**After（推奨）:**
> `.stdd.config.yml` の `apps[]` を読み、各アプリについて `apps[].path` ディレクトリで `commands.test` を実行する。
>
> ```bash
> # 例（実際の値は .stdd.config.yml に従う）
> cd <apps[].path> && <commands.test>
> ```

ポイント:
- 「`.stdd.config.yml` を読んで」という**指示**を明示する。
- コードブロックを残す場合は `<apps[].path>` / `<commands.test>` のような**プレースホルダ**にし、固有値を書かない。
- 「全アプリについて繰り返す」ことを明記する（単一アプリ構成では 1 回で済む）。

### 3.2 型チェック / ビルド

**Before:** `npx tsc --noEmit` / `npm run build`
**After:** 「`commands.typecheck` を実行」「`commands.build` を実行（定義されている場合）」

### 3.3 アプリ別レポート見出し

**Before:**
```
- **user_app**: ✅ XX passed / ❌ XX failed
- **admin_app**: ✅ XX passed / ❌ XX failed
```

**After:**
> `.stdd.config.yml` の各 `apps[]` について、`apps[].id` を見出しに結果を列挙する。
>
> ```
> - **<apps[].id>**: ✅ XX passed / ❌ XX failed   # apps[] の数だけ繰り返す
> ```

### 3.4 PR / push ターゲットブランチ

**Before:** 「`develop` に対して PR を作成」
**After:** 「`project.primary_branch`（`.stdd.config.yml`）に対して PR を作成」

### 3.5 ドキュメントパス

**Before:** `docs/admin_app/login/REQUIREMENTS.md`
**After:** `docs.layout.requirements`（`.stdd.config.yml`）のパステンプレートに `app` と `feature_path` を適用したパス。例示する場合は中立な `docs/<app.id>/<feature_path>/REQUIREMENTS.md` を使う。

---

## 4. bash（hook）の記述パターン

hook は決定的に実行されるため、`.stdd.config.yml` を実行時にパースする。`yq` には複数の非互換実装（mikefarah 版 / python-yq 版）が存在し可搬性に欠けるため、**外部依存を持たない純 bash（awk）パーサ**で必要キー（`apps[].path` / `commands.test` / `commands.build` / `project.primary_branch`）を抽出する。

設計指針:
- config または必須キー（`commands.test`）が無い場合は、push を**ブロックせず**警告してスキップする（hook が利用者環境を壊さない）。
- アプリは `apps[]` をループし、変更があったアプリだけ検査する。`path: "."`（単一アプリ）は常に対象。

実装例は [`.claude/hooks/pre-push-check.sh`](../.claude/hooks/pre-push-check.sh) を参照。

---

## 5. 例外（ハードコードを許容するもの）

- `.claude/` という**ディレクトリ名**（Claude Code 固有、設定値ではない）
- stdd 自身のリポジトリ構造を説明する記述（`packages/core/` 等）
- スキーマやドキュメント中の**例として明示された**値（「Example: ...」と注記されたもの）

---

## 6. 検証

変数化の完了は次で確認する:

```bash
# 下流固有のハードコードが残っていないこと（例示・ディレクトリ名を除く）
grep -rn "user_app\|admin_app" .claude/ plugins/
grep -rn "npx tsc --noEmit" .claude/ plugins/
grep -rn "origin/develop" .claude/ plugins/
```

---

## 7. 文字数の上限と総量の基準値

skill / agent / rule の定義は、エージェントが読み込むたびにトークンを使う。文章は読みやすさを理由に育ちやすく、
読み込む量の増加はレビューでは見えにくい。そこで定義の文字数を検査で確かめる。

### 7.1 数える対象

読み込まれる時機が違うので、種別ごとに数える（文字数は Unicode のコードポイント）。

| 種別 | 対象 | 読み込まれる時機 |
| --- | --- | --- |
| `skill` | `packages/core/skills/<name>/SKILL.md` 全体 | skill の起動時 |
| `skill-metadata` | SKILL.md の `description` + `when_to_use` | 全セッションで常に |
| `agent` | `packages/core/agents/<name>.md` 全体（共通の部品を差し込んだ後。§10） | agent の起動時（システムプロンプトに載る） |
| `agent-description` | agent の `description` | 全セッションで常に |
| `rule` | `packages/core/rules/*.md` | 全セッションで常に |
| `all` | skills / agents / rules 配下の `.md` の合計（`references/`・`templates/` を含む。英語版の `.en.md` は、導入先に置かれるのが日英の片方だけなので除く） | — |

### 7.2 ルール

- **1 本あたりの上限**: 種別ごとの上限（`scripts/harness-size-baseline.json` の `limits`）を超える定義を新しく作らない。
  いま上限を超えている定義は `over_limit` に在庫として載せ、その値までは許す。在庫の値は増やさない。
- **総量の基準値**: 種別ごとの合計（`totals`）を基準値より増やす変更は、検査で不合格になる。
  本数を増やす育ち方は 1 本あたりの上限では捉えられないので、総量でも見る。
  増やすと決めたら `node scripts/check-harness-size.mjs --accept-growth` で台帳を更新し、**理由を PR の本文に書く**。
- **減らしたら締め直す**: 総量が減ったとき・在庫が上限内に戻ったときは、`--update-baseline` で台帳を締め直す。
  このオプションは減らす方向にしか書かない。
- 上限は英語の文章の文字数で決めている（同じ内容で日本語の約 2 倍になる。トークンの数は同じ比では増えない）。
- 上限は文章の質を測らない。上限に収めるために規範を削らない。

### 7.3 減らし方

- **判定をスクリプトに移す**: 条件の判定や手順の分岐を文章で説明するより、スクリプトにして skill から呼ぶほうが確実に減る。
  skill の文章は手順書にする。
- **毎回は読まない節を `references/` に分ける**: skill の起動時には SKILL.md だけが読まれる。
  条件に当たったときだけ読む節は `references/` に分け、SKILL.md から参照する。
  毎回読む節を分けても、読み込む回数が増えるだけで減らない。
- **経緯を規範から外す**: 「なぜそう決めたか」の経緯は、規範の文から外して設計メモや PR に残す。

### 7.4 検証

```bash
npm run check:harness-size
node --test test/harness-size.test.mjs
```

---

## 8. 転記せず参照する

件数・一覧・しきい値・手順は、正本の 1 か所だけが持つ。skill・agent・rule の定義もこの規律に従う
（Spec の文書での規律は [`packages/core/docs/spec-revision.md`](../packages/core/docs/spec-revision.md) §6）。

- **ほかの skill の手順を書き写さない。** 手順はその skill と節を名前で参照する。書き写すと、正本の手順が変わったときに食い違う。
- **件数・一覧・しきい値を書き写さない。** 文字数の上限は `scripts/harness-size-baseline.json`、設定の既定値は JSON Schema が持つ。
  定義の本文には値ではなく、値を持つファイルとキーを書く。
- **ほかの定義の作成状況や数を断定しない。** 「reviewer は 4 本」「この skill はまだ無い」のような文は、定義が増減するたびに偽になる。
  いまの状況が必要なら、一覧を出すコマンドやファイルを参照する。
- 導入先に配られない文書（`packages/core/docs/` など）を参照する skill は、要点だけを skill に書き、正本の場所を添える。
  このときの要点は手順の要約であり、件数や一覧は含めない。

### 8.1 検証

```bash
# skill・agent・rule・方法論の文書に、件数の句と状態の語が同じ文にある形が無いこと
bash packages/core/skills/documenting-requirements/scripts/state-claims.sh packages/core/skills packages/core/agents packages/core/rules packages/core/docs
```

`bash test/state-claims.test.sh` が同じ確認を行う。

---

## 9. 検査スクリプトの作法

検査スクリプト（フック・`scripts/` の検査・`trace-audit.sh` など）は、誤って合格を出すと誰も気づかない。
不合格を出す誤りは利用者がすぐ気づくが、合格を出す誤りは、壊れたまま信頼され続ける。次の作法はこれを防ぐためにある。

### 9.1 ルール

- **メッセージと内部の値は英語で書く。** 出力を読むのは主に AI で、ユーザーには AI が会話の言語で伝える。
  GitHub に残す文（issue・コメント）だけは `project.language` の言語で書く。人や AI が書いた文を読むときの見出しや目印は、
  日英の両方を受け付ける。言語を切り替えたあとも、以前の記録を数え落とさないためである。
- **走査の対象が 0 件のときに合格としない。** 対象が見つからないのは、パスや名前の設定の誤りであることが多い。
  対象が 0 件であることを表示し（`0 target documents` など）、合格の表示（`no gaps` など）を出さない。前提の道具（`jq` など）が無くて実施できないときも、
  `not performed` と表示して合格と区別する。
- **読めなかったものを黙って飛ばさない。** 期待した章・列・行が見つからないときは「読めない」として報告する。
  列名を 1 つ変えただけで検査が空振りし、合格になるのを防ぐ。
- **対象の一覧をスクリプトに直接書かない。** ファイル名・章名・列名・ID の接頭辞は、設定（`.stdd.config.yml`）か
  構造定義（`doc-structure.json` など）から読む。既定値を持つときは、その正本（ガイドやテンプレート）と一致することをテストで確かめる。
- **総数を別の方法で数えて突き合わせる。** 読み取った件数が、別の数え方（見出しの数・表の数）と合うかを確かめる。
  たとえば、操作の見出しの数とレスポンスコードの表の数が一致しなければ、どちらかを読み落としている。
  報告には対象の件数を併記し、読んだ量が分かるようにする。
- **判定を関数に分け、振る舞いのテストを持つ。** テスト（`test/` 配下）には、不合格にすべき例（1 か所だけ壊した例）と、
  通さなければならない例（誤検知しやすい正しい書き方）の両方を持たせる。整合した例が合格することも確かめる。
- **環境の差で結果を変えない。** macOS の bash 3.2 と BSD の awk・sed でも、Linux の GNU の道具でも同じ結果になるように書く
  （連想配列・`sed -i`・awk の拡張機能を使わない）。

### 9.2 検証

```bash
bash test/trace-audit.test.sh
bash test/trace-tables.test.sh
```

---

## 10. 共通の規律を部品にする

複数の agent に共通する規律（reviewer の姿勢、報告の書式、編集の範囲など）は、agent ごとに書き写さず、部品として 1 か所に置く。
書き写すと、1 本だけ直し忘れたときに agent の間で規律が食い違い、その食い違いはレビューでは見つけにくい。
部品は `npm run build:adapters` が生成のときに差し込むので、Claude の `.claude/agents/` と Codex の `.codex/agents/` の両方に同じ本文が届く。

### 10.1 書き方

- 部品は `packages/core/agents/_shared/<id>.md` に置く。id は英小文字・数字・ハイフンで、部品の内容を表す名前にする。
- agent の本文で、部品を入れたい位置に次の 1 行だけを置く。行頭から書き、前後に空白や文字を置かない。

  ```
  <!-- shared: report-format -->
  ```

- 生成物では、この行が部品の本文に置き換わる。部品は見出しや箇条を含んでよい。箇条の途中に置けば、部品の箇条がそのまま続く。
- `_shared/` の下のファイルは agent として扱わず、導入先にも配らない。

### 10.2 部品にするもの・しないもの

- **2 本以上の agent で同じ文面になるものを部品にする。** agent の役割に合わせた具体例（コードの例・テストの例）は、
  部品の後に agent ごとの箇条として書く。
- **文面が 1 本でも違うなら、まず違いが意図したものかを確かめる。** 意図しない違いは揃えてから部品にする。
  意図した違いなら、その agent は部品を使わず自分の本文を持つ。
- **起動のたびに読まれる量を増やさない。** 部品は agent の起動時にすべて読まれる。短い言い方で足りていた agent に長い部品を差し込むと、
  その agent を起動するたびに差分のぶんを読む。文字数は差し込んだ後の本文で数える（§7）。

### 10.3 生成が失敗する場合

部品の参照が壊れているときは、生成も検査（`npm run check:adapters`）も失敗し、生成物を書かない。

| 状態 | 失敗させる理由 |
| --- | --- |
| 無い部品を参照している | 綴り違いを通すと、その agent から規律が黙って消える |
| 差し込みの行の形が正しくない（空白の過不足・大文字・コロン落ち・`_` 区切りなど） | 通すとただの HTML コメントとして生成物に残り、規律が黙って消える |
| 部品の中に差し込みの行がある | 入れ子は解決しないので、差し込みの行がそのまま配られる |
| 部品が空、ファイル名が `<id>.md` の形でない | 規律を書いたつもりで何も届かない |
| どの agent からも使われない部品がある | 読まれない規律が残り、次の書き手が有効だと思って編集する |
| agent の定義が 1 本も見つからない | 置き場の取り違えを合格にしない（§9） |

通常の HTML コメントは書いてよい。ただし、`<!--` と `shared` を同じ行に含む行は差し込みの書き損じとみなすので、
agent と部品の本文では差し込みの書き方を説明しない（説明はこの節に置く）。

部品を変えると、それを使う agent の生成物がすべて変わる。`npm run check:adapters` は部品を差し込んだ結果で一致を判定するので、
部品だけを直して再生成し忘れた変更も検出する。

### 10.4 検証

```bash
npm run check:adapters
node --test test/shared-parts.test.mjs
```

`test/shared-parts.test.mjs` は、壊れた参照の不合格の例と通す例に加え、配る agent の正本に部品へ寄せていない書き写し
（2 行以上続く同じ文面、または長い 1 行の同じ文面）が無いことを確かめる。

---

## 11. 強調の言葉を使わず、規則には条件と理由を書く

skill・agent・rule（`packages/core/{skills,agents,rules}` と `plugins/`）と `AGENTS.md` には、「必ず」「絶対に」「厳守」「最重要」「**重要**」や
IMPORTANT・MUST・NEVER、make sure to・absolutely のような強調の言葉を書かない。

- **強調の言葉は効き方が較正されていない。** 以前のモデルは強調が無いと手を抜くことがあったが、現在のモデルは強調を
  過剰に受け取り、不要な確認を足して使用量を増やしやすい。作業の深さは agent の effort で決める
  （[`model-selection.md`](../packages/core/docs/model-selection.md) §3.1）。
- **規則は平叙で書き、適用の条件と理由を添える。** 「〜する（〜のため）」の形にする。理由が分かれば、規則が当てはまらない
  場面でモデルが正しく外せる。理由を書けない規則は、まだ要るのかを確かめ、要らなければ消す。
- **境界を守る規則は残す。** Spec → テスト → 実装の順序、reviewer の書き込みの禁止、ユーザーの承認を待つ節目のように、
  破られると取り返しのつかない規則は消さない。強さは言葉ではなく、フックや検査に移す（`discipline-automation.md` §2.1）。
- **手順を決めるのは、順序や網羅が結果を左右するときだけにする。** それ以外は、目的・理由・完了の条件を渡し、やり方は任せる。
- **確認の儀式を書かない。** 「もう一度見直す」「念のため再確認する」のような指示は、完成物を完了の条件で確かめる工程
  （reviewer・ゲート・テスト）に置き換える。
- 語そのものに触れるときは「」・"" かコード（`）で囲む。EARS の `[ALWAYS]` は数えない。検査は囲んだ中を数えない。

この考え方は [Unhobbling agent harnesses](https://claude.dev/blog/unhobbling-agent-harnesses/) による。
モデルの世代が変わると、適切な指示の量も変わる。規則を足すときだけでなく、モデルを切り替えたときにも見直す。

モデルを切り替えたときに見直すもの（Opus 5.6 への切り替えでの観点。
[Getting the most out of Opus 5.6](https://claude.dev/blog/getting-the-most-out-of-opus-5-6/) による）:

- 確認を促す指示。Opus 5.6 は自分から多く確かめるので、促す指示より、どこで終えるかを書く
  （`rules/stdd-spec-first.md`「How much to verify」）。
- 文章を極端に縮めさせる古い指示。報告が読みにくくなる。Claude Code の `/doctor prompt-audit` で古い指示を探せる。
- 以前のモデルに合わせた設定値（effort の段階、固定の思考予算）。[`model-selection.md`](../packages/core/docs/model-selection.md) §3.1 に従う。

### 11.1 検証

```bash
node --test test/harness-wording.test.mjs
```

## 12. テンプレートは日英の 2 版を対で持つ

導入先は `project.language` でテンプレートの言語を選ぶ。片方だけを直すと、言語によって違う規則で文書が作られる。

- skill の `templates/` と `examples/` の下のファイルは、日本語版 `<名前>.<拡張子>` を原文とし、英語版 `<名前>.en.<拡張子>` を並べる。
  `stdd init` は選ばれた言語の版だけを、接尾辞の無い名前で置く。
- 日本語版を変えたら、同じ変更を英語版にも入れる。見出しの番号・表の列数・ID の並びは両版で同じにする。
- 本文から別のテンプレートを指すときは、英語版の中でも接尾辞の無い名前で書く（導入先では接尾辞が外れるため）。
- Spec の章名・列名・行の見出しは `doc-structure.json` の `en` の名前に合わせる。

### 12.1 検証

```bash
node --test test/template-languages.test.mjs
node --test test/doc-structure.test.mjs
```

検査は構造・ID・訳し残しを見る。文の意味が一致しているかは見ないので、レビューで確かめる。

## 13. 原文の言語

会話はユーザーが話しかけた言語、成果物（Spec・PLAN・PR・issue・計測の報告）は `project.language` で書く。英語で指示しても、
日本語のプロジェクトの Spec を日本語に保つためである。STDD 自身の原文の言語は次のとおり。

| 対象 | 原文 | 理由 |
| --- | --- | --- |
| skill・agent・rule・`AGENTS.md` | 英語 1 本 | 読むのは AI で、2 言語を保つと規則が食い違う |
| skill の `when_to_use` | 英語。日本語の起動の語を併記する | 日本語の依頼でも同じように起動させる |
| フックと同梱スクリプト（コメント・メッセージ・内部の値） | 英語 1 本 | §9 |
| テンプレート・例・設定の雛形 | 日英の 2 版 | §12 |
| 人向けドキュメント | 日本語が原文、英語が翻訳版 | §14 |
| `stdd init` の表示とエラー | 日英の 2 版（`packages/stdd/src/messages.ts`） | 人が直接読むので、導入に使う言語に合わせる |
| `docs/` とこのリポジトリのテスト・道具 | 日本語 | 配布しない |

- skill の出力の例は英語で書く。日本語のプロジェクトでは、常時読み込まれる rule「Language」に従って AI が訳す。
  スクリプトが探す見出しと目印は、日英の両方を書く。
- 日本語の文書を検索する語の一覧は、` ```text ja ` の囲みに置き、英語の一覧を別の囲みに並べる。
- 用語は [`glossary.md`](glossary.md) に合わせる。ほかの文書から名前で参照される見出しを変えたら、用語集と参照元も直す。

### 13.1 検証

```bash
node --test test/harness-language.test.mjs
node --test test/output-language.test.mjs
```

## 14. 人向けドキュメントの英語版を原文に追随させる

- 日本語版が原文である。先に日本語版を直し、同じ変更を英語版に入れる。
- 英語版は `<名前>.en.md` に置く。README だけは、GitHub と npm が `README.md` を表示するので、`README.md` を英語、`README.ja.md` を日本語にする。
- 対象は `packages/core/docs/`、`packages/core/README.md`、`SECURITY.md`、ルートと `packages/stdd` の README。文書を足したら英語版も足す。
- 英語版の 1 行目に原文のハッシュを記録する。英語版を直したら記録し直す。直さずに記録だけを更新しない（ずれを見つけられなくなるため）。
- 英語版からのリンクは、英語版がある文書なら英語版を指す。

### 14.1 検証

```bash
npm run check:doc-translations
node --test test/doc-translations.test.mjs
```
