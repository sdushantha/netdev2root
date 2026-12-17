# netdev2root

<center>
<img width="940" height="579" alt="image" src="https://github.com/user-attachments/assets/d9fcd168-976b-4371-97bd-fa8b1bea0704" />
</center>

A local privilege escalation in wpa_supplicant. A user in the `netdev` group
can make the root daemon write an arbitrary file with the D-Bus
`CreateInterface(ConfigFile=...)` and `SaveConfig` methods, then turn that into
root through `/etc/ld.so.preload`.

As a user in `netdev`:

```sh
./netdev2root.sh
```

The script gives you a root shell. It uses the default-route interface
(falling back to `eth0` if there is no default route). If that is not the
interface you use, pass it explicitly:

```sh
./netdev2root.sh enp1s0
```

## Why publish this?

I found this vulnerability myself during AI driven vulnerability research on
Tails. It turned out the issue had already been reported, but as of 2026-12-12, no CVE has been assigned for it, and it does not seem to be widely
known.

It is publicly tracked as
[TEMP-1148985-A50803](https://security-tracker.debian.org/tracker/TEMP-1148985-A50803) and has a public fix and
patch. An exploit is straightforward to reconstruct from that information, so I
am publishing the PoC to give defenders and users a clear reproduction.

## The bug

wpa_supplicant runs as root and exposes `CreateInterface` over D-Bus. The
method accepts a caller-supplied `ConfigFile`; root reads it and stores the
path. `SaveConfig` later writes the configuration back to that path. The write
creates a temporary file next to the target and renames it over the target,
following symlinks and re-resolving the path at save time.

The PoC puts a config in a temporary directory under `$HOME`, replaces that
directory with a symlink to `/etc`, and calls `SaveConfig`. Root writes
`/etc/ld.so.preload`. The config contains `pcsc_reader=x /var/tmp/evil.so`; the
next setuid process loads the `.so` as root, which makes `/var/tmp/rootbash`
setuid root. Running it gives the shell.

The parent swap works because `wpa_config_write()` does not pin the parent
directory, does not use `O_NOFOLLOW` on the parent, and does not re-validate
`confname` at save time. Newer temp-file hardening is not enough: it covers
only the final component, while the rename target is still `confname`. The
`-x` prefix restriction is what blocks the swap.

## Why netdev?

Upstream's D-Bus policy is root-only. Debian's
`02_dbus_group_policy.patch` ([#412179](https://bugs.debian.org/412179)) grants the `netdev` group access,
and the service runs its control socket with `GROUP=netdev`. So `netdev`
members can reach the root daemon over D-Bus and over the control socket
(`INTERFACE_ADD`/`SAVE_CONFIG`). Without the group grant, only root can trigger
the write, so it is not a privilege escalation.

Check with:

```sh
id -nG | grep netdev
```

## Versions

Vulnerable:

- Debian 12 bookworm `2:2.10-12+deb12u3`
- Debian 13 trixie `2:2.10-24` (before `2:2.10-24+deb13u1`)
- wpa_supplicant 1.x – 2.12.0
- any service started without `-x<root-only-prefix>`

Patched:

- Debian 13 trixie `2:2.10-24+deb13u1`
- Debian testing/sid `2:2.11-7+`
- upstream 2.12.1+ with `-x<root-only-prefix>`

`-x` is opt-in. A 2.12.1+ build started without `-x` is still vulnerable.

If you are vulnerable, update to a patched package: Debian 13
`2:2.10-24+deb13u1`, Debian testing/sid `2:2.11-7+`, or upstream `2.12.1+`
started with `-x<root-only-prefix>`. If your release has no fix yet (Debian
12 bookworm), remove users from `netdev` and/or remove the `netdev` D-Bus
policy and the `GROUP=netdev` control socket, and do not run untrusted code
as a `netdev` user.

## Is it patched?

```sh
pgrep -a wpa_supplicant
# patched: ... -x/etc/wpa_supplicant/
# vuln:    ... (no -x)

dpkg-query -W wpasupplicant
```

The patched daemon logs:

```
Specified configuration file (...) does not start with the required prefix (/etc/wpa_supplicant/)
```

The script also prints `[-] Target is not vulnerable` when it detects `-x` and
the config path is outside it.

## Docker lab

```sh
docker compose up -d --build
docker compose exec -u user lab id
docker compose exec -u user lab ./netdev2root.sh
```

The lab uses Debian 13 pinned to an immutable snapshot from 2026-01-01, so it
always installs `wpasupplicant 2:2.10-24` (no `-x`). It starts `dbus-daemon`
and `wpa_supplicant` without `-x` and creates `user` in `netdev`.
