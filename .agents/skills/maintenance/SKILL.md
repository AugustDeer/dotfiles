---
name: maintenance
description: Bring the dotfiles flake current — update inputs in coupled phases, update custom packages, catch breaking changes, verify by dry-run eval.
disable-model-invocation: true
---

# Maintenance

Update the dotfiles flake (`/home/adeer/dotfiles`) in phases, verifying after
each that the flake still evals. Guardrails live in the AGENTS.md files: never
activate, never commit, prose is the user's.

The eval gate for every phase:

```sh
nix build --dry-run .#nixosConfigurations.augustROG.config.system.build.toplevel
```

## Orchestration

Each phase runs as a subagent, passed the phase's text verbatim — subagents
start blank and do not see this conversation. The main agent orchestrates: it
dispatches the phases in order (phase 3 is independent of the sweep and may run
concurrently with it), collects the phase reports, applies or reports breaking
changes from the sweep results, and writes the final report. Subagents cannot
ask the user questions: anything needing a decision comes back as a flag in the
phase report instead.

## Phase 1 — nixpkgs + home-manager

```sh
nix flake update nixpkgs home-manager
```

These two move together, always: home-manager follows nixpkgs, and
old-home-manager-on-new-nixpkgs is the most fragile intermediate state.

Complete when: the eval gate passes.

## Phase 2 — remaining inputs

```sh
nix flake update disko llm-agents flake-parts nix-index-database git-hooks treefmt-nix import-tree
```

Complete when: the eval gate passes.

## Breaking-change sweep

Dispatch one read-only subagent per input that moved, handing it the old and new
revs (from `git diff flake.lock`). A passing eval does not clear an input:
renames can keep evaling (GitHub redirects old repo names, option aliases warn
silently) while behavior drifts. Each subagent reports renamed/removed options
and changed defaults affecting this repo, and the changes are applied (or
reported, if ambiguous) before the next phase.

Delta sources:

| Input                                        | Read                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| -------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| nixpkgs                                      | The channel tarball mirrors `NixOS/nixpkgs` branch `nixos-unstable`. Rolling, so no rev-to-rev delta: read the release notes for the release in development — the highest-numbered `nixos/doc/manual/release-notes/rl-*.section.md` that isn't a stub (rl-2611 today) — reporting renames/removals for options this repo sets. Skip when the nixpkgs rev is unchanged from before the run: notes added upstream after the pinned rev don't affect the pinned tree until the rev moves, and any rev move re-triggers this sweep. Sweep anyway when an eval gate fails — then suspect a renamed package or unfree license name first (the unfree list is `config.allowUnfreePackages` in `flakeModules/nixpkgs.nix`). |
| home-manager                                 | `docs/release-notes.md` in the upstream repo, sections between the two revs.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| disko                                        | `CHANGELOG.md` in the upstream repo.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| flake-parts                                  | `CHANGELOG.md` in the upstream repo.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| git-hooks                                    | Rolling release. Upstream `CHANGELOG.md` is stale (ends 2019) — read the commit log between revs instead. Note: the flake-parts option namespace is `perSystem.pre-commit.*`; that is upstream's naming, not drift in this repo.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| treefmt-nix, nix-index-database, import-tree | Commit log between revs.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| llm-agents                                   | Daily automated updates; read the commit log between revs and `packages/omp/hashes.json` for the packaged version.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |

Complete when: every moved input has a delta read and every reported breaking
change is applied or listed in the final report.

## Phase 3 — custom packages

Run from the repo root (the updater scripts edit files by relative path):

| Package         | How                                                                                                                                                                                                                       |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `eden-nightly`  | `nix run .#eden-nightly.updateScript` — checks the nightly API, prefetches (hash verified), rewrites version+url+hash.                                                                                                    |
| `eglantine`     | No updater. Check GitHub releases (Eglantine-Community/Eglantine); on a new version, `nix store prefetch-file --hash-type sha256 --json <asset-url>` and rewrite `version`+`hash` (the URL is templated off the version). |
| `tern`          | Private waitlist distribution — no upstream to check. Leave alone; when the user supplies a new archive, the procedure is in the `requireFile` message in `packages/tern.nix`.                                            |
| `pixeloperator` | Frozen font. Skip.                                                                                                                                                                                                        |

Never change the kind of version a package tracks — do not step a stable release
up to a release candidate, or a release candidate up to a nightly build. A newer
version of a different kind is not an update: report it and leave the package
as-is unless the user says otherwise.

Complete when: each updater ran or reported up-to-date, and the eval gate
passes.

## Upstream promotion

For eden-nightly and eglantine, check the pinned nixpkgs for an upstream package
— search.nixos.org is a JavaScript app and returns no data to curl, so evaluate
the attribute directly:

```sh
nix eval --raw github:NixOS/nixpkgs/<pinned-rev>#<pkg>.version
```

If it resolves, compare its packaging against ours by reading
`pkgs/by-name/<ab>/<name>/package.nix` at the same rev — patches, wrappers,
version, license. Flag candidates in the report; never switch without approval.

Complete when: each checkable package is classified promoted-or-not, with the
packaging comparison for any promoted one.

## Finish

- Flag any input no longer referenced by the flake; removal needs approval.
- Flag documentation made false by any change (README, module `description`
  strings): name the file and quote the stale passage; never fix prose.
- `nix fmt` — global: it formats every dirty file, not just this maintenance's
  change-set. Check `git status` first, and report any file fmt touches outside
  `flake.lock` and the package files.
- Final eval gate.
- Report and stop, leaving the worktree uncommitted: per input old rev → new
  rev, per package old version → new version, breaking changes applied,
  promotion and pruning flags, documentation drift.
