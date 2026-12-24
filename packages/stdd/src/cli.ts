#!/usr/bin/env node

import { fileURLToPath } from "node:url";
import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import {
  displayLanguage,
  install,
  InstallError,
  type FileAction,
  type MergeSummary,
  type AgentTarget,
} from "./install.js";
import { MESSAGES, type Messages } from "./messages.js";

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

/** 引数と既存の設定から、表示の言語を決める。 */
function messagesFor(args: string[]): Messages {
  let language: string | undefined;
  args.forEach((arg, i) => {
    if (arg === "--lang") language = args[i + 1];
    else if (arg.startsWith("--lang=")) language = arg.slice("--lang=".length);
  });
  let config: string | undefined;
  try {
    config = fs.readFileSync(path.join(process.cwd(), ".stdd.config.yml"), "utf8");
  } catch {
    // 設定が無い（初めての導入）か読めない。指定か既定で決める
  }
  return MESSAGES[displayLanguage(language, config)];
}

function parseAgents(value: string | undefined, t: Messages): AgentTarget[] {
  switch ((value ?? "both").toLowerCase()) {
    case "claude":
      return ["claude"];
    case "codex":
      return ["codex"];
    case "both":
    case "all":
      return ["claude", "codex"];
    default:
      console.warn(`  ${t.unknownAgent(value)}`);
      return ["claude", "codex"];
  }
}

function parseInitFlags(args: string[], t: Messages): InitFlags {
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
    else if (arg === "--agent") flags.agents = parseAgents(args[++i], t);
    else if (arg.startsWith("--agent=")) flags.agents = parseAgents(arg.slice("--agent=".length), t);
    else if (arg === "--lang") flags.language = args[++i] ?? "";
    else if (arg.startsWith("--lang=")) flags.language = arg.slice("--lang=".length);
    else if (arg === "--exclude") flags.exclude.push(args[++i] ?? "");
    else if (arg.startsWith("--exclude=")) flags.exclude.push(arg.slice("--exclude=".length));
    else if (arg === "--include") flags.include.push(args[++i] ?? "");
    else if (arg.startsWith("--include=")) flags.include.push(arg.slice("--include=".length));
    else console.warn(`  ${t.unknownOption(arg)}`);
  }
  return flags;
}

