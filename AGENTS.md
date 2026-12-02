# NixOS configuration

## Purpose and architecture

- Keep this root `AGENTS.md` as the canonical project guide. OpenCode V2 reads
  it directly; do not add a duplicate `CLAUDE.md` unless another supported
  project environment actually needs that compatibility entry point. Use
  nested instructions only for genuinely different subtree rules. Update this
  guide only when durable project facts or owner policies change; avoid
  duplicating global guidance.
- This repository is the Nix flake for MiguVT's NixOS machine. `flake.nix`
  defines the `nixos` x86_64-linux configuration and its inputs, outputs, and
  overlays; `configuration.nix` assembles the system modules.
- `modules/apps/` and `modules/gaming/` define user software, `modules/home/`
  contains Home Manager modules, and `modules/hardware/` and `modules/system/`
  define machine and operating-system settings. Local package definitions live
  in `pkgs/`.
- Home Manager is imported as a NixOS module. The flake is authoritative for
  this machine's configured behavior. The `docs/` submodule is the reference
  for Nix/NixOS/Flakes syntax and conventions when adding new constructs;
  existing repository patterns remain the guide for minimal changes.

## Change safely

- Distinguish advice, review/audit, and implementation requests. Do not edit
  for advice or review unless implementation is requested. Inspect `git status`
  before editing; preserve staged, unstaged, and untracked work, and do not
  reset, clean, stash, switch branches, or overwrite another change. Keep
  implementation within the request. Behavior changes require an explicit
  request or be strictly necessary; report unrelated deficiencies with an
  actionable recommendation instead of silently expanding scope.
- Put user applications in the appropriate `modules/apps/` or
  `modules/gaming/` module, Home Manager settings in `modules/home/`, and
  system settings in `modules/system/` or `modules/hardware/`. System tools
  belong in `modules/apps/cli.nix` or the established equivalent. Follow
  existing imports and module conventions. Preserve existing packages,
  services, drivers, and user workflows unless replacement/removal is
  requested. System-wide packages and unfree-package policy are managed in
  `configuration.nix`; new unfree packages must be explicitly allowed there.
  Use `pkgs.stable` only when the stable overlay is present and the task calls
  for it.
- Secrets use sops-nix. Never decrypt or print secret contents, read files
  under `secrets/`, or expose secret values in tool arguments or output. Refer
  to `config.sops.secrets.<name>.path`. Edit `secrets/` or `.sops.yaml` only
  on explicit request.
- Read `LOCAL.md` once before the first build or activation command in a
  session; its machine-specific command preferences override this file.
  `nh os test --dry` is the required configuration check. It dry-builds; it
  does not activate the system. Do not run `nh os switch`, `boot`, or
  non-dry `test` without an explicit request. Use raw `nixos-rebuild` only as
  the troubleshooting fallback documented in `LOCAL.md`.
- For every NixOS configuration change, run `nh os test --dry` from the flake
  root and report the actual result. If `flake.nix` changes, also run
  `nix flake check`; use the configured formatter when relevant, avoiding
  broad formatting that would alter unrelated dirty files. If a new file must
  be visible to flake evaluation, use `git add -N <path>` (intent-to-add, not
  staging its contents) before the check. Review the final diff and status.
- Update only the requested flake input with `nix flake update <input>` when
  an input bump is requested. Update all inputs only on explicit request.
  For a newly added input, use `nix flake lock` to add its lock entry without
  updating unrelated inputs. Do not commit or push unless explicitly
  requested.
- Commit messages, when requested, use
  `<type>(<theme>): <imperative message>` (Conventional Commits), consistent
  with recent history.

## Model routing (OpenCode Go allowance)

`opencode-go/*` is the paid Go subscription: one shared monthly allowance, where
each model's `go.monthly_usage.go` is the dollar spend equal to 100% of the
plan. `opencode/*` is Console: pay-as-you-go credits plus free promo IDs that
cost neither credits nor allowance. Run `/models` before pinning; both lists
change monthly. Console workspace enablement gates only `opencode/*` models;
`opencode-go/*` models work regardless of it.

Agent work is output-heavy (output costs 4x input, and reasoning tokens are
output), so rank models by output cost as a share of the plan, not sticker
price:

| Role | Model | Out %/1M |
| --- | --- | --- |
| default agent, build, plan, general | `opencode-go/deepseek-v4.1-flash#low` | 0.60 ($100) |
| explore | `opencode/deepseek-v4.1-flash-free#low` (paid twin `opencode-go/deepseek-v4.1-flash#low`) | 0 |
| title | `opencode-go/hy4-flash#none` | 0.28 ($100) |
| nix-reviewer, hard one-off escalation | `opencode-go/glm-5.3#high` | 2.20 ($200) |

The root `model` does not retain a variant in V2; the `#low`/`#none` effort lives
on the agent pins, so keep every selectable primary pinned. Pins apply to new
sessions: one already running keeps the model it was created with until you
change it with `/models`; editing config does not switch it.

Free IDs are safe only as follows:

| Free ID | Context | Privacy | Use for |
| --- | --- | --- | --- |
| `opencode/deepseek-v4.1-flash-free` | 200k/32k | ZDR, no training | non-secret work; explore |
| `opencode/mimo-v2.6-flash-free` | 200k/32k | feedback promo; no ZDR stated | non-sensitive bulk, drafts; paid twin `opencode-go/mimo-v2.6-flash` |
| `opencode/beam-free`, `opencode-go/beam-free` | 1M/131k | 30-day retention, no training, region-restricted | non-sensitive only |
| `opencode/hy4-flash-free` | 1M/65k | ZDR, no training | disabled in this workspace; enabling affects all members |

