import type { FileAction, Language } from "./install.js";

/** cli の表示の文。人が直接読むので、導入に使う言語に合わせる（docs/config-driven-authoring.md §13）。 */
export interface Messages {
  lang: Language;
  help: (version: string) => string;
  error: string;
  unknownCommand: (command: string) => string;
  unknownAgent: (value: string | undefined) => string;
  unknownOption: (arg: string) => string;
  header: (version: string) => string;
  target: string;
  agents: string;
  installed: string;
  action: Record<FileAction, string>;
  count: { created: string; updated: string; removed: string; conflict: string; modified: string; none: string };
  from: string;
  ruleInjection: string;
  artifactLanguage: string;
  changeLanguage: string;
  untranslated: (language: string) => string;
  conflicts: string;
  kept: string;
  modelsApplied: string;
  modelsUnknown: string;
  deletedDetected: (file: string) => string;
  restore: string;
  exclusions: (file: string) => string;
  nextSteps: string;
  steps: { config: string; claude: string; codex: string; codexHooks: string; start: string };
  docs: string;
}

const REPO = "https://github.com/careerchain-ys/stdd";

const ja: Messages = {
  lang: "ja",
  help: (version) => `
  stdd v${version}  STDD (Spec and Test Driven Development) インストーラ

  使い方:
    npx @careerchain/stdd init [options]    現在のディレクトリに STDD を導入する（新規・既存どちらも可）

  options:
    --agent <claude|codex|both>  導入するエージェントビュー（既定: both）
    --name <name>   .stdd.config.yml の project.name（既定: ディレクトリ名）
    --lang <ja|en>  テンプレート・成果物・この表示の言語（既定: 既存の設定の project.language、無ければ ja）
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

  English: npx @careerchain/stdd --help --lang en
`,
  error: "エラー",
  unknownCommand: (command) => `不明なコマンド "${command}"`,
  unknownAgent: (value) => `注意: 未知の --agent 値 "${value}"。both として扱います。`,
  unknownOption: (arg) => `注意: 未対応のオプションを無視します: ${arg}`,
  header: (version) => `stdd v${version}  現在のディレクトリに STDD を導入します`,
  target: "対象",
  agents: "エージェント",
  installed: "STDD を導入しました",
  action: {
    created: "作成",
    overwritten: "更新",
    merged: "マージ（既存に追記）",
    kept: "維持（既存を保持）",
    skipped: "スキップ（既存を保持）",
  },
  count: { created: "新規", updated: "更新", removed: "削除", conflict: "衝突回避", modified: "保持", none: "変更なし" },
  from: "由来",
  ruleInjection: "spec-first ルール注入",
  artifactLanguage: "成果物の言語",
  changeLanguage: "変更",
  untranslated: (language) => `${language} 版がまだ無いため、日本語版を置いたファイル:`,
  conflicts: "既存ファイルと衝突したため STDD 版を入れていません（手動確認を推奨）:",
  kept: "編集済み（tailoring）の STDD ファイルは保持しました（最新化は --force）:",
  modelsApplied: "agent のモデルと effort（.stdd.config.yml の models.agents・models.effort。Claude のみ）",
  modelsUnknown: "models.agents・models.effort に配布物に無い agent があります（無視しました）",
  deletedDetected: (file) => `削除された配布物を検出したので、復活させずに ${file} へ記録しました:`,
  restore: "戻すときは",
  exclusions: (file) => `除外の記録（${file}）`,
  nextSteps: "次の手順:",
  steps: {
    config: ".stdd.config.yml の apps[].path / commands.* を実環境に合わせて調整",
    claude: "claude を起動",
    codex: "codex を起動",
    codexHooks: "Codex で spec-first フックを有効化: /hooks で .codex/hooks.json を trust する",
    start: "「STDD を導入して」と伝える  # 新規/既存を自動判定して進めます",
  },
  docs: `ドキュメント: ${REPO}/blob/main/README.ja.md`,
};

const en: Messages = {
  lang: "en",
  help: (version) => `
  stdd v${version}  STDD (Spec and Test Driven Development) installer

  Usage:
    npx @careerchain/stdd init [options]    Install STDD in the current directory (new or existing project)

  Options:
    --agent <claude|codex|both>  Agent views to install (default: both)
    --name <name>   project.name in .stdd.config.yml (default: directory name)
    --lang <ja|en>  Language of templates, artifacts and this output (default: project.language in the existing config, otherwise ja)
    --force         Also overwrite tailored (edited) STDD files with the latest version
    --exclude <kind>:<name>  Do not install a skill / agent / hook (recorded, so rerunning does not restore it)
    --include <kind>:<name>  Remove from the exclusion record and install again (kind is skill / agent / hook)
    --yes, -y       Skip prompts and use the defaults
    --help, -h      Show this help
    --version, -v   Show the version

  After installation:
    1. Start claude or codex
    2. Say "Set up STDD"
       -> It detects whether the project is new or existing and starts the right skill
`,
  error: "Error",
  unknownCommand: (command) => `Unknown command "${command}"`,
  unknownAgent: (value) => `Note: unknown --agent value "${value}". Using both.`,
  unknownOption: (arg) => `Note: ignoring unsupported option: ${arg}`,
  header: (version) => `stdd v${version}  Installing STDD in the current directory`,
  target: "Target",
  agents: "Agents",
  installed: "STDD installed",
  action: {
    created: "created",
    overwritten: "updated",
    merged: "merged (added to the existing file)",
    kept: "kept (existing file unchanged)",
    skipped: "skipped (existing file unchanged)",
  },
  count: { created: "new", updated: "updated", removed: "removed", conflict: "conflicts avoided", modified: "kept", none: "no changes" },
  from: "recorded in",
  ruleInjection: "spec-first rule injected",
  artifactLanguage: "Artifact language",
  changeLanguage: "to change",
  untranslated: (language) => `No ${language} version yet, so the Japanese version was installed for:`,
  conflicts: "Not installed because a file already exists there (please check by hand):",
  kept: "Kept edited (tailored) STDD files (use --force to update them):",
  modelsApplied: "Agent models and effort (models.agents and models.effort in .stdd.config.yml; Claude only)",
  modelsUnknown: "models.agents / models.effort name agents that are not distributed (ignored)",
  deletedDetected: (file) => `Detected deleted STDD components. They were not restored and are recorded in ${file}:`,
  restore: "To restore one",
  exclusions: (file) => `Excluded (${file})`,
  nextSteps: "Next steps:",
  steps: {
    config: "Adjust apps[].path / commands.* in .stdd.config.yml to your environment",
    claude: "Start claude",
    codex: "Start codex",
    codexHooks: "Enable the spec-first hook in Codex: trust .codex/hooks.json with /hooks",
    start: 'Say "Set up STDD"  # detects whether the project is new or existing',
  },
  docs: `Documentation: ${REPO}`,
};

export const MESSAGES: Record<Language, Messages> = { ja, en };
