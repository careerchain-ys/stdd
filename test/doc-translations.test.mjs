// 人向けドキュメントの英語版の検査（scripts/check-doc-translations.mjs）と、文書どうしのリンクの検査。
//   node --test test/doc-translations.test.mjs
// このディレクトリ（test/）は配布対象外。
import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

import { checkPair, documentPairs, outline, recordHash } from "../scripts/check-doc-translations.mjs";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const JAPANESE = /[\u3000-\u30ff\u3400-\u9fff\uff00-\uffef]/;
const read = (rel) => fs.readFileSync(path.join(repoRoot, rel), "utf8");
const pairs = documentPairs(repoRoot);

test("原文が変わったら不合格にし、記録し直すと合格に戻る", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "stdd-tr-"));
  const pair = { ja: "a.md", en: "a.en.md" };
  const write = (f, t) => fs.writeFileSync(path.join(root, f), t);
  write("a.md", "# 題\n\n## 1. 章\n");
  assert.match(checkPair(root, pair)[0], /英語版が無い/);
  write("a.en.md", "# Title\n");
  assert.match(checkPair(root, pair)[0], /translation-of/);
  write("a.en.md", "<!-- translation-of: a.md -->\n# Title\n\n## 1. Chapter\n");
  assert.match(checkPair(root, pair)[0], /原文 a\.md が変わっている/);
  recordHash(root, pair);
  assert.deepEqual(checkPair(root, pair), []);
  write("a.md", "# 題\n\n## 1. 章\n\n| 表 |\n");
  assert.equal(checkPair(root, pair).length, 2, "原文の変更と、構造の違いの両方を示す");
  assert.deepEqual(outline("## 2.1 x\n| a |\n```sh\n```\n"), ["h2 2.1", "row", "fence", "fence"]);
});

test("すべての人向けドキュメントに、原文に追随した英語版がある", () => {
  assert.ok(pairs.length >= 17, `組の数: ${pairs.length}`);
  assert.deepEqual(pairs.flatMap((p) => checkPair(repoRoot, p)), []);
});

test("英語版に訳し残しが無い（目印の引用と言語の切り替えのリンクを除く）", () => {
  const hits = pairs.flatMap(({ en }) =>
    read(en).split("\n").flatMap((l, i) =>
      JAPANESE.test(l.replace(/`[^`]*`/g, "").replace(/"[^"]*"/g, "").replace("[日本語](", "(")) ? [`${en}:${i + 1}`] : []),
  );
  assert.deepEqual(hits, []);
});

test("人向けドキュメントの相対リンクの先があり、英語版は英語版を指す", () => {
  const byJa = new Map(pairs.map((p) => [p.ja, p.en]));
  const broken = [];
  for (const { ja, en } of pairs) {
    for (const file of [ja, en]) {
      for (const [, link] of read(file).replace(/^```[\s\S]*?^```/gm, "").matchAll(/\]\(([^)\s]+)\)/g)) {
        if (/^(https?:|mailto:|#)/.test(link)) continue;
        const target = path.normalize(path.join(path.dirname(file), link.split("#")[0]));
        if (!fs.existsSync(path.join(repoRoot, target))) broken.push(`${file}: ${link} が無い`);
        // 原文へのリンク（冒頭の案内）だけは日本語版を指してよい
        else if (file === en && byJa.has(target) && target !== ja) broken.push(`${file}: ${link} に英語版がある（${byJa.get(target)}）`);
      }
    }
  }
  assert.deepEqual(broken, []);
});
