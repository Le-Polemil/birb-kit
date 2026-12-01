# birb-kit

Personal CLI toolkit.

## Install

```bash
brew install Le-Polemil/tools/birb-kit
```

Or manually:

```bash
git clone https://github.com/Le-Polemil/birb-kit.git
cd birb-kit
make install
```

Upgrade a Homebrew install with `brew update && brew upgrade birb-kit`, a
manual one with `git pull && make install` from the clone.

Don't keep both. `make install` writes plain files to `/usr/local` (with
`sudo` there), and an older copy there can shadow — or block — the Homebrew
one. To switch to Homebrew, run `sudo make uninstall` from the clone first,
then check `type -a birb` lists a single path.

`birb --version` prints the latest `v*` tag the install was built from (e.g.
`v0.4.7`, or `v0.4.7-2-gabc1234` past it), or `(unknown version)` when no tag
information reached it.

## Commands

| Command | Description |
|---|---|
| `birb merge <PR>`  | Merge GitHub PRs locally with clean commit messages |
| `birb review <PR>` | AI-powered PR review via local Claude Code |

## Requirements

- `gh` (GitHub CLI)
- `git`
- `jq`
- `claude` (Claude Code CLI) — only for `birb review`

## Usage

```bash
birb merge 42                    # Merge PR #42 into its base branch
birb merge 42 --switch=main      # Merge into a different branch
birb merge 42 --no-commit        # Merge without committing
birb merge 42 --force-squash     # Force squash even with multiple authors

birb merge 42 --dry-run          # Preview every mutating command
birb merge 42 --no-push          # Skip pushing branch + tag
birb merge 42 --no-delete        # Keep the head branch; stacked PRs stay on it
birb merge 42 --no-close-pr      # Skip closing the PR on GitHub
birb merge 42 --no-close-issue   # Skip closing any linked issue
birb merge 42 --no-project-update # Skip moving the project item to "Done"

# Pre-answer the prompts (scriptable / non-interactive)
birb merge 42 --yes                       # Take the default on every prompt
birb merge 42 -y --type=feat --bump=patch # …and pick type + version bump
birb merge 42 -y --feat --patch           # Same, with the shorthand flags
birb merge 42 -y --no-squash --no-tag     # Merge commit, no tag
birb merge 42 --labels='+ready,-wip'      # Apply labels without prompting
```

`--yes` (alias `--accept-default`) answers each remaining prompt with the
default shown in its hint: no type prefix, labels untouched, no version bump,
squash, keep the project-item preselection, thank the author. `--type`,
`--bump`, `--squash`/`--no-squash`, `--tag`/`--no-tag` and `--labels` override
individual prompts and work with or without `--yes` — pass them alone and the
other prompts still ask.

Shorthands: `--patch` / `--minor` / `--major` stand for `--bump=<level>`, and
every commit type has its own flag (`--feat`, `--fix`, `--chore`, `--docs`, …)
standing for `--type=<type>`. When the same prompt is answered twice, the last
flag wins.

The version to bump comes from `package.json`, `composer.json`, a `VERSION`
file, or else the latest plain `vX.Y.Z` (or `X.Y.Z`) git tag. Per-package tags
of a monorepo (`learn-v0.2.0`) are not bumped: with only those, the step says
so and skips — tag such releases by hand.

```bash
birb review 42                       # Review PR #42 (senior-engineer persona)
birb review 42 --persona=security    # security / perf / ux / senior
birb review 42 --checkout            # Check out the PR branch locally first
```

## `birb merge` end-to-end flow

After the local squash / merge commit + version bump, `birb merge` wraps the
PR up remotely:

1. **Push** `<target_branch>` to the remote, then push the new tag explicitly
   (the script's tags are lightweight, so `--follow-tags` won't carry them).
2. **Close the PR** with a comment of the form
   `Squash-merged into \`main\` as <sha> (<tag>).` and delete the head branch
   when the PR head lives in the same repo (not a fork).
3. **Close any linked issue** referenced in the PR body via a GitHub closing
   keyword (`Closes #N`, `Fixes #N`, `Resolves #N` and their variants), with
   `--reason completed` and a comment linking back to the merge.
4. **Move the linked project item to "Done"** — asks the PR and each
   closing-keyword issue for its project items in a single GraphQL query
   (~1 point, only open projects owned by the repo owner), then resolves the `Status` field id and `Done` option id by case-
   insensitive name match. Project board updates need the `project` OAuth
   scope; grant it with `gh auth refresh -s project,read:project`.
5. **Thank the author** (interactive, optional).

Every step is idempotent and skippable:

- `--dry-run` prints each command and changes nothing.
- `--no-push` / `--no-close-pr` / `--no-close-issue` / `--no-project-update`
  disable individual steps.
- `--no-delete` (alias `--keep-branch`) keeps the PR's head branch after the
  merge. PRs stacked on that branch are left alone: not re-targeted to the
  merged PR's base, not rebased. PRs already based on the target that carry
  the merged commits are still replayed.
- An already-closed PR, an already-closed issue, or a project item that has
  no matching entry is reported as skipped rather than failing the run.
- Push failure aborts the run (every subsequent step depends on origin
  having the merge). PR close, issue close, and project board failures are
  logged as warnings and the run continues.

The final summary prints what landed: merge SHA, tag, what was pushed, PR
close status, closed/skipped/failed issues, project board moves, dependent
branches replayed, and thank-you status.

## Stacked PRs and the squash phantom conflict

