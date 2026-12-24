#!/usr/bin/env node

import { fileURLToPath } from "node:url";
import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import {
  install,
  InstallError,
  type FileAction,
  type MergeSummary,
  type AgentTarget,
} from "./install.js";

const packageRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const assetsRoot = path.join(packageRoot, "assets");
const VERSION = readVersion();

interface InitFlags {
  force: boolean;
  yes: boolean;
  name: string | undefined;
  agents: AgentTarget[];
  exclude: string[];
  include: string[];
  language: string | undefined;
}

function readVersion(): string {
  try {
    const raw = fs.readFileSync(path.join(packageRoot, "package.json"), "utf8");
    return (JSON.parse(raw).version as string) ?? "0.0.0";
  } catch {
    return "0.0.0";
  }
}

function printHelp(): void {
  console.log(`
  stdd v${VERSION}  STDD (Spec and Test Driven Development) インストーラ

  使い方:
    npx @careerchain/stdd init [options]    現在のディレクトリに STDD を導入する（新規・既存どちらも可）

  options:
    --agent <claude|codex|both>  導入するエージェントビュー（既定: both）
    --name <name>   .stdd.config.yml の project.name（既定: ディレクトリ名）
    --lang <ja|en>  テンプレートと成果物の言語（既定: 既存の設定の project.language、無ければ ja）
    --force         tailoring 済み（編集された）STDD ファイルも最新へ上書きする
    --exclude <kind>:<name>  skill / agent / hook を導入しない（記録して、再実行でも復活させない）
    --include <kind>:<name>  除外の記録から外して導入し直す（kind は skill / agent / hook）
    --yes, -y       対話プロンプトをスキップし既定値で進める
    --help, -h      このヘルプを表示
    --version, -v   バージョンを表示

  導入後の流れ:
    1. claude または codex を起動
    2. 「STDD を導入して」と伝える
       → 新規 / 既存を自動判定し、適切なスキルが起動します
`);
}

function parseAgents(value: string | undefined): AgentTarget[] {
  switch ((value ?? "both").toLowerCase()) {
    case "claude":
      return ["claude"];
    case "codex":
      return ["codex"];
    case "both":
    case "all":
      return ["claude", "codex"];
    default:
      console.warn(`  注意: 未知の --agent 値 "${value}"。both として扱います。`);
      return ["claude", "codex"];
  }
}

function parseInitFlags(args: string[]): InitFlags {
  const flags: InitFlags = {
    force: false,
    yes: false,
    name: undefined,
    agents: ["claude", "codex"],
    exclude: [],
    include: [],
    language: undefined,
  };
  for (let i = 0; i < args.length; i++) {
    const arg = args[i];
    if (arg === "--force") flags.force = true;
    else if (arg === "--yes" || arg === "-y") flags.yes = true;
    else if (arg === "--name") flags.name = args[++i];
    else if (arg.startsWith("--name=")) flags.name = arg.slice("--name=".length);
    else if (arg === "--agent") flags.agents = parseAgents(args[++i]);
    else if (arg.startsWith("--agent=")) flags.agents = parseAgents(arg.slice("--agent=".length));
    else if (arg === "--lang") flags.language = args[++i] ?? "";
    else if (arg.startsWith("--lang=")) flags.language = arg.slice("--lang=".length);
    else if (arg === "--exclude") flags.exclude.push(args[++i] ?? "");
    else if (arg.startsWith("--exclude=")) flags.exclude.push(arg.slice("--exclude=".length));
    else if (arg === "--include") flags.include.push(args[++i] ?? "");
    else if (arg.startsWith("--include=")) flags.include.push(arg.slice("--include=".length));
    else console.warn(`  注意: 未対応のオプションを無視します: ${arg}`);
  }
  return flags;
}

