// 配る skill・agent・rule（プラグインを含む）と AGENTS.md に強調の言葉（「必ず」「絶対に」「最重要」、IMPORTANT など）が無いことの検査。
// 規約は docs/config-driven-authoring.md §11。強調の言葉は効き方が較正されておらず、使用量を増やすだけになりやすい。
// 作業の深さは effort で決め（packages/core/docs/model-selection.md §3.1）、残す規則には適用の条件と理由を書く。
//   node --test test/harness-wording.test.mjs
// このディレクトリ（test/）は配布対象外。
import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const coreRoot = path.join(repoRoot, "packages", "core");
const SCANNED_DIRS = [...["skills", "agents", "rules"].map((d) => path.join(coreRoot, d)), path.join(repoRoot, "plugins")];
const SCANNED_FILES = [path.join(repoRoot, "AGENTS.md")];
const SCANNED_EXT = new Set([".md", ".html"]);

const BOOSTER = /必ず|絶対に|厳守|最重要|\*\*(⚠️\s*)?重要|\*\*important\b|\b(IMPORTANT|CRITICAL|MUST|ALWAYS|NEVER)\b|\b(absolutely|under no circumstances|at all costs|(make|be) sure to|extremely important|most important)\b/;

/** 1 行から強調の言葉を探す。語そのものに触れる「」とコード（`）の中は数えない。 */
export function findBooster(line) {
  // EARS の `[ALWAYS]` は受入基準の書式なので数えない
  const visible = line.replace(/「[^」]*」/g, "").replace(/"[^"]*"/g, "").replace(/`[^`]*`/g, "").replace(/\[ALWAYS\]/g, "");
  const m = BOOSTER.exec(visible);
  return m ? m[0] : null;
}

async function listFiles(dir) {
  const out = [];
  for (const entry of await fs.readdir(dir, { withFileTypes: true })) {
    const p = path.join(dir, entry.name);
    if (entry.isDirectory()) out.push(...(await listFiles(p)));
    else if (SCANNED_EXT.has(path.extname(entry.name))) out.push(p);
  }
  return out;
}

test("findBooster: 強調の言葉を見つけ、言及は数えない", () => {
  assert.equal(findBooster("作業の前に必ず読む。"), "必ず");
  assert.equal(findBooster("**絶対に実装を書かない**"), "絶対に");
  assert.equal(findBooster("**⚠️ 重要**: 以下を守る"), "**⚠️ 重要");
  assert.equal(findBooster("## 最重要原則"), "最重要");
  assert.equal(findBooster("IMPORTANT: read this"), "IMPORTANT");
  assert.equal(findBooster("NEVER edit the file"), "NEVER");
  assert.equal(findBooster("Be careful and make sure to run it"), "make sure to");
  // 通す例: 語そのものへの言及、強調でない「重要」
  assert.equal(findBooster("「必ず」「注意して」のような強調の言葉を足さない"), null);
  assert.equal(findBooster("`MUST` は使わない"), null);
  assert.equal(findBooster("[ALWAYS] The system shall log in UTC"), null);
  assert.equal(findBooster("Do not add words such as \"make sure to\""), null);
  assert.equal(findBooster("重要な変更はリリースノートに書く"), null);
});

test("配る skill・agent・rule・プラグインと AGENTS.md に強調の言葉が無い", async () => {
  const perDir = await Promise.all(SCANNED_DIRS.map(listFiles));
  perDir.forEach((f, i) => assert.ok(f.length > 0, `走査の対象が 0 件（置き場の取り違え）: ${SCANNED_DIRS[i]}`));
  const files = [...perDir.flat(), ...SCANNED_FILES];
  const hits = [];
  for (const file of files) {
    const lines = (await fs.readFile(file, "utf8")).split("\n");
    lines.forEach((line, i) => {
      const word = findBooster(line);
      if (word) hits.push(`${path.relative(repoRoot, file)}:${i + 1}: ${word}`);
    });
  }
  assert.deepEqual(
    hits,
    [],
    `強調の言葉は使わず、規則には適用の条件と理由を書く（docs/config-driven-authoring.md §11）:\n${hits.join("\n")}`,
  );
});
