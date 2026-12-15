# Git conventions

## Branches

- Start from the current `main`. Use `<type>/<issue-number>-<short-description>` for issue work and `<type>/<short-description>` when there is no issue.
- Choose the prefix by purpose. Bug fixes always use `fix/`, including fixes that start with a regression test. Use `feat/`, `docs/`, `refactor/` or `test/` for other work. Omit author and tool names.
- Use lowercase English words separated by hyphens, for example `fix/12-align-taskbar-jump-lists`. Check the name before the first push and before opening a PR. GitHub keeps the original source branch name in a merged PR.
- After merging, sync `main` and verify that it contains the reviewed changes. Remove the local and remote topic branches only if no new work or open PR depends on them. For squash merges, compare the merged files with the reviewed head.

## Commit messages

Every commit in this repository must have exactly one English line in the form `type(scope): summary`. The scope is required. Omit the body, footers, trailers and generated attribution.

- Choose a lowercase type that describes the change. Use `feat` for new behavior, `fix` for corrections, `refactor` for behavior-preserving changes, `docs` for documentation and `test` for tests.
- Name the affected area in lowercase, using hyphens between words. Common scopes include `theme`, `config`, `installer`, `scripts`, `repo` and `agents`.
- Use one space after the colon. Start the summary with an imperative verb and omit the final period.

```text
feat(config): store DockLike settings in ~/.soppy/windows
fix(installer): preserve the original backup during upgrades
docs(agents): require scoped Conventional Commit titles
```

Before pushing, inspect the full messages with `git log --format=%B '@{upstream}..HEAD'`. On a new branch without an upstream, inspect `git log --format=%B HEAD`. Check merge, squash and revert messages too. Replace generated subjects and remove any extra lines before they enter the shared history.
