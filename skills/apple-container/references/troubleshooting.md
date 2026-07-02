# Troubleshooting & gotchas

## macOS 15 vs macOS 26 capability matrix

`container` targets macOS 26; macOS 15 is supported but with hard functional limits that will **not** be fixed for macOS 15 specifically (fixes only land if reproducible on macOS 26):

| Capability | macOS 15 | macOS 26 |
|---|---|---|
| Basic run/build/exec | Works | Works |
| Container-to-container networking | **Not possible** — vmnet on macOS 15 only isolates each container from the others, it can't connect them | Works |
| `container network` subcommands (create/delete/list/inspect/prune) | **Do not exist** | Available |
| `--network` flag on `run`/`create` | **Errors** | Works |
| Multiple networks | All containers share the single `default` network | Full support for isolated user-defined networks |
| Container IP assignment race | A known failure mode (below) | Not applicable |

### All networking fails on macOS 15 (subnet mismatch)

Root cause: on macOS 15, the container network is only created when the *first* container starts. The network XPC helper hands out IP addresses but has to start before that first container — so it's possible for the helper and vmnet to disagree on the subnet, leaving every container with no network access at all.

Normal vmnet behavior creates the network at `192.168.64.1/24`, and `container` defaults its network helper to the same CIDR on macOS 15 specifically to avoid this. If containers still have zero network access on macOS 15: stop all containers, run `container system stop`, then `container system start` again to let both sides re-negotiate the subnet from a clean state.

## Memory ballooning ("my container shows way less memory than I asked for")

Not a bug. The macOS Virtualization framework only partially implements memory ballooning. A container started with `--memory 16g` may show only ~2GB used in Activity Monitor — pages freed inside the guest Linux kernel are not always relinquished back to the host. If you run many memory-intensive containers back to back, host memory pressure can build up; restarting the containers (or the whole `container` service) reclaims it.

## Service not running / commands hang or fail with connection errors

First check:
```bash
container system status
```
Fix:
```bash
container system start
```
First run may prompt to install a default Linux kernel (accept, or run `container system kernel set --recommended` non-interactively). For deeper diagnosis:
```bash
container system logs --follow          # service-level logs (apiserver, XPC helpers)
container logs --boot <container-id>    # VM boot + init log for one container
```

## Upgrade / downgrade / uninstall sequence

Always stop the service first:
```bash
container system stop
```
Upgrade to latest:
```bash
/usr/local/bin/update-container.sh
container system start
```
Downgrade to a specific version (must uninstall first):
```bash
/usr/local/bin/uninstall-container.sh -k   # -k keeps user data, -d deletes it
/usr/local/bin/update-container.sh -v 0.3.0
container system start
```
Full uninstall:
```bash
/usr/local/bin/uninstall-container.sh -d   # -d also deletes user data; use -k to keep it
```

## Nested virtualization errors

`--virtualization` on `run`/`create`/`machine create` requires Apple Silicon **M3 or later**, macOS 15+, and a kernel built with `CONFIG_KVM=y` (the default installed kernel does not have this). Without meeting all three:
```
Error: unsupported: "nested virtualization is not supported on the platform"
```
When working correctly, `dmesg` inside the container shows KVM initialization lines (`kvm [1]: IPA Size Limit...`, `Hyp mode initialized successfully`).

## Anonymous volumes pile up over time

Unlike Docker, `--rm` does **not** clean up anonymous volumes created via `-v /path`. They accumulate as `anon-<uuid>` entries. Periodically run:
```bash
container volume prune
```
or find and remove them individually with `container volume list -q | grep anon` + `container volume rm`.

## Building `container` from source: `~/Documents`/`~/Desktop` breaks networking

Only relevant if the user built `container` from source rather than using the installed release. On macOS 26 there's a known `vmnet` framework bug: network creation fails if the `container` helper binaries live under the user's `Documents` or `Desktop` directory. `make install` (which places binaries under `/usr/local`) avoids this; a from-source `bin`/`libexec` checkout should live somewhere else, e.g. `~/projects/container`. Not applicable to a normal installed binary.

## Where to look for logs

- `container system logs [--follow] [--last 5m]` — service-level (apiserver, image/network XPC helpers).
- `container logs [--boot] [-f] <id>` — per-container stdout/stderr, or `--boot` for the VM's kernel boot + init log.
- `container machine logs [--boot] [-f] [<id>]` — same, for a container machine.
- `container system df` — disk usage breakdown (images/containers/volumes) if something is unexpectedly out of space.
