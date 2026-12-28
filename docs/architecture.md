# Architecture

Appliance configuration is assembled by `mkHost` in [flake.nix](../flake.nix). Shared modules supply the base system, users, SSH, and secret handling; each host then imports its board support, roles, and profiles. Role modules add their own services and monitoring collectors.

## Configured hosts

| Host | Hardware | Roles |
|---|---|---|
| `streamer-basement-workbench` | Pi Zero 2 W | AirPlay receiver and Ritornel player through PipeWire and a USB DAC |
| `ups-compute-rack` | Pi 5 | Compute-rack UPS, local NTP, and service probes |
| `ups-office` | Pi 5 | Office UPS, local NTP, ADS-B receiver, aircraft map, and community feeds |
| `adsb-office` | Pi 3 Model B | ADS-B fallback (normally off) |

The definitions in [hosts/](../hosts/) and [flake.nix](../flake.nix) are authoritative. An existing configuration does not imply that its host is powered on or enrolled as an expected live target in home-lab.

## Modules and packages

- `modules/hardware/` supplies board-specific support and common platform policy.
- `modules/roles/` contains the AirPlay, Ritornel, UPS, NTP, and ADS-B services.
- `modules/profiles/` contains metrics, journal shipping, and optional debugging configuration.
- `pkgs/` supplies packages absent from the pinned nixpkgs or requiring a newer release. Sources and versions are pinned in the flake.

Hostnames use `<role>-<location>`. Display names, such as the AirPlay receiver name, are separate values in the host configuration.

## Standalone images

The [Hackberry](../modules/hardware/hackberry-cm5/) and [uConsole](../modules/hardware/uconsole-cm5/) images are packages outside the root flake’s `nixosConfigurations`. Each carrier can be imported independently. Their [shared image defaults](../hosts/handheld/) provide networking and a first-boot login with a separate marker for each device. Appliance provisioning and monitoring do not apply.

The [desktop flake](../desktop/) adds Omarchy to either host. Only the uConsole desktop selects AIO V2. It has its own lock file so the appliance and console builds can evaluate without desktop dependencies. The desktop follows the base flake's Nixpkgs input and checks that the resulting kernel matches the carrier build. Keep the two lock files in sync when updating the platform. The panel geometry, keyboard mapping and V3D workaround belong to the desktop profile. The carrier and board modules have no dependency on a compositor.

## Secret model

Two age keys total, one user-controlled and one fleet-shared:

1. **User master** (`./age.key`, gitignored, mirrored in 1Password). The root of trust. mise sets `SOPS_AGE_KEY_FILE` to it when you `cd` in.
2. **Fleet shared** (`./fleet.age`, encrypted to the user master, committed). One key planted on every appliance at `/var/lib/sops-nix/host-key.txt`. Every `secrets/*.yaml` is encrypted to both user + fleet, via a single glob rule in `.sops.yaml`.

The shared key means a compromised appliance can decrypt every host payload. This matches home-lab's cluster-key model. Per-host isolation would require replacing the shared fleet key with separate recipients.

On first boot the fleet key gets moved from the FAT32 FIRMWARE partition (where the operator placed it on the Mac before flashing) to `/var/lib/sops-nix/host-key.txt` via [sops-host-key.nix](../modules/sops-host-key.nix). It survives reboots but not reflashes — the bootstrap step has to be redone each flash.

Decrypted values land at `/run/secrets/<name>` (root:root 0400); sops-nix templates render to `/run/secrets-rendered/<name>`.

## ADS-B receiver and fallback

`ups-office` runs `dump1090-fa`, piaware, MLAT, and nginx alongside UPS monitoring and NTP. The [ADS-B role](../modules/roles/adsb.nix) enables adaptive gain, keeps the decoder's network listeners on loopback, and serves SkyAware on port 8080. The feeder ID and antenna coordinates come from the host's encrypted payload; preserving the feeder ID preserves the FlightAware site's statistics and history.

`ups-office` also runs an Ultrafeeder container from the [Ultrafeeder role](../modules/roles/ultrafeeder.nix). It reads the decoder's output through private socket relays, serves tar1090 and graphs on port 8081, and feeds adsb.lol and airplanes.live with ADS-B and MLAT. See the [ADS-B map and feeds guide](adsb.md) for its network, state, validation, and updates.

After deployment, check `systemctl status dump1090-fa piaware` and `journalctl -u piaware` for a successful FlightAware login and synchronization with nearby receivers.

The `adsb-office` Pi 3 is a fallback configured with the same feeder ID and should normally remain off. Only one host may run piaware with that identity at a time, even without an SDR attached. Stop piaware on the active host before starting the fallback. The fallback does not run the Ultrafeeder map or community feeds. Moving an SD card between boards does not change its enabled roles or roll back its software.

## Network and monitoring ownership

Host firewall rules and service listeners live in this repository. Gateway policy, DHCP reservations, central ingestion identities, alert rules, and dashboards live in [home-lab](https://github.com/kelchm/home-lab). Coordinate host retirement or role changes there so an intentional fallback does not become a missing-host alert.

See [time services](time-services.md) for NTP addresses and access policy, and [observability](observability.md) for ingestion and collector configuration.
