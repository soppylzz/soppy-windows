# Git commit messages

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
