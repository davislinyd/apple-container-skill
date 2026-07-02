# Networks, volumes & DNS — full reference

## `container network` — **macOS 26 and later only**

On macOS 15 these subcommands don't exist and `--network` on `run`/`create` errors out; all containers share the single `default` vmnet network with no cross-container connectivity anyway (see troubleshooting.md).

`container system start` creates a `default` network automatically. Networks you create are fully isolated from each other and from `default` — a container on network `foo` cannot reach a container on `default` or on network `bar`. This is expected behavior, not a bug to fix.

| Command | Options |
|---|---|
| `create <name>` | `--internal` (host-only), `--label <k=v>`, `--option <k=v>` (plugin-specific, repeatable), `--plugin <name>` (default `container-network-vmnet`), `--subnet <CIDRv4>`, `--subnet-v6 <CIDRv6>` |
| `delete (rm) [<names>...]` | `-a/--all` |
| `prune` | removes networks with no attached containers; default/system networks are preserved |
| `list (ls)` | `--format`, `-q/--quiet` |
| `inspect <names>...` | — |

```bash
container network create foo --subnet 192.168.100.0/24 --subnet-v6 fd00:1234::/64
container network list
# NETWORK  STATE    SUBNET
# default  running  192.168.64.0/24
# foo      running  192.168.65.0/24
container run -d --name web --network foo --rm web-test
container stop web
container network delete foo   # only after no containers remain attached
```

Custom MAC address (useful for reproducible network tests):
```bash
container run --network default,mac=02:42:ac:11:00:02 ubuntu:latest
```

Default subnets for future networks can be set in `~/.config/container/config.toml`:
```toml
[network]
subnet = "192.168.100.1/24"
subnetv6 = "fd00:abcd::/64"
```
The system rejects custom subnets that overlap existing networks.

## `container volume`

Volumes can be created explicitly or implicitly (via `-v name:/path` or `-v /path` for anonymous).

| Command | Options |
|---|---|
| `create <name>` | `--label <k=v>`, `--opt <k=v>` (driver options, below), `-s <size>` (bytes, suffix K/M/G/T/P — takes precedence over `--opt size=`) |
| `delete (rm) [<names>...]` | `-a/--all`; in-use volumes (running or stopped container references) cannot be deleted |
| `prune` | removes volumes with zero container references; reports space reclaimed |
| `list (ls)` | `--format`, `-q/--quiet` |
| `inspect <names>...` | — |

**Driver options** (`--opt key=value`, `local` driver):
- `size=<value>` — same as `-s`; suffix K/M/G/T/P, minimum 1 MiB.
- `journal=<mode>[:<size>]` — ext4 journaling:
  | Mode | Behavior |
  |---|---|
  | `ordered` (default kernel behavior) | Metadata-only journal, data flushed before metadata commit — balanced safety/perf. |
  | `writeback` | Metadata-only journal, no data-ordering guarantee — fastest, least safe. |
  | `journal` | Journals metadata **and** data — safest, highest write amplification. |

```bash
container volume create --opt journal=ordered myvolume
container volume create --opt journal=writeback:64m myvolume
container volume create --opt journal=journal --opt size=10g myvolume
```

**Anonymous volumes**: created via `-v /path` or `--mount type=volume,dst=/path` with no source, named `anon-{uuid}`.

> ⚠️ Unlike Docker, anonymous volumes do **NOT** auto-cleanup with `--rm`. Clean them up manually:
```bash
container run -v /data alpine          # creates an anonymous volume
VOL=$(container volume list -q | grep anon)
container volume rm $VOL                # manual cleanup required
# or broadly:
container volume prune
```

## `container system dns` (local domains for host↔container access)

Requires `sudo`. Lets a container resolve a hostname that points at a host-side service via `--localhost <ipv4>`.

| Command | Options |
|---|---|
| `create <domain-name>` | `--localhost <ip>` |
| `delete (rm) <domain-name>` | — |
| `list (ls)` | `--format`, `-q/--quiet` |

```bash
python3 -m http.server 8000 --bind 127.0.0.1   # a service on the Mac
sudo container system dns create host.container.internal --localhost 203.0.113.113
container run -it --rm alpine/curl curl http://host.container.internal:8000
```

Pick an IP unlikely to collide with real networks: documentation ranges `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`, or the `172.16.0.0/12` private range.

> [!IMPORTANT]
> Due to macOS packet-filter constraints: creating a localhost domain **disables Private Relay**, and the packet filter rule is removed on every restart (needs to be recreated).

A DNS domain configured globally (`[dns] domain` in `config.toml`) is appended to container hostnames, e.g. domain `test` makes container `my-web-server` resolvable as `my-web-server.test`.
