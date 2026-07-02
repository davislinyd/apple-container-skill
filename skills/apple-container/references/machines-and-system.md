# Container machines & system service — full reference

## `container machine` (alias `m`) — persistent full-VM Linux environments

A container machine is not "one container running one app" — it's a persistent Linux environment booted from an OCI image, with your macOS username/home directory mapped in and the filesystem surviving stop/start. Use it when the user wants a Linux dev box, not a single-process container.

- **Edit on the Mac, build inside.** Your repo lives in `$HOME` on macOS and is mounted at `/Users/<username>` in the machine.
- **Real init system.** Images with `systemd` support `systemctl start <service>` for genuine background services (databases, etc.), not just a single foreground process.
- **One machine per target distro** — create `alpine`, `ubuntu`, `debian` machines side by side, each with the same mounted `$HOME`.

```bash
container machine create alpine:latest --name dev
container machine run -n dev whoami       # host username, not root
container machine run -n dev pwd          # /home/<you>, your Mac home mounted in
container machine run -n dev              # interactive shell
container machine set-default dev
container machine run                     # now defaults to dev
```

| Command | Key options |
|---|---|
| `create <image>` | `-n/--name`, `--set-default`, `--no-boot`, `--cpus`, `--memory` (default: half of host memory), `--home-mount ro\|rw\|none` (default rw), `--virtualization`, `--kernel <path>`, plus `-a/--arch`, `--os`, `--platform`, `--scheme`, `--progress`, `--max-concurrent-downloads` |
| `run [<exe>] [<args>...]` | `-n/--name`, `-d/--detach`, `--root` (run as root instead of matching host user), plus process options (`-e/--env`, `--gid`, `-i`, `-t`, `-u/--user`, `--uid`, `-w/--workdir`) |
| `list (ls)` | `--format json\|table`, `-q/--quiet` |
| `inspect [<id>]` | uses default if omitted |
| `set [-n <name>] <settings...>` | `cpus=<n>`, `memory=<size>`, `home-mount=ro\|rw\|none`, `virtualization=true\|false`, `kernel=<path>` (empty clears override) — **takes effect after next stop/start** |
| `set-default <id>` | — |
| `logs [--boot] [-f] [-n <lines>] [<id>]` | |
| `stop [<id>]` | uses default if omitted |
| `delete (rm) <id>` | deletes persistent storage too; set a new default afterward if needed |

```bash
container machine set -n dev cpus=4 memory=8G
container machine stop dev
container machine run -n dev -- nproc
```

**Nested virtualization**: requires Apple Silicon M3+, macOS 15+, and a kernel built with `CONFIG_KVM=y` (the default kernel lacks this).
```bash
container machine create --virtualization --kernel /path/to/vmlinux-kvm --name kvm-dev alpine:latest
container machine run -n kvm-dev -- ls -l /dev/kvm
```

**Bring your own machine image**: any image with `/sbin/init` works. Minimal systemd-enabled Ubuntu example:
```dockerfile
FROM ubuntu:24.04
ENV container container
RUN apt-get update && apt-get install -y dbus systemd openssh-server net-tools iproute2 iputils-ping curl wget vim-tiny man sudo && \
    apt-get clean && rm -rf /var/lib/apt/lists/* && yes | unminimize
RUN >/etc/machine-id && >/var/lib/dbus/machine-id
RUN systemctl set-default multi-user.target
RUN systemctl mask dev-hugepages.mount sys-fs-fuse-connections.mount systemd-update-utmp.service systemd-tmpfiles-setup.service console-getty.service
RUN systemctl disable networkd-dispatcher.service
```
```bash
container build -t local/ubuntu-machine:latest .
container machine create local/ubuntu-machine:latest --name ubuntu
```
Default first-boot provisioning creates a user matching the host account. To override, add an executable `/etc/machine/create-user.sh` to the image — it runs once as root on first boot with `CONTAINER_GID`, `CONTAINER_HOME`, `CONTAINER_MACHINE_ID`, `CONTAINER_UID`, `CONTAINER_USER` set.

## `container system` — service lifecycle & diagnostics

| Command | Key options |
|---|---|
| `start` | `-a/--app-root`, `--install-root`, `--log-root` (test/diagnostic only — no rotation/aggregation), `--enable-kernel-install`/`--disable-kernel-install` (default: prompt), `--timeout` |
| `stop` | `-p/--prefix` (default `com.apple.container.`) |
| `status` | `-p/--prefix`, `--format` |
| `version` | `--format json\|table\|yaml\|toml` — shows CLI + API server version/build/commit |
| `logs` | `-f/--follow`, `--last <Nm\|Nh\|Nd>` (default 5m) |
| `df` | `--format` — disk usage for images/containers/volumes |
| `dns create/delete/list` | see networks-and-volumes.md |
| `kernel set` | `--arch amd64\|arm64` (default arm64), `--binary <path>`, `--force`, `--recommended` (takes precedence over all other flags), `--tar <path-or-url>` |
| `property list (ls)` | `--format json\|toml` (default toml) — dumps effective `config.toml` |

```bash
container system logs | tail -8
container system df
container system property list
```

## `config.toml` (`~/.config/container/config.toml`)

All sections optional; omitted sections use built-in defaults.

| Section | Key | Default | Meaning |
|---|---|---|---|
| `[build]` | `rosetta` | `true` | Rosetta translation in the builder VM. |
| | `cpus` | `2` | Builder VM CPUs. |
| | `memory` | `"2048mb"` | Builder VM RAM. |
| | `image` | `ghcr.io/apple/container-builder-shim/builder:<tag>` | Builder image. |
| `[container]` | `cpus` | `4` | Default per-container CPUs (used when `--cpus` omitted). |
| | `memory` | `"1g"` | Default per-container RAM. |
| `[dns]` | `domain` | unset | Appended to container hostnames, e.g. `test` → `my-web-server.test`. |
| `[kernel]` | `binaryPath` | version-dependent | Path inside the downloaded kernel archive. |
| | `url` | version-dependent | Archive to download if no kernel installed. |
| `[network]` | `subnet` / `subnetv6` | unset (auto-allocated) | Default CIDR for new networks. |
| `[registry]` | `domain` | `"docker.io"` | Assumed registry when an image reference omits a host. |
| `[vminit]` | `image` | `ghcr.io/apple/containerization/vminit:<tag>` | Image used to boot container VMs. |
| `[plugin.<id>]` | plugin-defined | — | Namespaced per-plugin config; consult the specific plugin's docs. |

**MemorySize format**: quoted string, numeric + binary-unit suffix (`b`, `k`/`kb`/`kib`, `m`/`mb`/`mib`, `g`/`gb`/`gib`, `t`/`tb`/`tib`, `p`/`pb`/`pib`) — all binary (powers of 1024) even when written `mb`/`gb`. A bare integer parses as bytes. Values normalize on write, e.g. `"2g"` round-trips as `"2gb"`.

**CIDRv4/CIDRv6**: quoted CIDR string, e.g. `"192.168.100.0/24"` or `"fd00:abcd::/64"`; invalid values are rejected at load time.

Example — disable Rosetta for builds (force native arm64 output):
```toml
[build]
rosetta = false
```
