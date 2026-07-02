# Images, build & registry — full reference

## `container build [<options>] [<context-dir>]`

Builds an OCI image via BuildKit, run inside its own builder VM. Looks for `Dockerfile` first, then falls back to `Containerfile` if `-f` isn't given. Context dir defaults to `.`.

| Flag | Meaning |
|---|---|
| `-a, --arch <arch>` | Add an architecture to the build. Repeatable for multi-arch (`--arch arm64 --arch amd64`). |
| `--build-arg <k=v>` | Build-time variable. Repeatable. |
| `-c, --cpus <n>` | Builder VM CPUs for **this build** (default 2). |
| `--dns <ip>` / `--dns-domain` / `--dns-option` / `--dns-search` | DNS config for the build. |
| `-f, --file <path>` | Path to Dockerfile/Containerfile. |
| `-l, --label <k=v>` | Set a label. |
| `-m, --memory <size>` | Builder VM memory for this build (default 2048mb). |
| `--no-cache` | Disable build cache. |
| `-o, --output <type=oci\|tar\|local>[,dest=]` | Output format (default `type=oci`). |
| `--os <value>` | Add an OS type. |
| `--platform <os/arch[/variant]>` | Takes precedence over `--os`/`--arch`. |
| `--progress auto\|plain\|tty` | Progress display. |
| `--pull` | Pull latest base image. |
| `-q, --quiet` | Suppress build output. |
| `--secret <id=key[,env=VAR\|src=path]>` | Build-time secret. |
| `-t, --tag <name>` | Tag for the built image. Repeatable for multiple tags. |
| `--target <stage>` | Build only up to this stage. |
| `--vsock-port <port>` | Builder shim vsock port (default 8088). |

```bash
container build -t my-app:latest .
container build -f docker/Dockerfile.prod -t my-app:prod .
container build --build-arg NODE_VERSION=18 -t my-app .
container build --target production --no-cache -t my-app:prod .
container build -t my-app:latest -t my-app:v1.0.0 -t my-app:stable .
container build --arch arm64 --arch amd64 -t registry.example.com/me/web:latest .
```

Multi-arch note: an `amd64` variant runs under Rosetta translation when executed on Apple silicon (`container run --arch amd64 ...`), so `uname -a` correctly reports `x86_64` even though the host is arm64.

## `container image` subcommands

| Command | Key options | Notes |
|---|---|---|
| `list (ls)` | `--format json\|table\|yaml\|toml`, `-q/--quiet`, `-v/--verbose` | Local images. |
| `pull <ref>` | `--scheme`, `--progress`, `--max-concurrent-downloads`, `-a/--arch`, `--os`, `--platform` | |
| `push <ref>` | `--scheme`, `--progress`, `-a/--arch`, `--os`, `--platform` | |
| `save <refs...> -o <output>` | `-a/--arch`, `--os`, `--platform` | Export image(s) to a tar for offline transport. |
| `load -i <input>` | `-f/--force` (ignore invalid tar members) | Import from a tar created by `save`. |
| `tag <source> <target>` | — | Original reference is unaffected. |
| `delete (rm) [<images>...]` | `-a/--all`, `-f/--force` | Images referenced by running containers must have those containers removed first. |
| `prune` | `-a/--all` (else only dangling/untagged images) | Reclaims disk space. |
| `inspect <images>...` | — | JSON detail. |

```bash
container image inspect web-test | jq
container image list --format json --all | jq '.[] | select(.status == "running")'
```

## `container builder` (manages the BuildKit builder container)

| Command | Key options |
|---|---|
| `start` | `-c/--cpus` (default 2), `-m/--memory` (default 2048mb), `--dns*` |
| `status` | `--format`, `-q/--quiet` |
| `stop` | — |
| `delete (rm)` | `-f/--force` |

**Resizing the builder** requires a full restart — there's no live resize:
```bash
container builder stop
container builder delete
container builder start --cpus 8 --memory 32g
```

## `container registry` (auth + defaults)

| Command | Usage |
|---|---|
| `login <server>` | `--scheme`, `--password-stdin`, `-u/--username` |
| `logout <server>` | — |
| `list` | `--format`, `-q/--quiet` |

```bash
echo "$REGISTRY_TOKEN" | container registry login --username me --password-stdin registry.example.com
container registry logout registry.example.com
```

Default registry when an image reference omits a host is `docker.io` (configurable via `[registry] domain` in `config.toml` — see machines-and-system.md).
