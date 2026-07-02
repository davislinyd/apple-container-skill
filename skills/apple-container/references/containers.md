# Container lifecycle — full reference

`run` and `create` share ~95% of their flags. `run` starts the container immediately (foreground unless `-d`); `create` builds the container but leaves it stopped — start it later with `container start`.

```bash
container run [<options>] <image> [<arguments> ...]
container create [<options>] <image> [<arguments> ...]
```

## Process options (`run`, `create`, `exec`)

| Flag | Meaning |
|---|---|
| `-e, --env <k=v>` | Set an env var (or just `key` to inherit from host). Repeatable. |
| `--env-file <path>` | Load `key=value` lines from a file (ignores `#` comments and blank lines). |
| `--gid <gid>` | Group ID for the process. |
| `-i, --interactive` | Keep stdin open even when not attached. |
| `-t, --tty` | Allocate a TTY. |
| `-u, --user <name\|uid[:gid]>` | User to run as. |
| `--uid <uid>` | User ID directly. |
| `--ulimit <type>=<soft>[:<hard>]` | Resource limit. (`run`/`create` only) |
| `-w, --workdir, --cwd <dir>` | Initial working directory. |

## Resource options (`run`, `create`)

| Flag | Meaning |
|---|---|
| `-c, --cpus <n>` | vCPUs for the container's VM (default: 4). |
| `-m, --memory <size>` | RAM, 1 MiB granularity, suffix K/M/G/T/P (default: 1g). |

## Management options (`run`, `create`)

| Flag | Meaning |
|---|---|
| `-a, --arch <arch>` | Architecture if the image is multi-arch (default: arm64). |
| `--cap-add <cap>` / `--cap-drop <cap>` | Add/drop a Linux capability (`CAP_NET_RAW`, `NET_RAW`, or `ALL` — case-insensitive, `CAP_` prefix optional). Adds are applied after drops. Repeatable. |
| `--cidfile <path>` | Write the container ID to a file. |
| `-d, --detach` | Run detached. |
| `--dns <ip>` / `--dns-domain <domain>` / `--dns-option <opt>` / `--dns-search <domain>` | DNS configuration. |
| `--entrypoint <cmd>` | Override the image entrypoint. |
| `--init` | Run a lightweight init as PID 1 that forwards signals and reaps zombies (useful since the app itself becomes PID 1 otherwise). |
| `--init-image <image>` | Custom init filesystem image (wraps `vminitd`) for boot-time customization — see "Custom init image" below. |
| `-k, --kernel <path>` | Custom kernel binary for this container. |
| `-l, --label <k=v>` | Metadata label. Repeatable. |
| `--mount <spec>` | `type=<>,source=<>,target=<>,readonly` — see Mount/volume format below. |
| `--name <name>` | Container ID/name. |
| `--network <spec>` | Attach to a network: `<name>[,mac=XX:XX:XX:XX:XX:XX][,mtu=VALUE]`. **macOS 26+ only** — errors on macOS 15. |
| `--no-dns` | Skip DNS configuration in the container. |
| `--os <os>` | OS if the image is multi-platform (default: linux). |
| `-p, --publish <spec>` | `[host-ip:]host-port:container-port[/protocol]` — see Port publish format below. |
| `--platform <os/arch[/variant]>` | Takes precedence over `--os`/`--arch`. |
| `--publish-socket <host_path:container_path>` | Publish a Unix socket to the host. |
| `--read-only` | Mount rootfs read-only. |
| `--rm, --remove` | Remove the container after it stops. **Does not remove anonymous volumes** — see networks-and-volumes.md. |
| `--rosetta` | Enable Rosetta translation in the container. |
| `--runtime` | Runtime handler (default: `container-runtime-linux`). |
| `--ssh` | Forward the macOS SSH agent socket in (equivalent to `-v "$SSH_AUTH_SOCK":/run/host-services/ssh-auth.sock -e SSH_AUTH_SOCK=/run/host-services/ssh-auth.sock`, auto-updated across host logins). |
| `--shm-size <size>` | Size of `/dev/shm`, e.g. `64M`, `1G`. |
| `--tmpfs <path>` | Add a tmpfs mount. |
| `-v, --volume <host:container>` | Bind mount / named volume. |
| `--virtualization` | Expose nested virtualization to the guest (requires M3+, macOS 15+, kernel with `CONFIG_KVM=y`; errors `unsupported: "nested virtualization is not supported on the platform"` otherwise). |

