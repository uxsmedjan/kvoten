# Kvotvakt

A macOS menu bar app that shows how much of your plan limits you have used in
Claude Code, Codex and Antigravity, and when they reset. It also shows local
token use in OpenCode.

Requires macOS 14 or later. The controls use Liquid Glass on macOS 26 and later.
The interface is in English and Swedish.

## Build

Requires Xcode 26 or later.

```sh
./build.sh
open build/Kvotvakt.app
```

Run `open build/Kvotvakt.app --args --demo` to see the interface with example data.

## Where the numbers come from

| Tool | Source |
| --- | --- |
| Claude Code | `claude -p /usage` |
| Codex | `account/rateLimits/read` from the local `codex app-server` |
| Antigravity | `agy usage --json` (CLI 1.5.22 or later) |
| OpenCode | `~/.local/share/opencode/opencode.db`, opened read-only |

Kvotvakt never reads your logins and sends no prompts to a model. The vendors'
tools contact their own services. OpenCode has no documented way to read plan
limits, so the app shows local token use instead.

Readings refresh every five minutes. The app notifies you when a limit reaches
80% and when it resets. Turn tools on or off in Settings. Kvotvakt doesn't read
tools that are off.

## License

[MIT](LICENSE). Inspired by [tinytoken](https://github.com/junetic/tinytoken)
(MIT), which uses the same approach to read Claude Code and Codex limits.
Not affiliated with Anthropic, OpenAI, Google or OpenCode.
