#!/usr/bin/env node
// 人向けドキュメントの英語版が、日本語の原文に追随しているかの検査。規約は docs/config-driven-authoring.md §14。
// 英語版の 1 行目に原文の名前と sha256 を記録し、原文が変わったのに英語版が見直されていなければ不合格にする。
//
//   node scripts/check-doc-translations.mjs                   検査（英語版の欠落・原文の変更・見出しと表の構造）
//   node scripts/check-doc-translations.mjs --update <英語版>...  英語版を直したあとに、原文のハッシュを記録し直す
import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const HEADER = /^<!-- translation-of: (\S+)(?: sha256:([0-9a-f]{64}))? -->$/;
const sha256 = (text) => crypto.createHash("sha256").update(text).digest("hex");

/** 英語版が要る原文と、その英語版の対（リポジトリのルートからの相対パス）。README だけは英語版が接尾辞なし。 */
export function documentPairs(root) {
  const docsDir = "packages/core/docs";
  const docs = fs.readdirSync(path.join(root, docsDir))
    .filter((f) => f.endsWith(".md") && !f.endsWith(".en.md"))
    .map((f) => `${docsDir}/${f}`);
  return [
    { ja: "README.ja.md", en: "README.md" },
    { ja: "packages/stdd/README.ja.md", en: "packages/stdd/README.md" },
    ...["packages/core/README.md", "SECURITY.md", ...docs].map((ja) => ({ ja, en: ja.replace(/\.md$/, ".en.md") })),
  ];
}

/** 見出しの段・表の行・コードの囲みの並び。原文と英語版で同じになる。 */
export function outline(text) {
  return text.split("\n").flatMap((l) => {
    if (/^\s*`{3,}/.test(l)) return ["fence"];
    if (/^#{1,6} /.test(l)) return [`h${l.indexOf(" ")} ${/^#+ (\d+(?:\.\d+)*)/.exec(l)?.[1] ?? ""}`.trim()];
    return /^\s*\|/.test(l) ? ["row"] : [];
  });
}

export function checkPair(root, { ja, en }) {
  const enAbs = path.join(root, en);
  if (!fs.existsSync(enAbs)) return [`${en}: 英語版が無い（原文は ${ja}）`];
  const original = fs.readFileSync(path.join(root, ja), "utf8");
  const text = fs.readFileSync(enAbs, "utf8");
  const m = HEADER.exec(text.split("\n", 1)[0]);
  if (!m || m[1] !== path.basename(ja)) return [`${en}: 1 行目に「<!-- translation-of: ${path.basename(ja)} ... -->」が無い`];
  const errors = [];
  if (m[2] !== sha256(original)) {
    errors.push(`${en}: 原文 ${ja} が変わっている。英語版に同じ変更を入れてから --update ${en} で記録し直す`);
  }
  const [a, b] = [outline(original), outline(text)];
  const i = Array.from({ length: Math.max(a.length, b.length) }).findIndex((_, k) => a[k] !== b[k]);
  if (i >= 0) errors.push(`${en}: 見出し・表・コードの囲みの並びが原文と違う（${i + 1} 番目: ${a[i] ?? "無し"} / ${b[i] ?? "無し"}）`);
  return errors;
}

export function recordHash(root, pair) {
  const abs = path.join(root, pair.en);
  const lines = fs.readFileSync(abs, "utf8").split("\n");
  if (!HEADER.test(lines[0])) throw new Error(`${pair.en}: 1 行目に translation-of の記録が無い`);
  lines[0] = `<!-- translation-of: ${path.basename(pair.ja)} sha256:${sha256(fs.readFileSync(path.join(root, pair.ja), "utf8"))} -->`;
  fs.writeFileSync(abs, lines.join("\n"));
}

function main() {
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
  const pairs = documentPairs(root);
  const args = process.argv.slice(2);
  if (args[0] === "--update") {
    if (args.length < 2) throw new Error("--update には記録し直す英語版のパスを渡す");
    for (const arg of args.slice(1)) {
      const rel = path.relative(root, path.resolve(arg));
      const pair = pairs.find((p) => p.en === rel);
      if (!pair) throw new Error(`${rel}: 英語版の一覧に無い`);
      recordHash(root, pair);
      console.log(`記録した: ${rel}`);
    }
    return;
  }
  const errors = pairs.flatMap((p) => checkPair(root, p));
  if (errors.length > 0) {
    errors.forEach((e) => console.error(`  NG: ${e}`));
    process.exitCode = 1;
    return;
  }
  console.log(`英語版の検査 OK: ${pairs.length} 組`);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    main();
  } catch (err) {
    console.error(`  エラー: ${err.message}`);
    process.exitCode = 1;
  }
}
