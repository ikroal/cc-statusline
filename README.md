# cc-statusline

> A three-line status line for Claude Code — see model, context, tokens,
> rate limits, and cost at a glance, every turn.

<p align="center">
  <img src="assets/screenshot.png" alt="cc-statusline preview" width="760">
</p>

## What it shows

```
claude-sonnet-4-6  ~/projects/my-app  (main)
ctx [########------------] 40%  |  in:12.3k out:2.1k /200k  |  ⏱ 03:21
5h:12%⏳04:20  7d:34%⏳Sat  |  cost $0.1234  |  cache +5k read:12k
```

- **Line 1** — model · cwd · git branch
- **Line 2** — context bar · token counts (in / out / limit) · session duration
- **Line 3** — rate limits (5h / 7d with reset countdown) · session cost · prompt-cache activity

Color thresholds: green < 50%, yellow 50–79%, red ≥ 80%.

## Install

```bash
tar xzf cc-statusline.tar.gz
cd cc-statusline
./install.sh
```

Or clone directly:

```bash
git clone https://github.com/ikroal/cc-statusline.git
cd cc-statusline
./install.sh
```

The installer:

- copies `statusline-command.sh` to `$CLAUDE_CONFIG_DIR/statusline-command.sh` (default `~/.claude/`)
- merges a `statusLine` entry into `settings.json` via `jq` — other keys (`permissions`, `enabledPlugins`, `env`, …) are preserved

Override the target directory: `CLAUDE_CONFIG_DIR=/path ./install.sh`

Open a new Claude Code session to see the status line.

## Requirements

- `jq` — required (installer aborts without it)
- `git` — optional, used for the branch name on line 1
- `awk`, `date`, `bash` — standard on macOS and Linux

## Uninstall

```bash
rm ~/.claude/statusline-command.sh
# then edit ~/.claude/settings.json and delete the "statusLine" key
```

## License

MIT — see [LICENSE](LICENSE).
