# STDD configuration
# JSON Schema: https://raw.githubusercontent.com/careerchain-ys/stdd/main/packages/core/schema/.stdd.config.schema.json
# yaml-language-server: $schema=https://raw.githubusercontent.com/careerchain-ys/stdd/main/packages/core/schema/.stdd.config.schema.json

version: 1

project:
  name: "{{project.name}}"
  language: "en"
  primary_branch: "main"

apps:
  - id: app
    path: "."
    # port: 3000   # Dev server port. Used to build URLs when QA checks behavior through Playwright MCP

commands:
  # Replace these to match your stack (STDD is stack-agnostic). Examples:
  #   Node/TS:  typecheck: "npx tsc --noEmit"  test: "npm test"            build: "npm run build"
  #   Python:   typecheck: "mypy ."            test: "pytest"             build: ""
  #   Rails:    typecheck: ""                  test: "bin/rails test"     build: ""
  typecheck: "npx tsc --noEmit"
  test: "npm test"
  build: "npm run build"
  # dev: "npm run dev"   # Optional. When set, QA checks behavior in a browser (Playwright MCP); otherwise that step is skipped

docs:
  # Lineup of technical specs (packages/core/docs/spec-lineup.md).
  #   layered: separates the backend (API_DESIGN / API_TEST_DESIGN) from the frontend (SCREEN_DESIGN / SCREEN_TEST_DESIGN)
  #            and collects feature-wide coverage in TEST_DESIGN. For an API-only or screen-only project, delete the other two lines
  #   single : two documents per feature, TECH_DESIGN and TEST_PLAN (write tech_design / test_plan in layout)
  lineup: "layered"
  layout:
    requirements: "docs/{{feature_path}}/REQUIREMENTS.md"
    api_design: "docs/{{feature_path}}/API_DESIGN.md"
    api_test_design: "docs/{{feature_path}}/API_TEST_DESIGN.md"
    screen_design: "docs/{{feature_path}}/SCREEN_DESIGN.md"
    screen_test_design: "docs/{{feature_path}}/SCREEN_TEST_DESIGN.md"
    test_design: "docs/{{feature_path}}/TEST_DESIGN.md"
    plan: "docs/{{feature_path}}/plans/{{date}}.md"
  # Vocabulary of the check for copied facts (skills/documenting-requirements/scripts/state-claims.sh). Set only to change the defaults.
  # state_claims:
  #   nouns: ["features", "screens", "tables"]     # Nouns for deliverables counted in phrases such as "12 screens"
  #   words: ["not yet written", "implemented"]    # Words that assert the status of another document

# Response code scheme (skills/documenting-tech-specs/guides/response-codes.md). The meaning of each band and "one branch, one code" are fixed.
# Set only to change the feature code format or the list of common codes.
# response_codes:
#   feature_code_pattern: "^[A-Z]{3,4}$"
#   common_codes:
#     - { name: VALIDATION_ERROR, code: "1800", http: 422 }

workflow:
  branch_prefix: "claude/"
  enforce_spec_first: "warn"   # off | warn | block — PreToolUse hook that prompts for Spec → test → implementation order on edits
  # The next settings also take off | warn | block. Before blocking operations, use warn to check for false positives
  enforce_agent_scope: "warn"     # Restricts file writes and shell use by reviewer subagents
  enforce_worktree_lock: "warn"   # Checks a subagent's working location against the declared worktree
  enforce_test_scope: "warn"      # Reports full runs of commands.test that do not narrow the target
  enforce_review_gate: "warn"     # Checks the three pre-PR review conditions right before gh pr create
  worktree:
    enabled: false
  devcontainer:
    enabled: false

# ID-based traceability audit (tracks requirements ⇄ design ⇄ tests ⇄ implementation by UC/FL IDs).
# Adjust scan.tests / scan.impl to your stack, then enable it.
# traceability:
#   enabled: true
#   enforce: "warn"            # off | warn | block (use block to stop pre-push when there are gaps)
#   require_impl_annotation: false
#   patterns:
#     # Count as tests only the IDs placed at the start of a test name (e.g. it('[AT-03] [UC-orders-01] rejects when out of stock'))
#     test_tag: '\([[:space:]]*.(\[[A-Z]+-[0-9]+\] *)?\[((UC|FL)-[a-z0-9]+-[0-9]+)\]'
#   scan:
#     tests:
#       - "**/*.test.*"
#       - "e2e/**/*.spec.*"
#     impl:
#       - "src/**"
#   # Contract code (schemas and types decided before implementation and reviewed as Spec). Default: the @stdd-contract annotation in the file
#   contract:
#     declaration: "annotation"   # annotation | glob | both
#     globs:
#       - "src/schema/**"

# Collecting development feedback (packages/core/docs/feedback-loop.md).
# Process problems are filed as GitHub issues before a PR is created (recording-dev-feedback),
# and process telemetry is posted as a comment on each PR (create-pr). Requires the gh command.
# All values are defaults, so you can omit any you do not change.
feedback:
  enabled: true
  labels:
    base: "dev-feedback"
    priority_high: "priority:high"
    priority_medium: "priority:medium"
    category_prefix: "category:"
  max_issues_per_pr: 5        # Maximum number of issues one PR may file
  stale_days: 14              # A priority:medium issue idle for this many days becomes a candidate for deferral
  recurrence_to_high: 2       # Raise to priority:high once recurrence comments reach this number
  registry: "docs/process/improvement-registry.md"

telemetry:
  enabled: true

# Pre-PR review (packages/core/docs/review-process.md). Used to decide which reviewers run and the kind and scope of findings.
# Everything is optional; omitted values use the script defaults. Values are extended regular expressions (triggers also accept always / never).
# review:
#   harness_paths: '^(\.claude|\.agents|\.codex|\.stdd)/|^(AGENTS|CLAUDE)\.md$|^\.stdd\.config\.yml$'
#   global_paths: '(^|/)docs/common/|(^|/)(shared|common)/'
#   global_words: 'authentication|authorization|permission|tenant'
#   max_rounds: 3             # Maximum number of rounds. Going beyond it needs the user's decision (round start --beyond-limit)
#   triggers:
#     test: '(^|/)(tests?|__tests__|e2e)/|[._-](test|spec)\.[A-Za-z0-9]+$'
#     code: '^src/'

# Emergency mode (packages/core/docs/work-modes-and-limits.md). Entered only when the user explicitly asks for it.
# It makes role separation, review rounds, and passing quality gates optional (Spec → test → implementation order still applies).
# All values are defaults, so you can omit any you do not change.
emergency_mode:
  enabled: true
  request_ttl_minutes: 120    # How long a user's request can be used for a declaration (minutes)

# Which model each subagent and skill uses (packages/core/docs/model-selection.md). Claude Code only.
# Values are model aliases (inherit / opus / sonnet / haiku / fable), not model IDs. effort takes a level.
# Agents default to opus. Run stdd init again after changing this. The main conversation default is model in .claude/settings.json.
# models:
#   agents:
#     qa-engineer: sonnet     # Example: lower it to favor speed
#   effort:
#     code-reviewer: high     # Example: when output is shallow, raise effort before adding instructions (low to max)
#   mechanical: haiku         # Model for mechanical work delegated to a subagent (default: haiku)

plugins: []
