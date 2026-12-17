# Security and privacy

Please use GitHub's private vulnerability reporting feature for security
issues. If the feature is unavailable, contact the maintainer privately.
Never include credentials, account details, unredacted screenshots or a real
OpenCode database. A minimal, synthetic example is preferable.

## Trust boundaries

- The app runs the `claude`, `codex` and `agy` tools it finds in fixed
  folders, such as `/opt/homebrew/bin`. Those tools use their own logins and
  contact their own services. Kvotvakt never reads the logins.
- It asks those tools only for usage figures and sends no prompt to a model.
- It opens OpenCode's SQLite database read-only and extracts message ids,
  times, token counts and recorded costs.
- It stores which tools are off and which limits it has warned about, in the
  app's preferences. It has no server, analytics or update check.
- Usage figures can reveal work patterns. Use `--demo` for screenshots.
