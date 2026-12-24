// 出力言語のルール（会話はユーザーの言語、成果物は project.language）の検査。方針は docs/config-driven-authoring.md §13。
//   node --test test/output-language.test.mjs
// このディレクトリ（test/）は配布対象外。
import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const read = (rel) => fs.readFile(path.join(repoRoot, rel), "utf8");

// 出力の言語を 1 つに決め打ちする書き方。日本語の文書で使う目印への言及（in Japanese documents）は数えない。
const FIXED = /日本語(で|の説明テキスト)|\b(write|reply|respond|answer|report)\b[^.]{0,40}\bin (Japanese|English)\b(?! documents)/i;

async function listMarkdown(dir) {
  const out = [];
  for (const entry of await fs.readdir(path.join(repoRoot, dir), { withFileTypes: true })) {
    const rel = `${dir}/${entry.name}`;
    if (entry.isDirectory()) out.push(...(await listMarkdown(rel)));
    else if (/\.(md|html|yml)$/.test(entry.name)) out.push(rel);
  }
  return out;
}

test("常時読み込まれる rule が、会話と成果物の言語を分けて決めている", async () => {
  // 生成物の Claude ビューも、AGENTS.md への差し込みの元になるので確かめる
  for (const rel of ["packages/core/rules/stdd-spec-first.md", ".claude/rules/stdd-spec-first.md"]) {
    const section = (await read(rel)).split(/^## /m).find((s) => s.startsWith("Language"));
    assert.ok(section, `${rel} に Language の節が無い`);
    assert.match(section, /convers/i);
    assert.match(section, /`project\.language`/);
  }
});

test("すべての agent の定義が、報告の言語を project.language で決めている", async () => {
  const dir = ".claude/agents";
  const agents = (await fs.readdir(path.join(repoRoot, dir))).filter((f) => f.endsWith(".md"));
  assert.ok(agents.length > 0);
  for (const f of agents) assert.match(await read(`${dir}/${f}`), /`project\.language`/, f);
});

test("skill / agent / rule に、出力の言語を決め打ちする指示が無い", async () => {
  assert.match("端的に日本語で記述する", FIXED);
  assert.match("Write the PR body in English.", FIXED);
  assert.doesNotMatch("write `## 緊急モード` in Japanese documents", FIXED);
  const files = (await Promise.all(["packages/core/skills", "packages/core/agents", "packages/core/rules", "plugins"].map(listMarkdown))).flat();
  assert.ok(files.length > 50);
  const hits = [];
  for (const rel of files) {
    (await read(rel)).split("\n").forEach((line, i) => { if (FIXED.test(line)) hits.push(`${rel}:${i + 1}`); });
  }
  assert.deepEqual(hits, []);
});
