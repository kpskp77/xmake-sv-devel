# AGENTS.md


## Code style (before committing)

```bash
stylua <changed .xmake> # .stylua.toml
```

- Format only the files you changed.

## Docs and commits

- Code, comments, identifiers, test names and commit messages are English.
- Commits are Conventional Commits: `type(scope): subject`, one line, imperative-ish, no body unless
  a *why* is genuinely non-obvious. Types: `feat`, `fix`, `docs`, `chore`, `refactor`, `test`,
  `build`. Scopes: `core`, `task`, `event`, `sync`, `time`, `test`, `svdpi`, `systemc`, `api`,
  `docs`, `sv`, `build`, `release`.
- One topic per commit. Do not commit unless asked.