- Keep effort at `#low` on high-turn agents. Escalate one session, or pass
  `model` to one `subagent` call; never raise a default. `nix-reviewer` stays
  on `glm-5.3` because a same-family review is a weak gate.
- Never use `*-contributor*`, `iceman-free`, `big-pickle`,
  `tidepool-alpha-free`, `seaglass-alpha-free`, `flint-40b-free`, or
  `nemotron-3.5-*-free`: they retain or train on request data.
- Free promos expire without notice. Never make a `-free` ID the only path: keep
  the paid twin named beside it, and prefer the paid model above ~150k context
  (free windows can be 5x smaller). `hy4-flash` is an experiment: confine it to
  roles where a mistake is cheap.
- Avoid `deepseek-v4-pro`, `kimi-k3.1-pro`, `step-5`, `qwen4-max`, `grok-4.7`,
  `gemini-4-argon`, `kimi-k3`: 13-100% of the plan per 1M output.
- DeepSeek Flash charges 2x on weekdays 01:00-04:00 and 06:00-10:00 UTC. Avoid
  scheduling heavy runs in those windows instead of switching models.

## Evidence and workflow

- OpenCode uses the project-local `orchestrator` as its default primary
  (`default_agent` in `/etc/nixos/opencode.json`). Its profile owns planning,
  delegation, integration, verification, and reporting. The built-in `general`
  worker has broad host-tool access; delegate to it only when that trust/access
  is appropriate, otherwise keep one writer. Workers gather evidence and make
  bounded edits but do not run Nix builds; the orchestrator builds serially.
  Use `nix-reviewer` for independent NixOS/Home Manager review. It is read-only
  and cannot inspect hardware configuration or `secrets/`; provide the actual
  change/baseline in its task. Do not treat a prompt or profile as a sandbox.
  That config also gates irreversible actions (activation, push, reset,
  `sudo`, `sops`, editing `secrets/`) behind approval.
- The generated `modules/apps/ai.nix` config holds the authoritative pins; the
  project-local `/etc/nixos/opencode.json` adds `default_agent`, permissions,
  and MCP. Paid work uses the Go subscription; `-free` Console IDs are opt-in
  extras with paid twins documented above. The `local-llama` provider is kept
  for offline/private work only. Model selection still belongs to the session:
  new CLI sessions can select it with
  `opencode run --model opencode-go/deepseek-v4.1-flash#low --agent orchestrator`.
- For routine changes, locate the owning module, make the smallest supported
  edit, run the applicable checks above, and inspect the final diff. For
  hardware, runtime, or multi-module problems, establish the cause from
  relevant evidence before changing configuration; inspect runtime state only
  when the reported issue requires it.
- Reuse facts already established for the current checkout. Search/read only
  the relevant files and revisit them when the baseline or question changes.
  A successful dry-build proves evaluation/build behavior for its inputs, not
  runtime activation or service connectivity.
- Use `nixos-mcp` for current NixOS options, packages, channels, and related
  Nix data when available; use Context7 for external library/API behavior when
  it affects a change. Check the pinned version and actual configuration, and
  fall back to the local NixOS book and official upstream documentation when
  a live source is unavailable or does not resolve the question.
- For Nix syntax and module questions, consult the relevant chapter under
  `docs/docs/en/` when repository evidence is insufficient:
  `the-nix-language/`, `nixos-with-flakes/`, `nixpkgs/`,
  `nix-store/`, `best-practices/`, `development/`, `advanced-topics/`, or
  `faq/`. If the submodule is uninitialized and needed, initialize `docs`
  before consulting it. The `docs/` submodule has its own instructions;
  follow them for documentation work.
- Before work whose integration depends on remote state, verify the actual
  target, worker base, and current remote activity. Branch names and open
  merge requests do not reserve paths or prove semantic compatibility.
  Use authorized GitLab tools for relevant merge requests, decisions, and
  pipelines when available; otherwise state what remote coordination could
  not be checked. Preserve dirty work and coordinate one owner for shared
  modules/contracts. For concurrent writers, verify each worktree and base
  before writes; use separate worktrees when needed, serialize overlapping
  changes, and integrate contributions serially.
- Use deterministic tools or direct work for simple changes. For consequential
  or uncertain NixOS changes, semantic reviews, or audits (including audits
  without code changes), consider the `nix-reviewer` subagent. Provide the
  original request, exact baseline, and actual diff or current-scope evidence.
  It cannot run shell commands or edit files. The parent owns integration,
  resolves findings, and runs final checks. Accept delegated work only after
  receiving and inspecting its actual handoff; do not report completion while
  required work is pending or blocked. Choose models and tools that fit the
  uncertainty and impact; account for context, coordination, retries, and
  verification rather than optimizing invocation cost alone.
- Finish with the change made, behavior impact, checks actually run and their
  results, and any unresolved or out-of-scope finding. On failure, investigate
  the reported cause, preserve mandatory gates, and distinguish pre-existing
  failures from regressions when evidence permits. Do not report a blocked or
  unrun check as passing.
