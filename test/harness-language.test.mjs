// skill・agent・rule・フック・同梱スクリプト・AGENTS.md の原文が英語であることの検査。
// 規約は docs/config-driven-authoring.md §13。対訳は docs/glossary.md。
//   node --test test/harness-language.test.mjs
// このディレクトリ（test/）は配布対象外。
import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const JAPANESE = /[\u3000-\u30ff\u3400-\u9fff\uff00-\uffef]/;

function listFiles(dir) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const abs = path.join(dir, e.name);
    return e.isDirectory() ? listFiles(abs) : [abs];
  });
}
const rel = (f) => path.relative(repoRoot, f);
const isTemplate = (f) => /\/(templates|examples)\//.test(f);

const roots = ["packages/core/skills", "packages/core/agents", "packages/core/rules", "packages/core/hooks", "plugins"];
const all = roots.flatMap((r) => listFiles(path.join(repoRoot, r))).filter((f) => !isTemplate(f));
const markdown = [...all.filter((f) => f.endsWith(".md")), path.join(repoRoot, "AGENTS.md")];
const scripts = all.filter((f) => f.endsWith(".sh"));

/**
 * Markdown の中の、訳し残しの行。日本語を書いてよいのは次の場所だけ:
 * 起動の語（when_to_use）、`コード`・"引用" の中（日本語の文書で使う目印や見出し）、```text ja の囲み（日本語で探す語の一覧）。
 */
export function untranslatedLines(text) {
  const out = [];
  let inWhenToUse = false;
  let inJapaneseBlock = false;
  let frontmatter = text.startsWith("---\n");
  text.split("\n").forEach((line, i) => {
    if (frontmatter) {
      if (i > 0 && line === "---") frontmatter = false;
      if (/^\S/.test(line)) inWhenToUse = line.startsWith("when_to_use:");
      if (inWhenToUse) return;
    }
    if (inJapaneseBlock) {
      if (/^\s*```\s*$/.test(line)) inJapaneseBlock = false;
      return;
    }
    if (/^\s*```text ja$/.test(line)) { inJapaneseBlock = true; return; }
    const visible = line.replace(/`[^`]*`/g, "").replace(/"[^"]*"/g, "");
    if (JAPANESE.test(visible)) out.push(i + 1);
  });
  return out;
}

test("untranslatedLines: 訳し残しを見つけ、日本語を書いてよい場所は数えない", () => {
  assert.deepEqual(untranslatedLines("# Title\n本文\n"), [2]);
  assert.deepEqual(untranslatedLines("---\nname: a\ndescription: 説明\nwhen_to_use: |-\n  「PR作成」\n---\nbody\n"), [3]);
  assert.deepEqual(untranslatedLines('The heading `## 緊急モード` or "要確認"\n'), []);
  assert.deepEqual(untranslatedLines("```text ja\n今回 | 既存\n```\n続き\n"), [4]);
});

test("skill・agent・rule・AGENTS.md の本文が英語である", () => {
  assert.ok(markdown.length > 50, `対象が少ない: ${markdown.length}`);
  const hits = markdown.flatMap((f) => untranslatedLines(fs.readFileSync(f, "utf8")).map((n) => `${rel(f)}:${n}`));
  assert.deepEqual(hits, []);
});

test("skill の when_to_use は、日本語の起動の語を併記している", () => {
  const skills = markdown.filter((f) => path.basename(f) === "SKILL.md");
  assert.ok(skills.length > 20);
  const missing = skills.filter((f) => {
    const fm = /^---\n([\s\S]*?)\n---/.exec(fs.readFileSync(f, "utf8"))[1];
    const when = fm.split(/^(?=\S)/m).find((s) => s.startsWith("when_to_use:")) ?? "";
    return !JAPANESE.test(when) || !/[a-z]{3,} [a-z]{2,}/.test(when);
  });
  assert.deepEqual(missing.map(rel), []);
});

test("フックと同梱スクリプトのコメントが英語である", () => {
  assert.ok(scripts.length > 10);
  const hits = scripts.flatMap((f) =>
    fs.readFileSync(f, "utf8").split("\n").flatMap((l, i) => {
      const comment = /^\s*#(.*)$/.exec(l)?.[1] ?? "";
      return JAPANESE.test(comment.replace(/`[^`]*`/g, "").replace(/"[^"]*"/g, "")) ? [`${rel(f)}:${i + 1}`] : [];
    }),
  );
  assert.deepEqual(hits, []);
});
