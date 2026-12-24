// STDD adapters generator.
// SSoT は packages/core/{skills,agents,hooks,rules}（エージェント非依存の中立コンテンツ）。
// 本スクリプトは core を各エージェントのネイティブ配置へ「投影（生成）」する。
// 生成物はコミットする（案 X）。編集は core 側で行い、生成物を直接編集しない。
//
// 生成するビュー:
//   Claude: repo-root .claude/{skills,agents,hooks,rules}（.claude/settings.json は authored 据え置き）
//   Codex : repo-root .agents/skills（同一 SKILL.md 標準）, .codex/agents/*.toml（MD→TOML 変換）
//           ※ .codex/hooks.json / config.toml(MCP) / AGENTS.md 注入は後続増分（2c/2d）で追加
//
// 使い方:
//   node scripts/build-adapters.mjs           生成物を core から再生成する
//   node scripts/build-adapters.mjs --check    生成物が core と一致するか検査（CI 用・不一致で exit 1）
//   node scripts/build-adapters.mjs --root <dir>  対象のリポジトリを指定する（テスト用）
//
// agent の定義は、共通の部品（packages/core/agents/_shared/<id>.md）を差し込んでから生成する
// （scripts/lib/shared-parts.mjs。規約は docs/config-driven-authoring.md §10）。部品の参照が壊れていれば
// 生成も検査も失敗する。部品そのものは生成物に出さない。
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

import { SHARED_DIR, expandAll } from "./lib/shared-parts.mjs";

const scriptDir = path.dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const CHECK = args.includes("--check");
const rootIndex = args.indexOf("--root");
if (rootIndex !== -1 && (args[rootIndex + 1] === undefined || args[rootIndex + 1].startsWith("--"))) {
  console.error("[build-adapters] 失敗: --root にディレクトリを指定してください");
  process.exit(1);
}
const repoRoot = rootIndex === -1 ? path.resolve(scriptDir, "..") : path.resolve(args[rootIndex + 1]);
const coreRoot = path.join(repoRoot, "packages", "core");

// ---- agent の部品の解決 ----------------------------------------------------

let agentsCache = null;

/** agent の定義（packages/core/agents/*.md）に部品を差し込んだ結果。参照が壊れていれば例外にする。 */
async function expandedAgents() {
  if (agentsCache) return agentsCache;
  const agentsSrc = path.join(coreRoot, "agents");
  const agents = [];
  for (const rel of await listFilesRel(agentsSrc)) {
    if (rel.startsWith(`${SHARED_DIR}/`) || !rel.endsWith(".md")) continue;
    agents.push({ rel, text: await fs.readFile(path.join(agentsSrc, rel), "utf8") });
  }
  const partEntries = [];
  for (const rel of await listFilesRel(path.join(agentsSrc, SHARED_DIR))) {
    partEntries.push({ name: rel, text: await fs.readFile(path.join(agentsSrc, SHARED_DIR, rel), "utf8") });
  }
  const result = expandAll(agents, partEntries);
  if (result.errors.length > 0) {
    throw new Error(
      `agent の部品を解決できません（${result.errors.length} 件。docs/config-driven-authoring.md §10）\n` +
        result.errors.map((e) => `  - ${e}`).join("\n"),
    );
  }
  agentsCache = result;
  return result;
}

// ---- ビュー定義 ------------------------------------------------------------
// outputs: 生成物 1 ファイル分 { abs, content(Buffer), mode }
// managedDirs: 生成物が占有するディレクトリ（orphan 掃除の対象）

async function planClaudeView() {
  const outputs = [];
  const managedDirs = [];
  for (const d of ["skills", "agents", "hooks", "rules"]) {
    const src = path.join(coreRoot, d);
    const dst = path.join(repoRoot, ".claude", d);
    managedDirs.push(dst);
    for (const rel of await listFilesRel(src)) {
      if (d === "agents" && rel.startsWith(`${SHARED_DIR}/`)) continue;
      const s = path.join(src, rel);
      let content = await fs.readFile(s);
      if (d === "agents" && rel.endsWith(".md")) {
        assertModelAlias(content.toString("utf8"), rel);
        content = Buffer.from((await expandedAgents()).expanded.get(rel));
      }
      outputs.push({ abs: path.join(dst, rel), content, mode: await modeOf(s) });
    }
  }
  return { outputs, managedDirs };
}

/**
 * agent の model は Claude Code の別名だけを許す（packages/core/docs/model-selection.md）。
 * モデルの ID は新しいモデルが出るたびに古くなるため書かない。導入先の上書き（models.agents）も同じ値の集合。
 */