function deriveProjectName(cwd: string, override: string | undefined): string {
  const raw = (override ?? path.basename(cwd)).trim();
  // YAML のダブルクォート文字列に埋めるため、安全でない文字は除去する。
  const cleaned = raw.replace(/["\\]/g, "");
  return cleaned.length > 0 ? cleaned : "my-stdd-project";
}

const ACTION_LABEL: Record<FileAction, string> = {
  created: "作成",
  overwritten: "更新",
  merged: "マージ（既存に追記）",
  kept: "維持（既存を保持）",
  skipped: "スキップ（既存を保持）",
};

function actionLabel(a: FileAction | undefined): string {
  return a ? ACTION_LABEL[a] : "-";
}

function summaryLabel(c: MergeSummary): string {
  const parts: string[] = [];
  if (c.created.length) parts.push(`新規 ${c.created.length}`);
  if (c.updated.length) parts.push(`更新 ${c.updated.length}`);
  if (c.removed.length) parts.push(`削除 ${c.removed.length}`);
  if (c.skippedConflict.length) parts.push(`衝突回避 ${c.skippedConflict.length}`);
  if (c.skippedModified.length) parts.push(`保持 ${c.skippedModified.length}`);
  return parts.length ? parts.join(" / ") : "変更なし";
}

/** skippedConflict / skippedModified を、パス接頭辞付きで警告表示する。 */
function printSkips(c: MergeSummary, prefix: string): void {
  if (c.skippedConflict.length > 0) {
    console.log("");
    console.log("  ⚠ 既存ファイルと衝突したため STDD 版を入れていません（手動確認を推奨）:");
    c.skippedConflict.forEach((p) => console.log(`      - ${prefix}${p}`));
  }
  if (c.skippedModified.length > 0) {
    console.log("");
    console.log("  ℹ 編集済み（tailoring）の STDD ファイルは保持しました（最新化は --force）:");
    c.skippedModified.forEach((p) => console.log(`      - ${prefix}${p}`));
  }
}

async function runInit(args: string[]): Promise<void> {
  const flags = parseInitFlags(args);
  const cwd = process.cwd();
  const projectName = deriveProjectName(cwd, flags.name);

  console.log("");
  console.log(`  stdd v${VERSION}  現在のディレクトリに STDD を導入します`);
  console.log(`  対象: ${cwd}`);
  console.log(`  エージェント: ${flags.agents.join(" + ")}`);
  console.log("");

  // .claude/ 等はファイル単位で非破壊マージするため、既存があっても全削除はしない。
  // --force は「tailoring 済み（ユーザー編集）STDD ファイルも最新へ上書きする」意味に限定。
  const overwriteClaude = flags.force;

  let result;
  try {
    result = await install({
      targetDir: cwd,
      assetsRoot,
      projectName,
      overwriteClaude,
      version: VERSION,
      agents: flags.agents,
      exclude: flags.exclude,
      include: flags.include,
      language: flags.language,
    });
  } catch (err) {
    if (err instanceof InstallError) {
      console.error(`\n  エラー: ${err.message}\n`);
      process.exit(1);
    }
    throw err;
  }

  console.log("");
  console.log("  ✔ STDD を導入しました");
  if (result.claude) {
    console.log(`    .claude/ (Claude)       : ${summaryLabel(result.claude)}  # 由来 .claude/.stdd/manifest.json`);
    console.log(`    .claude/settings.json   : ${actionLabel(result.settings)}`);
    console.log(`    .mcp.json               : ${actionLabel(result.mcp)}  # Playwright MCP`);
  }
  if (result.codex) {
    console.log(`    .agents/ + .codex/ (Codex) : ${summaryLabel(result.codex)}  # 由来 .stdd/codex-manifest.json`);
    console.log(`    AGENTS.md               : ${actionLabel(result.agentsMd)}  # spec-first ルール注入`);
    console.log(`    .codex/config.toml      : ${actionLabel(result.codexConfig)}  # Playwright MCP`);
  }
  console.log(`    .stdd.config.yml        : ${actionLabel(result.config)}`);
  console.log(`    docs/                   : ${actionLabel(result.docs)}`);

  console.log(`    成果物の言語            : ${result.language}  # project.language（変更: stdd init --lang <ja|en>）`);

  if (result.untranslated.length > 0) {
    console.log("");
    console.log(`  ℹ ${result.language} 版がまだ無いため、日本語版を置いたファイル:`);
    result.untranslated.forEach((p) => console.log(`      - ${p}`));
  }

  if (result.claude) printSkips(result.claude, ".claude/");
  if (result.codex) printSkips(result.codex, "");

  if (result.models) {
    console.log("");
    if (result.models.applied.length > 0) {
      console.log(`  agent のモデルと effort（.stdd.config.yml の models.agents・models.effort。Claude のみ）: ${result.models.applied.join(", ")}`);
    }
    if (result.models.unknown.length > 0) {
      console.log(`  ⚠ models.agents・models.effort に配布物に無い agent があります（無視しました）: ${result.models.unknown.join(", ")}`);
    }
  }
  if (result.exclusions.detected.length > 0) {
    console.log("");
    console.log(`  ℹ 削除された配布物を検出したので、復活させずに ${result.exclusions.file} へ記録しました:`);
    result.exclusions.detected.forEach((k) => console.log(`      - ${k}`));
    console.log("    戻すときは: stdd init --include <kind>:<name>");
  }
  if (result.exclusions.recorded.length > 0) {
    console.log("");
    console.log(`  除外の記録（${result.exclusions.file}）: ${result.exclusions.recorded.join(", ")}`);
  }

  console.log("");
  console.log("  次の手順:");
  const steps: string[] = [];
  if (result.config === "created") {
    steps.push(".stdd.config.yml の apps[].path / commands.* を実環境に合わせて調整");
  }
  if (result.claude) steps.push("claude を起動");
  if (result.codex) {
    steps.push("codex を起動");
    steps.push("Codex で spec-first フックを有効化: /hooks で .codex/hooks.json を trust する");
  }
  steps.push("「STDD を導入して」と伝える  # 新規/既存を自動判定して進めます");
  steps.forEach((s, i) => console.log(`    ${i + 1}. ${s}`));
  console.log("");
  console.log("  ドキュメント: https://github.com/careerchain-ys/stdd");
  console.log("");
}

async function main(): Promise<void> {
  const argv = process.argv.slice(2);
  const [command, ...rest] = argv;

  if (command === "--version" || command === "-v") {
    console.log(VERSION);
    return;
  }
  if (command === undefined || command === "--help" || command === "-h" || command === "help") {
    printHelp();
    return;
  }
  if (command === "init") {
    if (rest.includes("--help") || rest.includes("-h")) {
      printHelp();
      return;
    }
    await runInit(rest);
    return;
  }

  console.error(`  エラー: 不明なコマンド "${command}"`);
  printHelp();
  process.exit(1);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