## Registry / progress / fetch options (`run`, `create`)

| Flag | Meaning |
|---|---|
| `--scheme auto\|http\|https` | Registry connection scheme. `auto` (default) uses HTTP for loopback, RFC1918 private ranges, or hosts ending in the configured local DNS domain; HTTPS otherwise. |
| `--progress auto\|none\|ansi\|plain\|color` | Progress display. |
| `--max-concurrent-downloads <n>` | Default 3. |

## Format specs

- **Port publish**: `[host-ip:]host-port:container-port[/protocol]`, protocol `tcp`/`udp` (case-insensitive). If the container has multiple network attachments, publishes go to the first network's interface. IPv6 loopback example: `-p '[::1]:8080:8000'`.
- **Mount**: `type=<bind|volume|tmpfs>,source=<>,target=<>,readonly` (or the simpler `-v host:container[:ro]` / `-v /path` for an anonymous volume / `-v name:container` for a named volume).
- **Network**: `<name>[,mac=XX:XX:XX:XX:XX:XX][,mtu=VALUE]`. Omit `mac` to get an auto-generated address with first nibble `f` (`fX:XX:XX:XX:XX:XX`) to minimize collision risk.
- **Default capability set**: `CAP_AUDIT_WRITE`, `CAP_CHOWN`, `CAP_DAC_OVERRIDE`, `CAP_FOWNER`, `CAP_FSETID`, `CAP_KILL`, `CAP_MKNOD`, `CAP_NET_BIND_SERVICE`, `CAP_NET_RAW`, `CAP_SETFCAP`, `CAP_SETGID`, `CAP_SETPCAP`, `CAP_SETUID`, `CAP_SYS_CHROOT`. Drop everything and re-add selectively: `container run --cap-drop ALL --cap-add SETUID --cap-add SETGID alpine id`.

## Custom init image

`--init-image` swaps in a custom `vminitd` wrapper for boot-time logic (daemons, eBPF filters, debugging) before the OCI container starts. Build one by wrapping the default binary in a Containerfile based on `ghcr.io/apple/containerization/vminit:<version>` (copy the real `vminitd` to `/sbin/vminitd.real`, replace `/sbin/vminitd` with your wrapper that eventually `exec`s it). Verify with `container logs --boot <id>`.

## Other lifecycle commands

**`container start [-a/--attach] [-i/--interactive] <id>`** — start a stopped container.

**`container stop [-a/--all] [-s/--signal <sig>] [-t/--time <secs>] [<ids> ...]`** — graceful stop (default `SIGTERM`, 5s before SIGKILL).

**`container kill [-a/--all] [-s/--signal <sig>] [<ids> ...]`** — immediate signal (default `KILL`), no graceful shutdown.

**`container delete (rm) [-a/--all] [-f/--force] [<ids> ...]`** — delete; `-f` force-deletes running containers.

**`container list (ls) [-a/--all] [--format json|table|yaml|toml] [-q/--quiet]`** — default shows running only; `-a` includes stopped.

**`container exec [-d/--detach] <process options> <id> <args...>`** — run a new process in a running container using the same process-option flags as `run`.

**`container logs [--boot] [-f/--follow] [-n <lines>] <id>`** — stdout/stderr by default; `--boot` shows the VM boot + init log instead.

**`container inspect <ids> ...`** — JSON detail (status, network, mounts, resources). No options.

**`container stats [--format json|table|yaml|toml] [--no-stream] [<ids> ...]`** — live `top`-style view (CPU %, memory, net I/O, block I/O, pid count) for all running containers, or the ones named. `--no-stream` for one snapshot.

**`container copy (cp) <source> <destination>`** — one side must be `container_id:path`; container must be running.
```bash
container cp ./config.json web:/etc/app/
container cp web:/var/log/app.log ./logs/
```

**`container export [-o <path>] <id>`** — export a **stopped** container's filesystem as a tar (stdout if no `-o`).

**`container prune`** — remove all stopped containers, reports space freed. No options.
