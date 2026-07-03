# apple-container skill

An AI-agent skill for operating [Apple's `container` CLI](https://github.com/apple/container) — the tool for running Linux containers as lightweight per-container VMs on Apple silicon. Works with **Claude Code** and **Codex CLI**.

Not affiliated with or endorsed by Apple. This is a condensed, agent-oriented reference derived from the upstream project's own docs (`README.md`, `docs/command-reference.md`, `docs/how-to.md`, `docs/container-machine.md`, `docs/container-system-config.md`, `docs/technical-overview.md`), so an agent can operate `container` correctly without you having to paste docs into context yourself.

## What's included

- `skills/apple-container/SKILL.md` — architecture mental model (one VM per container, not a shared daemon), the `container system start` prerequisite, a command-group cheatsheet, and worked recipes (run, build+push, volumes+networks, exec, container machines).
- `skills/apple-container/references/` — full flag reference split by area: `containers.md`, `images-and-build.md`, `networks-and-volumes.md`, `machines-and-system.md`, `troubleshooting.md`.

## Install

### Claude Code

**Option A — plugin marketplace (recommended):**
```
/plugin marketplace add davislinyd/apple-container-skill
/plugin install apple-container@apple-container-skill
```

**Option B — manual copy:**
```bash
git clone https://github.com/davislinyd/apple-container-skill.git
mkdir -p ~/.claude/skills
cp -R apple-container-skill/skills/apple-container ~/.claude/skills/apple-container
```
> The `mkdir -p` matters most if this is your **first** Claude Code skill install — if `~/.claude/skills/` doesn't exist yet, `cp -R` treats it as a rename target and dumps the skill's files flat into `~/.claude/skills/` instead of nesting them under `~/.claude/skills/apple-container/`, which breaks skill discovery.

### Codex CLI

**Option A — ask Codex to install it** (uses the built-in `skill-installer` skill):
```
Install the skill from https://github.com/davislinyd/apple-container-skill/tree/main/skills/apple-container
```

**Option B — manual copy:**
```bash
git clone https://github.com/davislinyd/apple-container-skill.git
mkdir -p ~/.codex/skills
cp -R apple-container-skill/skills/apple-container ~/.codex/skills/apple-container
```
> Same reasoning as above: the `mkdir -p` mainly matters for a first-time Codex skill install, where `~/.codex/skills/` doesn't exist yet.

Restart Codex afterward to pick up the new skill.

### Both at once

```bash
curl -fsSL https://raw.githubusercontent.com/davislinyd/apple-container-skill/main/install.sh | bash
```
Detects `~/.claude` and `~/.codex` and installs into whichever exist.

## Updating

Re-run whichever install method you used (`/plugin marketplace update apple-container-skill` for Claude Code, or re-run the install script / skill-installer for Codex).

## License

MIT — see [LICENSE](LICENSE). Skill content is derived from Apple's [container](https://github.com/apple/container) project documentation, which has its own license.
