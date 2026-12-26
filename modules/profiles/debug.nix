{ ... }:
{
  # Console + log debuggability profile

  # NB: this also autologins any SERIAL getty, not just the HDMI one.
  services.getty.autologinUser = "kelchm";

  # Persist the journal so `journalctl -b -1` can read the previous boot.
  # Overrides the fleet-wide volatile default in common.nix (which is mkDefault
  # for exactly this reason). Costs SD writes — drop this import when done.
  #
  # Previously this set `services.journald.extraConfig = "Storage=persistent"`,
  # which was a no-op: nixpkgs' typed `services.journald.storage` option already
  # defaulted to "persistent", so moving it here in 08ef3e5 changed nothing.
  # NixOS 26.11 moved that option to `settings.Journal.Storage`; setting it here
  # overrides common.nix's mkDefault "volatile".
  #
  # The logs profile reads only the RAM journal in /run/log/journal, which
  # journald empties into /var/log/journal early in boot, so this stops log
  # shipping while it is imported.
  services.journald.settings.Journal.Storage = "persistent";
}
