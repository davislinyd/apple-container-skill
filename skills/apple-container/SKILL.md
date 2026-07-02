---
name: apple-container
description: Operate Apple's container CLI (the `container` command) for building and running Linux containers as lightweight per-container VMs on Apple silicon Macs — Apple's native, open-source Docker alternative built on the Containerization Swift framework. Use when the user wants to run, build, stop, exec into, or inspect containers with the `container` CLI; pull/push/tag OCI images; manage container networks, volumes, or the BuildKit builder; work with `container machine` (full Linux VM environments); manage the container system service (`container system start/stop`); or asks about "Apple container", "apple/container", "containerization on macOS", or a "Docker alternative for Mac". Do not use for Docker Desktop, Docker CLI, Podman, OrbStack, colima, or Kubernetes questions unless the user explicitly mentions Apple's container tool.
---

# Apple Container

`container` is Apple's CLI for building and running Linux containers on Apple silicon Macs. It's written in Swift and built on the open-source [Containerization](https://github.com/apple/containerization) package. It consumes and produces standard OCI images, so anything you build, pull, or push works with Docker Hub, GHCR, or any other OCI-compatible registry — this is a different runtime, not a different image format.

## The one architectural fact that changes your advice

Docker runs all containers inside one shared Linux VM. `container` boots **a separate lightweight VM per container**. Keep this in mind before suggesting anything:

- Stronger isolation per container, but no shared kernel — container-to-container tricks that rely on a shared kernel namespace don't apply here.
- `--cpus`/`--memory` are real VM resource limits, not cgroup suggestions.
- Two containers on different `container network`s are fully isolated from each other (see Networks below) — this is normal, not a misconfiguration.
- `container machine` is the closest analog to "a Docker Desktop VM you can shell into": a persistent, full-boot Linux environment (with your macOS home directory mounted in) rather than a single-process container. Reach for it when the user wants a persistent dev box, not a container running one app.
- The macOS Virtualization framework only partially supports memory ballooning: a container started with `--memory 16g` may show only 2GB used in Activity Monitor. That's expected — memory freed inside the guest isn't always returned to the host. It is not a leak in the user's app.

## Prerequisite: start the service, every time

Nothing works until the background service is running:

```bash
container system start
```

This launches `container-apiserver` (via launchd) and, on first run, may prompt to install a default Linux kernel. If any `container` command fails with a connection error or hangs, **this is the first thing to check**:

```bash
container system status
```

Stop the service with `container system stop` before upgrading, downgrading, or uninstalling.

## Command groups

### Container lifecycle → `references/containers.md`
Run, stop, inspect, and interact with containers.
```bash
container run -it ubuntu:latest bash        # interactive
container run -d --name web -p 8080:80 nginx  # detached, port-published
container exec -it web sh                   # shell into a running container
container list --all                        # ls / ls -a
container logs -f web                       # follow logs
```
Full flag reference: `references/containers.md`

### Images & build → `references/images-and-build.md`
Build OCI images and manage the local image cache and BuildKit builder.
```bash
container build -t myapp:latest .
container image list
container image push myapp:latest
container builder start --cpus 8 --memory 32g   # bump build resources
```
Full flag reference: `references/images-and-build.md`

### Networks & volumes → `references/networks-and-volumes.md`
User-defined networks (**macOS 26+ only**) and persistent/anonymous volumes.
```bash
container network create foo --subnet 192.168.100.0/24
container volume create mydata --opt journal=ordered
container run -v mydata:/var/lib/data --network foo myimage
```
Full flag reference: `references/networks-and-volumes.md`

### Machines & system → `references/machines-and-system.md`
`container machine` (persistent full-VM dev environments) and `container system` (service lifecycle, kernel, config).
```bash
container machine create ubuntu:24.04 --name dev --set-default
container machine run                       # shell into the default machine
container system version
container system property list              # show effective config.toml values
```
Full flag reference: `references/machines-and-system.md`

## Common recipes

**Interactive shell in a throwaway container**
```bash
container run -it --rm ubuntu:latest bash
```

**Detached web server with a published port, then clean up**
```bash
container run -d --name web -p 8080:80 --rm nginx:latest
curl http://localhost:8080
container logs web
container stop web   # --rm means it's deleted automatically once stopped
```

**Build → tag → push**
```bash
container build -t registry.example.com/me/app:latest .
container image push registry.example.com/me/app:latest
# multi-arch:
container build --arch arm64 --arch amd64 -t registry.example.com/me/app:latest .
```

**Persistent volume + isolated network for a stateful service**
```bash
container network create backend-net --subnet 192.168.100.0/24
container volume create db-data --opt journal=ordered
container run -d --name db --network backend-net -v db-data:/var/lib/postgresql/data postgres:16
container run -it --rm --network backend-net alpine/curl curl http://db:5432   # only reachable from the same network
```

**Exec into a running container / copy files in and out**
```bash
container exec -it web sh
container cp ./config.json web:/etc/app/config.json
container cp web:/var/log/app.log ./app.log
```

**Container machine quickstart (persistent dev VM, not a single-app container)**
```bash
container machine create ubuntu:24.04 --name dev --set-default
container machine run             # interactive shell; your macOS $HOME is mounted at /Users/<you>
container machine run -- systemctl start postgresql   # real init system, real services
```

## Gotchas (full detail in `references/troubleshooting.md`)

- **macOS version gates features.** Full support requires macOS 26. On macOS 15: `container network` subcommands don't exist and `--network` on `run`/`create` errors out; containers can't reach each other over the virtual network at all; and there's a known first-boot subnet-mismatch failure mode. Don't recommend `container network` workflows to a user without first confirming macOS 26.
- **Anonymous volumes do NOT auto-cleanup with `--rm`**, unlike Docker. `container run -v /data alpine --rm` leaves an `anon-<uuid>` volume behind — clean up manually with `container volume prune` or `container volume rm`.
- **Upgrade/downgrade sequence**: `container system stop` → run `/usr/local/bin/update-container.sh` (or the signed installer package) → `container system start`.
- **Memory ballooning**: see the architecture note above — low Activity Monitor usage vs. `--memory` is expected, not a bug.
- **Nested virtualization** (`--virtualization`) requires Apple Silicon M3+, macOS 15+, and a kernel built with `CONFIG_KVM=y` — the default kernel doesn't have it. Expect `unsupported: "nested virtualization is not supported on the platform"` otherwise.

## Reference file index

- `references/containers.md` — full flag tables for `run`/`create`/`start`/`stop`/`kill`/`delete`/`list`/`exec`/`logs`/`inspect`/`stats`/`copy`/`export`/`prune`, plus port/mount/network format specs and the default capability set.
- `references/images-and-build.md` — `build`, `image` subcommands, `builder`, and `registry` login/logout.
- `references/networks-and-volumes.md` — `network` and `volume` subcommands, `system dns`, journal modes, anonymous volume cleanup.
- `references/machines-and-system.md` — `machine` subcommands, `system` subcommands, and the `config.toml` schema.
- `references/troubleshooting.md` — macOS 15 vs 26 capability matrix, service/log diagnosis, upgrade/downgrade, nested virtualization errors.
