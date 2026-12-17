<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/icon-dark.png">
    <img src="docs/icon.png" width="128" height="128" alt="Kvotvakt app icon">
  </picture>
</p>

<h1 align="center">Kvotvakt</h1>

<p align="center">
  A small macOS menu bar app that shows how much of your Claude Code, Codex and
  Antigravity limits you have used, and when they reset.
</p>

<p align="center">
  macOS 14+ · No dependencies · English and Swedish · MIT
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/menu-dark.png">
    <img src="docs/menu-light.png" width="340" alt="Kvotvakt panel with session and weekly limits for three tools and local OpenCode use, with example data">
  </picture>
</p>

## Features

- **Every limit in one place.** Session and weekly limits, with the time left until each one resets.
- **A meter per tool in the menu bar.** Each meter shows the limit closest to running out.
- **Notifications** when a limit reaches 80% and when it resets.
- **Only the tools you use.** Turn any tool off in Settings, and Kvotvakt stops reading it.
- **No logins or API keys.** The tools report their own limits, so Kvotvakt never reads your credentials.
- **Native and small.** SwiftUI with no third-party packages, and Liquid Glass controls on macOS 26 and later.

## Requirements

- macOS 14 or later. Kvotvakt is developed on macOS 27 and hasn't been tested on older versions.
- Xcode 26 or later to build.
- At least one of the supported tools, signed in with a subscription. API keys have no plan limits to show.

## Install

There is no prebuilt release, so build it from source:

```sh
git clone https://github.com/uxsmedjan/kvotvakt.git
cd kvotvakt
./build.sh --install
```

`--install` runs the tests, builds the app, copies it to `/Applications` and starts it. Click the meters in the menu bar to open the panel. To update, run `git pull --ff-only` and `./build.sh --install` again.

To see the interface with example data, quit Kvotvakt and run `open /Applications/Kvotvakt.app --args --demo`.

## Where the numbers come from

| Tool | Source |
| --- | --- |
| Claude Code | `claude -p /usage` |
| Codex | `account/rateLimits/read` from the local `codex app-server` |
| Antigravity | `agy usage --json`, in CLI 1.5.22 or later |
| OpenCode | `~/.local/share/opencode/opencode.db`, opened read-only |

Kvotvakt refreshes every five minutes, after wake and when you open the panel. It sends no prompts to a model. The tools contact their own services to look up your limits.

OpenCode has no documented way to read plan limits, so the app shows the tokens used on this Mac instead. Claude Code's limits come from a text report, so a change to its wording can break them.

For token history and estimated costs, see [Tokenvakt](https://github.com/uxsmedjan/tokenvakt).

## Development

`./build.sh` runs the tests and builds `build/Kvotvakt.app`. To add a tool, start in [`Provider.swift`](Sources/KvotvaktCore/Provider.swift). Please keep real usage data and account details out of issues and pull requests. See [security and privacy](SECURITY.md).

## License

[MIT](LICENSE) © 2026 uxsmedjan. Claude Code and Codex limits are read the way [tinytoken](https://github.com/junetic/tinytoken) does it. See [third-party notices](THIRD_PARTY_NOTICES.md).

Kvotvakt is independent. Anthropic, OpenAI, Google and the OpenCode project do not sponsor or endorse it.