const MODEL_ALIASES = ["inherit", "opus", "sonnet", "haiku", "fable"];
/** agent の effort に書ける段階（任意。model-selection.md §3）。Codex の生成物には出さない。 */
const EFFORT_LEVELS = ["low", "medium", "high", "xhigh", "max"];

function assertModelAlias(md, rel) {
  const { data } = parseFrontmatter(md);
  if (data.model === undefined) throw new Error(`agent frontmatter に model がありません（packages/core/docs/model-selection.md §2）: ${rel}`);
  if (!MODEL_ALIASES.includes(data.model.trim())) {
    throw new Error(`agent の model はモデルの別名（${MODEL_ALIASES.join(" / ")}）で書く: ${rel}: ${data.model}`);
  }
  if (data.effort !== undefined && !EFFORT_LEVELS.includes(data.effort.trim())) {
    throw new Error(`agent の effort は段階（${EFFORT_LEVELS.join(" / ")}）で書く: ${rel}: ${data.effort}`);
  }
}

async function planCodexView() {
  const outputs = [];
  const managedDirs = [];

  // 2a: skills は同一 SKILL.md 標準 → .agents/skills へそのままコピー
  const skillsSrc = path.join(coreRoot, "skills");
  const skillsDst = path.join(repoRoot, ".agents", "skills");
  managedDirs.push(skillsDst);
  for (const rel of await listFilesRel(skillsSrc)) {
    const s = path.join(skillsSrc, rel);
    outputs.push({ abs: path.join(skillsDst, rel), content: await fs.readFile(s), mode: await modeOf(s) });
  }

  // 2b: agents は MD(frontmatter+body) → Codex subagent TOML へ変換
  const agentsSrc = path.join(coreRoot, "agents");
  const agentsDst = path.join(repoRoot, ".codex", "agents");
  managedDirs.push(agentsDst);
  const { expanded } = await expandedAgents();
  for (const rel of await listFilesRel(agentsSrc)) {
    if (rel.startsWith(`${SHARED_DIR}/`) || !rel.endsWith(".md")) continue;
    const md = expanded.get(rel);
    const toml = agentMdToToml(md, rel);
    outputs.push({ abs: path.join(agentsDst, rel.replace(/\.md$/, ".toml")), content: Buffer.from(toml), mode: 0o644 });
  }

  // 2d: MCP → .codex/config.toml [mcp_servers.*]（Claude の .mcp.json と同一定義から）
  const mcpJson = JSON.parse(await fs.readFile(path.join(repoRoot, "templates", "minimal", ".mcp.json"), "utf8"));
  outputs.push({
    abs: path.join(repoRoot, ".codex", "config.toml"),
    content: Buffer.from(mcpJsonToCodexToml(mcpJson)),
    mode: 0o644,
  });

  // 2c: hooks → .codex/hooks/<script>（スクリプト実体）+ .codex/hooks.json（配線）。
  // spec-first-check.sh（PreToolUse）は Claude/Codex 共通（出力形状は同一、入力は apply_patch も解釈）。
  // work-mode-prompt.sh（UserPromptSubmit）は入力の prompt を読み、標準出力を文脈として返す（両者で同じ contract）。
  const hooksDst = path.join(repoRoot, ".codex", "hooks");
  managedDirs.push(hooksDst);
  for (const name of CODEX_HOOK_SCRIPTS) {
    const hookSrc = path.join(coreRoot, "hooks", name);
    outputs.push({
      abs: path.join(hooksDst, name),
      content: await fs.readFile(hookSrc),
      mode: await modeOf(hookSrc),
    });
  }
  outputs.push({
    abs: path.join(repoRoot, ".codex", "hooks.json"),
    content: Buffer.from(codexHooksJson()),
    mode: 0o644,
  });

  return { outputs, managedDirs };
}

/** Codex 側に置く hook スクリプト（packages/core/hooks 配下）。pre-push-check.sh は Claude 専用のため含めない。 */
const CODEX_HOOK_SCRIPTS = [
  "spec-first-check.sh",
  "work-mode-prompt.sh",
  "agent-scope-guard.sh",
  "worktree-lock-guard.sh",
  "test-scope-guard.sh",
  "review-gate.sh",
  // フックとしては配線しない。CI の検査（setting-up-ci の ci-check.sh）が呼ぶ
  "trace-audit.sh",
];

/** Codex の hooks.json の 1 コマンド分。 */
function codexHookCommand(script, timeout) {
  return { type: "command", command: `bash "$(git rev-parse --show-toplevel)/.codex/hooks/${script}"`, timeout };
}