function deriveProjectName(cwd: string, override: string | undefined): string {
  const raw = (override ?? path.basename(cwd)).trim();
  // YAML のダブルクォート文字列に埋めるため、安全でない文字は除去する。
  const cleaned = raw.replace(/["\\]/g, "");
  return cleaned.length > 0 ? cleaned : "my-stdd-project";
}

function actionLabel(a: FileAction | undefined, t: Messages): string {
  return a ? t.action[a] : "-";
}

function summaryLabel(c: MergeSummary, t: Messages): string {
  const parts = [
    [t.count.created, c.created],
    [t.count.updated, c.updated],
    [t.count.removed, c.removed],
    [t.count.conflict, c.skippedConflict],
    [t.count.modified, c.skippedModified],
  ] as const;
  const shown = parts.filter(([, files]) => files.length > 0).map(([label, files]) => `${label} ${files.length}`);
  return shown.length ? shown.join(" / ") : t.count.none;
}

/** skippedConflict / skippedModified を、パス接頭辞付きで警告表示する。 */
function printSkips(c: MergeSummary, prefix: string, t: Messages): void {
  if (c.skippedConflict.length > 0) {
    console.log("");
    console.log(`  ⚠ ${t.conflicts}`);
    c.skippedConflict.forEach((p) => console.log(`      - ${prefix}${p}`));
  }
  if (c.skippedModified.length > 0) {
    console.log("");
    console.log(`  ℹ ${t.kept}`);
    c.skippedModified.forEach((p) => console.log(`      - ${prefix}${p}`));
  }
}

async function runInit(args: string[], t: Messages): Promise<void> {
  const flags = parseInitFlags(args, t);
  const cwd = process.cwd();
  const projectName = deriveProjectName(cwd, flags.name);

  console.log("");
  console.log(`  ${t.header(VERSION)}`);
  console.log(`  ${t.target}: ${cwd}`);
  console.log(`  ${t.agents}: ${flags.agents.join(" + ")}`);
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
      console.error(`\n  ${t.error}: ${err.text[t.lang]}\n`);
      process.exit(1);
    }
    throw err;
  }

  console.log("");
  console.log(`  ✔ ${t.installed}`);
  if (result.claude) {
    console.log(`    .claude/ (Claude)       : ${summaryLabel(result.claude, t)}  # ${t.from} .claude/.stdd/manifest.json`);
    console.log(`    .claude/settings.json   : ${actionLabel(result.settings, t)}`);
    console.log(`    .mcp.json               : ${actionLabel(result.mcp, t)}  # Playwright MCP`);
  }
  if (result.codex) {
    console.log(`    .agents/ + .codex/ (Codex) : ${summaryLabel(result.codex, t)}  # ${t.from} .stdd/codex-manifest.json`);
    console.log(`    AGENTS.md               : ${actionLabel(result.agentsMd, t)}  # ${t.ruleInjection}`);
    console.log(`    .codex/config.toml      : ${actionLabel(result.codexConfig, t)}  # Playwright MCP`);
  }
  console.log(`    .stdd.config.yml        : ${actionLabel(result.config, t)}`);
  console.log(`    docs/                   : ${actionLabel(result.docs, t)}`);

  console.log(`    ${t.artifactLanguage.padEnd(t.lang === "ja" ? 17 : 23)} : ${result.language}  # project.language (${t.changeLanguage}: stdd init --lang <ja|en>)`);

  if (result.untranslated.length > 0) {
    console.log("");
    console.log(`  ℹ ${t.untranslated(result.language)}`);
    result.untranslated.forEach((p) => console.log(`      - ${p}`));
  }

  if (result.claude) printSkips(result.claude, ".claude/", t);
  if (result.codex) printSkips(result.codex, "", t);

  if (result.models) {
    console.log("");
    if (result.models.applied.length > 0) {
      console.log(`  ${t.modelsApplied}: ${result.models.applied.join(", ")}`);
    }
    if (result.models.unknown.length > 0) {
      console.log(`  ⚠ ${t.modelsUnknown}: ${result.models.unknown.join(", ")}`);
    }
  }
  if (result.exclusions.detected.length > 0) {
    console.log("");
    console.log(`  ℹ ${t.deletedDetected(result.exclusions.file)}`);
    result.exclusions.detected.forEach((k) => console.log(`      - ${k}`));
    console.log(`    ${t.restore}: stdd init --include <kind>:<name>`);
  }
  if (result.exclusions.recorded.length > 0) {
    console.log("");
    console.log(`  ${t.exclusions(result.exclusions.file)}: ${result.exclusions.recorded.join(", ")}`);
  }

  console.log("");
  console.log(`  ${t.nextSteps}`);
  const steps: string[] = [];
  if (result.config === "created") {
    steps.push(t.steps.config);
  }
  if (result.claude) steps.push(t.steps.claude);
  if (result.codex) {
    steps.push(t.steps.codex);
    steps.push(t.steps.codexHooks);
  }
  steps.push(t.steps.start);
  steps.forEach((s, i) => console.log(`    ${i + 1}. ${s}`));
  console.log("");
  console.log(`  ${t.docs}`);
  console.log("");
}

async function main(): Promise<void> {
  const argv = process.argv.slice(2);
  const [command, ...rest] = argv;
  const t = messagesFor(argv);

  if (command === "--version" || command === "-v") {
    console.log(VERSION);
    return;
  }
  if (command === undefined || command.startsWith("--lang") || command === "--help" || command === "-h" || command === "help") {
    console.log(t.help(VERSION));
    return;
  }
  if (command === "init") {
    if (rest.includes("--help") || rest.includes("-h")) {
      console.log(t.help(VERSION));
      return;
    }
    await runInit(rest, t);
    return;
  }

  console.error(`  ${t.error}: ${t.unknownCommand(command)}`);
  console.log(t.help(VERSION));
  process.exit(1);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