A squash-merge rebuilds the PR's changes as one new commit that is an
ancestor of nothing. Any branch still holding the *original* commits now
shares no recent ancestor with the target, so git compares both sides from
before the squash and reports the same lines edited twice — a conflict on
identical content. `birb merge` handles this on two fronts:

- **Before the merge**, it finds every dependent branch and replays it after
  the merge with `git rebase --onto <target> <merged head sha>`, then
  force-pushes (`--force-with-lease`). Dependents are found two ways:
  by base ref (PRs stacked directly on the merged head) *and* by history
  containment — an open PR already based on the target branch whose head
  still contains the merged commits. The second case is the one that bites:
  once a dependent's base has been re-pointed (manually, or by an earlier
  `birb merge` further down the stack) it stops looking stacked while still
  carrying the commits, and nothing replays it. The conflict then surfaces
  on *its* merge, long after the run that caused it.
- **When `gh pr merge` refuses**, it reads the real `mergeable_state` instead
  of guessing. For `dirty` it looks for a recently squash-merged PR whose
  pre-merge head is still in this branch's history, names it, prints the
  exact recovery command, and offers to run it and retry the merge.
  `blocked`, `behind`, `draft` and `unknown` each get their own message.

Deeper stacks still need care: rebasing a dependent rewrites *its* head, so
anything stacked on **that** branch is left behind and must be replayed in
turn. `birb merge` replays one level per run.

A branch in a fork is never force-pushed — it's reported so its owner can
rebase.

## Manual verification

`make test` covers the version-bump step (which tag is read, how it is
bumped). The rest needs GitHub; to exercise it safely, use a throwaway PR in
a personal repo:

| Scenario | Command | Expected |
|---|---|---|
| Preview only, no state change | `birb merge <N> --dry-run` | Every push / `gh ...` call printed as `[dry-run] …`. Working tree, remote, PR all unchanged. |
| Push but skip remote closes | `birb merge <N> --no-close-pr --no-close-issue --no-project-update` | Branch + tag pushed; PR still open; summary shows "skipped" for the rest. |
| PR with no `Closes #N` keyword | merge a PR whose body has no closing keyword | "No linked issue keyword found in PR body. Skipping." in the close-issue section. |
| Repo with no GitHub Project | run in a repo whose owner has no project | "No projects found for `<owner>`. Skipping." |
| Missing `project` OAuth scope | revoke project scope, then run | "Could not list projects for `<owner>` (missing 'project' scope?). Skipping." with the `gh auth refresh` hint. |
| Fork PR | merge a PR opened from a fork | PR closes **without** `--delete-branch` (gh doesn't try to delete the fork's branch). |
| Idempotent rerun | run twice in a row on the same PR | Second run reports "PR #N already merged on GitHub", "Issue #N already closed", and the project item update is a no-op. |
| Keep head branch | PR B stacked on PR A, `birb merge A --no-delete` | A merged, its branch still on the remote; B still based on A's branch, untouched; summary shows "Head branch: kept". |
| Stacked dependent | PR B stacked on PR A, merge A | B re-targeted, replayed onto the target, force-pushed; summary shows "re-targeted + rebased". |
| Dependent already re-pointed | B's base set to `main` by hand, then merge A | B is still found (its head contains A's commits) and replayed; summary shows "rebased (carried these commits)". |
| Phantom conflict on merge | merge a PR whose head carries a squash-merged PR's commits | Diagnosis names the culprit PR, prints the `git rebase --onto` command, offers to run it, then retries the merge. |
| Happy path | `birb merge <N>` end-to-end | Summary shows push ✔, PR closed ✔, issue closed ✔, project item moved ✔, thank-you posted ✔. |


## Releasing

A release is a `vX.Y.Z` git tag. The Homebrew formula lives in a separate
tap, [Le-Polemil/homebrew-tools](https://github.com/Le-Polemil/homebrew-tools)
(`Formula/birb-kit.rb`), and points at that tag's GitHub tarball — nothing
reaches `brew` users until the formula is bumped.

1. **Merge and tag** with birb itself. The repo has no version file, so the
   version comes from the latest tag; the bump flag picks the next one, and
   `birb merge` creates and pushes the tag:

   ```bash
   birb merge <PR> --feat --minor   # v0.4.7 → v0.5.0
   birb merge <PR> --fix --patch    # v0.4.7 → v0.4.8
   ```

   Check the tag really exists before going on — the formula URL 404s
   otherwise:

   ```bash
   git ls-remote --tags origin | tail -3
   ```

2. **Bump the formula.** This opens a PR on the tap with the new `url` and
   its `sha256`:

   ```bash
   brew bump-formula-pr --url=https://github.com/Le-Polemil/birb-kit/archive/refs/tags/vX.Y.Z.tar.gz Le-Polemil/tools/birb-kit
   ```

   Or edit `url` and `sha256` by hand, getting the checksum with:

   ```bash
   curl -sL https://github.com/Le-Polemil/birb-kit/archive/refs/tags/vX.Y.Z.tar.gz | shasum -a 256
   ```

3. **Merge the tap PR**, then upgrade:

   ```bash
   brew update && brew upgrade birb-kit
   ```

   If `brew info le-polemil/tools/birb-kit` still shows the old version,
   pull the tap directly:
   `git -C "$(brew --repository le-polemil/tools)" pull`.

4. **Verify:**

   ```bash
   birb --version
   ```

   The version reaches the tarball through `export-subst` (see
   `.gitattributes`), which fills the `$Format:…$` placeholder in `bin/birb`
   when GitHub builds the archive.
