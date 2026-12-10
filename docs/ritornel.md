# Ritornel player

`streamer-basement-workbench` runs a [Ritornel](https://github.com/ritornel/ritornel) player beside its AirPlay receiver. The [Ritornel player role](../modules/roles/ritornel-player.nix) runs `ritornel-server` as a satellite of a hub that holds the library: the Pi pulls each track it plays from the hub, plays it through the streamer role's PipeWire and USB DAC, and sends its listens back to the hub. Any host that imports the streamer role can import this one too.

## Build

[`pkgs/ritornel.nix`](../pkgs/ritornel.nix) makes two builds from one source. The server is built with `--no-default-features --features audio-output`: sound through ALSA, no Last.fm, no media session. `ritornelctl` is built with its defaults. Rust comes from the source's `rust-toolchain.toml` through [rust-overlay](https://github.com/oxalica/rust-overlay), since Ritornel usually needs a newer rustc than the host channel has. The test suite is skipped; Ritornel's own CI runs it on arm64.

## Service

`ritornel.service` runs `ritornel-server serve --data-dir /var/lib/ritornel --output default` as the `ritornel` system user, which is in the `pipewire` group to reach the system PipeWire socket. It takes the AirPlay receiver's name (`RITORNEL_NAME`), so the hub lists it by what the speakers are called. It starts after PipeWire and WirePlumber and restarts ten seconds after a failure. It does not wait for the network, because the server starts without its hub and finds it once it answers. With no `--listen`, and no `config.toml` in the data directory to name another address (the role writes none), the server stays on loopback and the role opens no firewall port.

Sound goes through ALSA's `default` device into PipeWire, whose only sink is the USB DAC: the streamer role disables the Pi's headphone jack and keeps the DAC's hardware volume at 0 dB across reboots and replugs. Ritornel's volume is its own gain, independent of the AirPlay slider.

The hub is reached by its `.local` name, which needs Avahi with nss-mdns (`common.nix` enables both).

The data directory is mode 0700 and the client proves itself by reading it, so the `ritornelctl` installed on the host is a wrapper that runs the real client as `ritornel` against `/var/lib/ritornel`. Over SSH, `ritornelctl status`, `ritornelctl play <track>` and the rest work as they are.

## Joining the hub

A data directory joins its hub once. The link lives in `/var/lib/ritornel/server.db`, so it survives routine deploys and reboots, but not a reflash, a deleted data directory, or a major-version cutover that starts from an empty data directory. It survives a rollback only if no newer server migrated `server.db` in between: an older server refuses a newer schema and does not start. The role names no backup folder, so there is no pre-migration copy to restore; roll forward instead.

1. On the hub, which must listen on the private network (`--listen private:<port>`) at a port the Pi can reach, make an invite with `ritornelctl link invite`. It is valid once, for ten minutes, and holds a secret after `#`. Never put it in the Nix store, SOPS, or this repository.
2. On the Pi, within those ten minutes, pass the invite on standard input so the secret stays out of the command line: `ritornelctl link join --link-file -`.
3. Check with `ritornelctl link status` on either side.

The hub refuses a satellite that speaks another contract version, and the refusal says which side is older.

## State and SD-card writes

| Path | Contents | Retention |
|---|---|---|
| `/var/lib/ritornel/server.db` | The hub link, player, queue, and listens waiting for the hub | Kept |
| `/var/lib/ritornel/cache/audio` | Masters pulled from the hub and cached for playback | About 1 GiB (`RITORNEL_CACHE_BUDGET`). It's a target: the master playing, the newest other one and any being pulled are kept even above it |
| `/var/lib/ritornel/logs/` | The server's own JSON-line log, one file a day | Never pruned |

The server's log is written to the SD card, outside the journal, which stays in RAM. Count it with the cache and the database when looking at card wear (`node_disk_written_bytes_total`, see [observability](observability.md#memory-and-sd-storage)), and delete old log files by hand if they pile up.

## Updates

The `ritornel` flake input is pinned to one commit. A satellite and its hub must share Ritornel's contract version, so move the pin only together with the hub: edit the commit in `flake.nix` and run `nix flake lock`. A commit in the URL keeps Renovate's lock maintenance from moving it, and Dependabot is not allowed to. `rust-overlay` is refreshed by lock maintenance, which leaves the pinned toolchain version unchanged.

For a major-version cutover that collapses database migrations (such as `v0.1` to `v0.2`), the new server refuses the old data directory and does not start. Before the first `nixos-rebuild test`, stop playback while the old hub is still reachable, confirm pending listens have drained (`ritornelctl ops runtime`, or `ritornelctl inspect runtime` on `v0.1`), stop `ritornel.service`, and move `/var/lib/ritornel` aside untouched (for example `/var/lib/ritornel-v0.1-archive`). Then activate the new generation with `nixos-rebuild test` so `ritornel.service` starts on an empty directory, mint a fresh invite on the hub, and join within ten minutes before persisting with `nixos-rebuild switch`.

## Validate after deployment

Deploy with the normal [test-then-switch procedure](operations.md#day-to-day-deploys), then on the Pi:

```sh
systemctl is-active ritornel pipewire wireplumber shairport-sync
ritornelctl status
ritornelctl link status
sudo -u ritornel env PIPEWIRE_RUNTIME_DIR=/run/pipewire speaker-test -D default -c 2 -t sine -l 1
```

`speaker-test` as the service user proves the path from ALSA's `default` through PipeWire to the DAC without Ritornel. While a track plays, `ritornelctl now` shows the rate the output opened at, and `pw-top` shows the stream beside any AirPlay session.
