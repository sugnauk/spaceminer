# Patch notes

Every pull request adds one small file here named after its topic, for example `changes/colony-budgets.md`:

```
bump: patch
- Colonies can now keep a share of their taxes as a budget.
```

- `bump: patch` is for a small change or fix. `bump: minor` is for a stage or a new feature.
- Write one short line per change a player would notice.
- Don't edit the version number or CHANGELOG.md by hand. When the pull request merges, CI (`.github/workflows/release.yml`) bumps `application/config/version`, adds the notes to CHANGELOG.md, tags the release, publishes a GitHub release and redeploys the web build. The game shows the version on the title screen.