/** Codex の hooks.json（Claude settings.json とほぼ同一構造）。PreToolUse の matcher は編集系ツールとシェル。UserPromptSubmit は matcher を使わない。 */
function codexHooksJson() {
  const obj = {
    description:
      "STDD hooks（spec-first の促し・緊急モードの申し出の記録・subagent の範囲と作業先の確認・全件テストの抑止・PR 作成前のレビューのゲート。packages/core から生成・直接編集しない）",
    hooks: {
      PreToolUse: [
        {
          matcher: "apply_patch|Edit|Write",
          hooks: [
            codexHookCommand("spec-first-check.sh", 30),
            codexHookCommand("agent-scope-guard.sh", 10),
            codexHookCommand("worktree-lock-guard.sh", 10),
          ],
        },
        {
          matcher: "Bash",
          hooks: [
            codexHookCommand("agent-scope-guard.sh", 10),
            codexHookCommand("worktree-lock-guard.sh", 10),
            codexHookCommand("test-scope-guard.sh", 10),
            codexHookCommand("review-gate.sh", 30),
          ],
        },
      ],
      UserPromptSubmit: [
        {
          hooks: [
            {
              type: "command",
              command: 'bash "$(git rev-parse --show-toplevel)/.codex/hooks/work-mode-prompt.sh"',
              timeout: 10,
            },
          ],
        },
      ],
    },
  };
  return JSON.stringify(obj, null, 2) + "\n";
}

/** Claude の .mcp.json（{mcpServers:{name:{command,args,env,url}}}）を Codex config.toml の [mcp_servers.*] へ。 */
function mcpJsonToCodexToml(mcpJson) {
  const lines = ["# 生成物: templates/minimal/.mcp.json から build-adapters が生成。直接編集しない（編集は元定義へ）。", ""];
  for (const [name, cfg] of Object.entries(mcpJson.mcpServers ?? {})) {
    lines.push(`[mcp_servers.${name}]`);
    if (cfg.command) lines.push(`command = "${escapeTomlBasic(cfg.command)}"`);
    if (Array.isArray(cfg.args)) lines.push(`args = [${cfg.args.map((a) => `"${escapeTomlBasic(a)}"`).join(", ")}]`);
    if (cfg.url) lines.push(`url = "${escapeTomlBasic(cfg.url)}"`);
    if (cfg.env && typeof cfg.env === "object") {
      lines.push(`[mcp_servers.${name}.env]`);
      for (const [k, v] of Object.entries(cfg.env)) lines.push(`${k} = "${escapeTomlBasic(String(v))}"`);
    }
    lines.push("");
  }
  return lines.join("\n");
}

// ---- MD → Codex subagent TOML ----------------------------------------------

/** Claude の書込み系ツール。1 つでも含めば workspace-write、無ければ read-only。 */
const WRITE_TOOLS = new Set(["Edit", "Write", "MultiEdit", "NotebookEdit", "Bash"]);

function agentMdToToml(md, rel) {
  const { data, body } = parseFrontmatter(md);
  const name = data.name;
  if (!name) throw new Error(`agent frontmatter に name がありません: ${rel}`);
  const tools = (data.tools ?? "").split(",").map((t) => t.trim()).filter(Boolean);

  // tools → sandbox_mode（§2.1）。Claude の per-tool allowlist を OS 強制の sandbox に写す。
  const sandbox = tools.some((t) => WRITE_TOOLS.has(t)) ? "workspace-write" : "read-only";
  // mcp__<server>__* → mcp_servers
  const mcpServers = [...new Set(tools.map((t) => (t.match(/^mcp__([a-z0-9_-]+)/i) || [])[1]).filter(Boolean))];

  // developer_instructions は body（本文＝system prompt）。TOML リテラル複数行で無加工に埋める。
  const instr = body.replace(/^\n+/, "");
  if (instr.includes("'''")) throw new Error(`body に ''' を含むため TOML リテラル化できません: ${rel}`);

  const lines = [
    "# 生成物: packages/core/agents/" + rel + " から build-adapters が生成。直接編集しない（編集は core へ）。",
    `name = "${escapeTomlBasic(name)}"`,
    `description = "${escapeTomlBasic((data.description ?? "").trim())}"`,
    `sandbox_mode = "${sandbox}"`,
  ];
  if (mcpServers.length > 0) lines.push(`mcp_servers = [${mcpServers.map((s) => `"${s}"`).join(", ")}]`);
  // model は Claude 固有名（opus 等）で Codex のモデル ID ではないため意図的に出力しない（session 既定を継承）。
  // effort もモデルと組で決めるものなので、同じ理由で出力しない。
  lines.push("developer_instructions = '''", instr.replace(/\n$/, ""), "'''", "");
  return lines.join("\n");
}

