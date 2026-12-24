// テンプレートと例の日英の対応を確かめる。
// 英語版（<名前>.en.<拡張子>）の欠落・構造の食い違い・訳し残しを不合格にする。
//
//   node --test test/template-languages.test.mjs

import { test } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");

function listFiles(dir) {
  if (!fs.existsSync(dir)) return [];
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const abs = path.join(dir, e.name);
    return e.isDirectory() ? listFiles(abs) : [abs];
  });
}

const isEnglish = (f) => /\.en\.[^.]+$/.test(f);
const englishOf = (f) => f.replace(/(\.[^.]+)$/, ".en$1");
const japaneseOf = (f) => f.replace(/\.en(\.[^.]+)$/, "$1");

const skillRoots = [
  path.join(repoRoot, "packages/core/skills"),
  ...fs.readdirSync(path.join(repoRoot, "plugins")).map((p) => path.join(repoRoot, "plugins", p, "skills")),
];
/** 言語の版を持つファイル: skill の templates/ と examples/ の下。 */
const localized = skillRoots.flatMap((root) =>
  listFiles(root).filter((f) => /^(templates|examples)$/.test(path.relative(root, f).split(path.sep)[1])),
);
const rel = (f) => path.relative(repoRoot, f);

const JAPANESE = /[\u3000-\u30ff\u3400-\u9fff\uff00-\uffef]/;

/** 言語に依らない構造を取り出す。日英で一致するはずのもの。 */
export function shapeOf(file, text) {
  if (file.endsWith(".html")) {
    // コメントと <style> の中身は 1 つの塊として読み飛ばし、タグだけを取り出す
    const tokens = text.matchAll(/<!--[\s\S]*?-->|<style>[\s\S]*?<\/style>|<(\/?[a-zA-Z][\w-]*)((?:"[^"]*"|'[^']*'|[^>"'])*)>/g);
    return [...tokens].flatMap(([token, tag, attrs]) => {
      if (!tag) return token.startsWith("<style>") ? ["style"] : [];
      const cls = /\bclass="([^"]*)"/.exec(attrs)?.[1] ?? "";
      const href = /\bhref="([^"]*)"/.exec(attrs)?.[1] ?? "";
      return [`${tag} ${cls} ${href}`.trim()];
    });
  }
  if (/\.ya?ml$/.test(file)) {
    return text.split("\n").flatMap((l) => {
      const m = /^(\s*(?:- )?)([a-z_]+):/.exec(l);
      if (!m) return [];
      return m[2] === "id" || m[2] === "type" || m[2] === "required" ? [l] : [`${m[1]}${m[2]}`];
    });
  }
  return text.split("\n").flatMap((l) => {
    if (/^\s*`{3,}/.test(l)) return [`fence ${l.trim()}`];
    if (/^#{1,6} /.test(l)) return [`heading ${l.match(/^#+/)[0].length} ${/^#+ (\d+(?:\.\d+)*)/.exec(l)?.[1] ?? ""}`.trim()];
    if (/^\s*\|/.test(l)) return [`row ${l.replace(/\\\|/g, "").split("|").length - 2}`];
    return [];
  });
}

/** 例文に出てくる ID（要件・行・コード）。訳で落ちたり変わったりしていないかを見る。 */
export function idsOf(text) {
  return (text.match(/\b(?:UC|FL|BR|AC|AT|ST|TR|VA|EV|RS|UI|I|S|B|XXX)-(?:(?:<[\w-]+>|[a-z]+)-)?[0-9N]+(?:-[0-9k]+)?/g) ?? []).sort();
}

const firstDiff = (a, b) => {
  const i = Array.from({ length: Math.max(a.length, b.length) }).findIndex((_, k) => a[k] !== b[k]);
  return i < 0 ? null : `${i + 1} 番目: ja=${a[i] ?? "（無し）"} / en=${b[i] ?? "（無し）"}`;
};

const sources = localized.filter((f) => !isEnglish(f));

test("対象のファイルがある（0 件で合格にしない）", () => {
  assert.ok(sources.length >= 27, `件数: ${sources.length}`);
});

test("日本語版と英語版が対になっている", () => {
  assert.deepEqual(sources.filter((f) => !fs.existsSync(englishOf(f))).map(rel), [], "英語版が無い");
  assert.deepEqual(localized.filter((f) => isEnglish(f) && !fs.existsSync(japaneseOf(f))).map(rel), [], "日本語版が無い");
});

for (const ja of sources) {
  const en = englishOf(ja);
  test(`${rel(ja)}: 英語版の構造・ID が一致し、訳し残しが無い`, () => {
    assert.ok(fs.existsSync(en), "英語版が無い");
    const jaText = fs.readFileSync(ja, "utf8");
    const enText = fs.readFileSync(en, "utf8");
    assert.equal(firstDiff(shapeOf(ja, jaText), shapeOf(en, enText)), null);
    assert.equal(firstDiff(idsOf(jaText), idsOf(enText)), null);
    assert.deepEqual(enText.split("\n").filter((l) => JAPANESE.test(l)), [], "日本語が残っている");
    // 導入先では接尾辞が外れるので、.en. の付いた名前を参照しない
    assert.doesNotMatch(enText, /[\w-]\.en\.(md|html|yml)/);
    if (en.endsWith(".html")) assert.match(enText, /<html lang="en">/);
  });
}

test("文書の雛形を囲む markdown の囲みは 4 つのバッククォートで開く（中の ``` で途中で閉じないように）", () => {
  const broken = localized.filter((f) => f.endsWith(".md") && /^```markdown$/m.test(fs.readFileSync(f, "utf8")));
  assert.deepEqual(broken.map(rel), []);
});

test("構造の食い違いを検出する", () => {
  const ja = "# 見出し\n\n| a | b |\n| --- | --- |\n\n## 1. 章\n";
  assert.equal(firstDiff(shapeOf("x.md", ja), shapeOf("x.md", "# Title\n\n| a | b |\n| --- | --- |\n\n## 1. Chapter\n")), null);
  assert.match(firstDiff(shapeOf("x.md", ja), shapeOf("x.md", "# Title\n\n| a |\n| --- |\n\n## 1. Chapter\n")), /row 2 .*row 1/);
  assert.match(firstDiff(shapeOf("x.md", ja), shapeOf("x.md", "# Title\n\n| a | b |\n| --- | --- |\n\n## 2. Chapter\n")), /heading 2 1 .*heading 2 2/);
  assert.notEqual(firstDiff(shapeOf("x.html", '<p class="wf-a">あ</p>'), shapeOf("x.html", '<p class="wf-b">a</p>')), null);
  assert.equal(firstDiff(shapeOf("x.html", "<!-- <p>あ</p> --><style>/* あ */</style><p>い</p>"), ["style", "p", "/p"]), null);
  assert.notEqual(firstDiff(idsOf("UC-<feature>-01 と AT-02"), idsOf("UC-<feature>-01 and AT-03")), null);
});
