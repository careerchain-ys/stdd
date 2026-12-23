# subagent と skill のモデルの使い分け

STDD 方法論（[`stdd-methodology.md`](stdd-methodology.md)）の一章。作業の性質に合ったモデルを使い分け、判断の質を保ったまま、
機械的な作業にかかる時間と使用量を減らすための考え方と設定を定める。

**この章は Claude Code 向けの生成物だけが対象である。** Codex 向けの生成物（`.codex/agents/*.toml`）にはモデルを出力しない。
Claude Code のモデルの別名は Codex のモデル ID ではないため、Codex ではセッションの既定のモデルをそのまま使う。

## 1. 原則

| 作業の性質 | 例 | 使うモデル |
| --- | --- | --- |
| 判断が要る作業 | 要件・技術設計の作成、コードの編集、テストの作成、レビュー、指摘の採否 | 性能の高いモデル（既定 `opus`） |
| 手順が決まっている作業 | 決まった手順の実行と結果の報告で、判断を伴わないもの | 速度と性能の釣り合うモデル（`sonnet`。既定で使う agent は無い） |
| 機械的な作業 | 広い範囲のファイル検索、ログやテスト結果の要約、テレメトリの集計結果の整理 | 軽いモデルの subagent（既定 `haiku`） |

- **判断が中心の agent は、既定でモデルを下げない。** 特に reviewer を軽いモデルに下げると、見落としが増えるおそれがある。
- **agent のモデルはメインの会話のモデルに連動させない。** メインのモデルはオーケストレーターの判断のために選ぶもので、
  作業の大半のトークンを使う agent の費用と品質まで、その選択に引きずられないようにする。
- メインの会話のモデルも、既定は `opus` にする。Spec・テスト・実装を書くのはメインのセッションなので、ここを決めないと
  書く側の品質だけが利用者ごとの設定に左右される（§2）。
- **機械的な作業は、結論だけを受け取る形で subagent に任せる。** 任せた subagent の出力は要約であり、判断の根拠にするときは
  元のファイルやログを確かめる。
- **任せる作業に判断を混ぜない。** 「検索して、問題があれば直す」のように判断を含む依頼は、検索の部分だけを任せ、
  直すかどうかは任せた側で決める。

## 2. 既定のモデル

STDD が配る agent（`packages/core/agents/*.md`）の既定は次のとおり。要件・技術設計・PLAN・テスト・実装を書く作業は
メインのセッションが skill で行うので（[`skill-and-agent.md`](skill-and-agent.md)）、そのモデルはメインの会話のモデルになる。
メインの会話の既定は、配布する `.claude/settings.json` の `model` で `opus` にする。

`opus` が指すモデルは Opus 5.6 である（2026-12 時点）。Claude Code は v2.1.354 以降を使う。それより前の版では Opus 5.6 が
使えないことがある。この章の使いどころと §3.1 の effort の目安は、Opus 5.6 を前提に書いている。

| agent | 既定 | 理由 |
| --- | --- | --- |
| requirements-reviewer | `opus` | 見落としが後の工程すべての手戻りになる |
| tech-specs-reviewer | `opus` | 同上 |
| test-reviewer | `opus` | 形だけのテストの検出は、テストとコードの意味の理解を要する |
| code-reviewer | `opus` | PR の前の最後の判断。影響の大きい変更では、モデルより先に effort を上げる（§3.1） |
| qa-engineer | `opus` | テストの失敗の原因、Spec との整合、動作確認の結果を判断して報告する。判断が中心なので既定では下げない |

- `inherit`（メインの会話と同じモデル）を既定にしないのは、メインを `fable` にすると全 agent の費用が上がり、メインを `haiku` に
  すると reviewer まで下がるためである。
- frontmatter の `model` は環境変数 `CLAUDE_CODE_SUBAGENT_MODEL` より優先されるので、環境変数で subagent の既定を軽いモデルに
  していても、上の既定は変わらない（`CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1` を設定したときを除く）。
- `settings.json` の `model` はセッションを始めるときの選択で、強制ではない。`/model`・`claude --model`・環境変数
  `ANTHROPIC_MODEL` が優先される。`stdd init` は、導入先の `settings.json` に `model` が既にあれば書き換えない。
- 既定で `sonnet`・`haiku`・`fable` を使う agent は無い。`sonnet` は速度を優先したい agent を下げる先、`haiku` は機械的な作業の subagent、
  `fable` は効果を確かめてから上書きで上げる先である。

### 2.1 別名ごとの使いどころ

各モデルの性能・速度・料金は変わるので、選ぶ前に公式の一覧（https://platform.claude.com/docs/ja/models/overview ）を確かめる。
STDD での使いどころの目安は次のとおり。

| 別名 | 公式の位置付け | STDD での使いどころ |
| --- | --- | --- |
| `opus` | 多くの用途で最初に選ぶモデル。機能の開発・不具合の修正、測れる目標のある難しい問題、図面や画面の画像を読む作業に向く | メインの会話と、判断が中心の agent の既定 |
| `fable` | 多数の agent の取りまとめや、数日にわたる無人の作業に向く。`opus` より高価 | 既定にはしない。1 つの機能の開発やレビューでは使わず、大きな規模の並行作業のメインのモデルとして選ぶ。agent を上げるのは、effort を上げても見落としが続くときだけにする |
| `sonnet` | 速度と性能の釣り合いが最もよい。短い応答を何度も往復する作業に向く | 既定には使わない。コマンドの往復が多い qa-engineer など、速度を優先したい agent を上書きで下げる先 |
| `haiku` | 最も速く安い。分類・抽出・振り分けのような大量の処理向け | `models.mechanical` の既定。検索・抽出・要約に限る。入力が長いと料金の単価が上がるので、任せる範囲を絞って渡す |
| `inherit` | メインの会話と同じモデル | 既定には使わない。メインに合わせて動かしたい agent だけ上書きで使う |