function escapeTomlBasic(s) {
  return s.replace(/\\/g, "\\\\").replace(/"/g, '\\"');
}

/** 先頭 frontmatter を { data, body } に分解。value は単一行前提の軽量パーサ。 */
function parseFrontmatter(md) {
  if (!md.startsWith("---\n")) return { data: {}, body: md };
  const end = md.indexOf("\n---", 3);
  if (end === -1) return { data: {}, body: md };
  const block = md.slice(4, end);
  const data = {};
  for (const line of block.split("\n")) {
    const m = line.match(/^([A-Za-z0-9_-]+):\s?(.*)$/);
    if (m) data[m[1]] = m[2];
  }
  return { data, body: md.slice(end + 4) };
}

// ---- 共通 fs ヘルパ --------------------------------------------------------

async function listFilesRel(dir, base = dir) {
  let entries;
  try {
    entries = await fs.readdir(dir, { withFileTypes: true });
  } catch (err) {
    if (err && err.code === "ENOENT") return [];
    throw err;
  }
  const out = [];
  for (const entry of entries) {
    const abs = path.join(dir, entry.name);
    if (entry.isDirectory()) out.push(...(await listFilesRel(abs, base)));
    else out.push(path.relative(base, abs).split(path.sep).join("/"));
  }
  return out;
}

async function readIfExists(p) {
  try {
    return await fs.readFile(p);
  } catch (err) {
    if (err && err.code === "ENOENT") return null;
    throw err;
  }
}

async function modeOf(p) {
  return (await fs.stat(p)).mode & 0o777;
}

async function safeMode(p) {
  try {
    return await modeOf(p);
  } catch {
    return -1;
  }
}

// ---- 適用 / 検査 -----------------------------------------------------------

async function run() {
  const plans = [await planClaudeView(), await planCodexView()];
  const outputs = plans.flatMap((p) => p.outputs);
  const managedDirs = plans.flatMap((p) => p.managedDirs);
  const wanted = new Set(outputs.map((o) => o.abs));
  const drift = [];

  for (const o of outputs) {
    const cur = await readIfExists(o.abs);
    const same = cur !== null && cur.equals(o.content) && (await safeMode(o.abs)) === o.mode;
    if (!same) {
      drift.push(`${cur === null ? "create" : "update"} ${rel(o.abs)}`);
      if (!CHECK) {
        await fs.mkdir(path.dirname(o.abs), { recursive: true });
        await fs.writeFile(o.abs, o.content);
        await fs.chmod(o.abs, o.mode);
      }
    }
  }

  // orphan: 管理ディレクトリ配下で今回生成しないファイル
  for (const dir of managedDirs) {
    for (const f of await listFilesRel(dir)) {
      const abs = path.join(dir, f);
      if (wanted.has(abs)) continue;
      drift.push(`remove ${rel(abs)}`);
      if (!CHECK) await fs.rm(abs, { force: true });
    }
  }
  return drift;
}

function rel(abs) {
  return path.relative(repoRoot, abs).split(path.sep).join("/");
}

async function main() {
  const drift = await run();
  if (CHECK) {
    if (drift.length > 0) {
      console.error(
        `[build-adapters] ドリフト検出: 生成物が packages/core と一致しません（${drift.length} 件）。` +
          `\n編集は packages/core 側で行い 'npm run build:adapters' を実行してください。\n` +
          drift.map((d) => `  - ${d}`).join("\n"),
      );
      process.exit(1);
    }
    console.log(`[build-adapters] OK: 生成物は packages/core と一致しています（${partsSummary()}）。`);
    return;
  }
  console.log(
    drift.length === 0
      ? `[build-adapters] 変更なし（生成物は最新。${partsSummary()}）。`
      : `[build-adapters] 再生成しました（${drift.length} 件更新。${partsSummary()}）。`,
  );
}

/** 読んだ量を報告に併記する（docs/config-driven-authoring.md §9）。 */
function partsSummary() {
  const s = agentsCache?.stats;
  return s ? `agent ${s.agents} 本・部品 ${s.parts} 個・差し込み ${s.insertions} か所` : "agent 未読";
}

main().catch((err) => {
  console.error(`[build-adapters] 失敗: ${err.message}`);
  process.exit(1);
});
