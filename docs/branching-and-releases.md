# Branching and Releases

Hyku follows a [GitLab Flow](https://docs.gitlab.com/ee/topics/gitlab_flow.html) branching model with three long-lived branches that map to environments.

```mermaid
flowchart LR
  F["feature branch"] -->|"PR, 1 approval"| M["main"]
  M -->|"auto-deploy"| T(["test"])
  M -->|"promotion PR"| S["staging"]
  S -->|"auto-deploy"| SE(["staging"])
  S -->|"drafts"| R1{{"vX.Y.Z prerelease"}}
  S -->|"promotion PR"| P["production"]
  P -->|"auto-deploy"| D(["demo"])
  P -->|"drafts"| R2{{"vX.Y.Z release"}}
  R2 -->|"a maintainer publishes"| I[/"release images"/]
  H["hotfix branch"] -.->|"PR"| S
  S -.->|"auto-merger PR"| M
  P -.->|"auto-merger PR"| S
```

Rectangles are branches, rounded boxes are the environments they deploy to, and hexagons are GitHub releases: tags plus notes, not branches. Solid arrows are the normal flow. Dashed arrows are a hotfix and the merge-down pull requests the auto-merger opens after it.

## Branches

| Branch | Environment | Auto-deploy |
|---|---|---|
| `main` | test | yes |
| `staging` | staging | yes |
| `production` | demo | yes |

Code flows in one direction: `main` -> `staging` -> `production`. Each promotion is a merge-forward PR. A push to any of the three branches runs Build Test Lint, and when it passes, the Deploy workflow rolls that branch out to its environment.

## Rules

- **Merge only.** Squash and rebase are disabled on all three branches. This keeps commit SHAs identical across branches so you can always tell whether a commit has reached a given environment.
- **Pull requests only.** No direct pushes to `main`, `staging` or `production`.
- **One approval** on every PR, including promotions.
- **Required labels.** Every PR needs one of `major-ver`, `minor-ver`, `patch-ver`, `dependencies` or `ignore-for-release`, so release notes categorize correctly. Promotion PRs usually take `ignore-for-release`.

## Promoting code

1. Open a PR from `main` into `staging` (or `staging` into `production`).
2. Get approval and merge. Do not squash.
3. The merge triggers CI, and on success the deploy workflow pushes to the matching environment automatically.

## Hotfixes

A fix that can't wait for the next promotion goes into the environment branch directly, so it ships without whatever `main` holds that isn't ready.

1. Branch from the environment branch: `git switch -c hotfix/<name> origin/staging`.
2. Open a PR into `staging`, label it `patch-ver`, and merge. Promote to `production` as usual.
3. The auto-merger opens merge-down PRs (`staging` -> `main`, and `production` -> `staging`). Review and merge them, so `main` never lacks a commit an environment has. Otherwise the next promotion reverts the fix.

Security updates branch from `production` instead; see [Dependency updates](#dependency-updates).

## Dependency updates

Every Monday morning Dependabot opens one grouped minor and patch PR against `production` per ecosystem (bundler, npm, GitHub Actions), plus one PR per major version. Security fixes are grouped into one PR per ecosystem whenever an alert is raised, any day of the week. Gems that track a git branch, such as `hyrax`, are bumped by hand.

A grouped minor or patch PR can merge straight to `production` once Build Test Lint is green, because the image build compiles the assets and runs `yarn install`. It reaches `main` through the auto-merger's merge-down PRs. For an npm group, also open a work with a file and confirm the viewer loads. Review a major version like any other change.

A security PR ships as a hotfix to `production`, so production gets the fix first and it flows down from there. Dependabot only opens security PRs against `main` (`target-branch` doesn't apply to them), so move it by hand:

1. Branch from `production` (`git switch -c hotfix/<name> origin/production`) and cherry-pick the Dependabot PR's commit.
2. Open a PR into `production`, label it `patch-ver`, and merge.
3. Merge the auto-merger's merge-down PRs (`production` -> `staging` -> `main`), then close the Dependabot PR.

## Releases

Release notes are drafted with [release-drafter](https://github.com/release-drafter/release-drafter). Nothing publishes on its own.

1. **Staging push: draft prerelease.** When code is merged into `staging`, release-drafter collects the PRs since the last release, groups them by label, and drafts a prerelease.
2. **Production push: draft release.** When code is merged into `production`, it drafts the stable release.
3. **Version bump.** Each draft run commits the resolved version to `config/initializers/version.rb` on that branch.
4. **Publish by hand.** A maintainer reviews the draft and publishes it. Publishing triggers the Release Images workflow, which tags the images `latest` (or `prerelease`).

### Labels and categories

| Label | Release category | Version bump |
|---|---|---|
| `major-ver` | Breaking Changes | major |
| `minor-ver` | New Features | minor |
| `patch-ver` | Bug Fixes | patch |
| `dependencies` | Dependencies | patch |
| any other label | Other Changes | patch |
| `ignore-for-release` | (excluded) | - |

If no version label is present, the default bump is `patch`.

`ignore-for-release` only keeps a PR out of the release notes and the version bump. The PR merges, deploys and gets promoted like any other, so it suits spec-only, CI and docs changes. A release whose PRs are all ignored is still drafted, with nothing listed under its changes.

## Knapsack repositories

Knapsack repositories (e.g. `notch8/hykuup_knapsack`, `notch8/utk_knapsack`) follow the same model with their own branch-to-environment mappings. Each knapsack maintains its own release version line independent of Hyku's version, documented in its README under **Deploying**.

A knapsack takes Hyku from Hyku's `production` branch, never `main`: its Hyku submodule follows `production`, so the knapsack's update pull request only opens when Hyku releases, and it lands on the knapsack's `main` like any other change. A knapsack that needs a Hyku fix before Hyku's next release gets it as a Hyku hotfix on `production` first.

Some knapsacks add client steps that Hyku doesn't have. For example, pals labels tickets `needs client review`, and the client approves each one on staging before the production promotion.