- reviewer（requirements-reviewer・tech-specs-reviewer・test-reviewer・code-reviewer）は、`sonnet` 以下に下げない。
  見落としはその場では表に出ず、後の工程の手戻りとして現れるので、所要時間や使用量の比較だけでは損得を判断しにくい。
- qa-engineer を `sonnet` に下げたときは、§5 の方法で見落としが増えていないかを前後で比べる。

## 3. 設定での上書き

`.stdd.config.yml` の `models` で上書きできる。値はモデルの**別名**（`inherit` / `opus` / `sonnet` / `haiku` / `fable`）だけを書き、
モデルの ID（`claude-` で始まる名前）は書かない。ID は新しいモデルが出るたびに古くなるためである。

```yaml
models:
  agents:            # agent ごとのモデル。書かなかった agent は §2 の既定のまま
    qa-engineer: sonnet
  mechanical: haiku  # 機械的な作業を subagent に任せるときのモデル（既定 haiku）。inherit ならメインのモデル
```

- `models.agents` は、`stdd init` を実行したときに Claude 向けの agent の定義（`.claude/agents/<name>.md`）の `model` の行へ反映される。
  設定を変えたら `stdd init` を実行し直す。利用者が編集した agent の定義は、ほかの配布物と同じく上書きしない。
- Codex 向けの生成物は、この設定では変わらない。
- `models.mechanical` は、skill の手順で機械的な作業を subagent に任せるときに、その subagent に渡すモデルである
  （Claude Code の Agent ツールの `model` 引数）。`inherit` のときは `model` を渡さない。

### 3.1 推論の強さ（effort）

agent がどれだけ深く考えて作業するかは、指示の文言ではなく effort で決める。`models.effort` に agent ごとの段階
（`low` / `medium` / `high` / `xhigh` / `max`）を書くと、`stdd init` が Claude 向けの agent の定義に `effort` の行を書く。

```yaml
models:
  agents:
    code-reviewer: opus
  effort:            # agent ごとの effort。書かなかった agent には effort の行を書かない
    code-reviewer: high
```

- **既定では effort を書かない。** 書かない agent は、メインの会話と同じモデルならセッションの effort で、
  違うモデルならセッションの effort は引き継がない。
- セッションの effort は、モデルの既定（Opus 5.6 は `medium`）から始める。すぐに確かめられる小さな作業は `low` も試す。
- 段階の名前が同じでも、モデルの世代が違えば深さは同じではない。以前のモデルで選んだ段階は引き継がず、
  既定に戻してから、同じ作業で時間と使用量を比べて選び直す。
- 固定の思考予算（環境変数 `MAX_THINKING_TOKENS`）は設定しない。Opus 5.6 は考える量を自分で調整し、固定の予算は
  適用されないので、書いてあると効いていると誤解する。
- **reviewer の出力が浅い、見落としが続くと感じたら、指示を足す前に effort を上げる。** 「必ず」「注意して」のような
  強調の言葉は効き方が較正されておらず、使用量だけを増やしやすい（`docs/config-driven-authoring.md` §11）。
  effort を上げても変わらないときに、モデルを上げるか（§2.1）、指示を見直す。
- 上げたら §5 の方法で前後を比べる。使用量が増えて見落としが減らなければ戻す。
- 環境変数 `CLAUDE_CODE_EFFORT_LEVEL` は agent の定義の `effort` より優先される。導入先で一律に固定したいときはそちらを使う。
- モデルが対応していない段階は、対応している範囲の最も高い段階に下がる。
- Codex 向けの生成物には effort を出力しない（モデルと組で決めるもので、モデルを出力しないため）。

## 4. skill の手順での任せ方

- 広い範囲のファイル検索や、コードの所在の調査は、Claude Code の組み込みの検索用 subagent（Explore）で足りるならそれを使う。
  Explore は既定でメインの会話のモデルで動くので（メインが `fable` のときは `opus` になる環境がある）、軽いモデルで動かすなら Agent ツールの `model` 引数に `models.mechanical` を渡す。
- ログ・テスト結果・収集スクリプトの出力が長いときは、`models.mechanical` のモデルの subagent に要約させ、メインには結論と
  該当箇所だけを戻す。
- 数字の集計は、subagent にも任せず、スクリプトで行う（例: `measuring-dev-process` の `collect.sh`）。

## 5. 効果の測り方

モデルの使い分けを変えたら、変更の前後を比べる。所要時間とレビューの回数は工程テレメトリ
（[`feedback-loop.md`](feedback-loop.md)）で、使用量はエージェントの利用状況の表示や請求の画面で見る。
所要時間と使用量が減っても、レビューで見逃した欠陥や手戻りが増えていれば戻す。比較は `measuring-dev-process` で行い、
変更は改善施策として登録簿に残す。

`opus` のような別名は、新しいモデルが出ると指す先が変わる。指す先が変わったときも同じ方法で比べ、effort の段階（§3.1）と
skill・agent の指示の量（`docs/config-driven-authoring.md` §11）を見直す。

モデルの使いどころと effort の目安は
[Getting the most out of Opus 5.6](https://claude.dev/blog/getting-the-most-out-of-opus-5-6/) と、公式の
[モデルの設定](https://code.claude.com/docs/en/model-config)による。

## 6. 対象外

- Codex 向けのモデルと effort の対応表。
- skill（`SKILL.md`）の frontmatter の effort。skill はメインのセッションの手順であり、強さはセッションの effort に従う。
