{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:
let
  pkgs-unstable = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  backupDir = "/var/lib/miniflux-backup";
  tailscale = lib.getExe config.services.tailscale.package;
  jq = lib.getExe pkgs.jq;
  baseUrlEnv = "/run/miniflux-base-url.env";
  waitForTailscale = ''
    until ${tailscale} status --json 2>/dev/null \
        | ${jq} -e '.BackendState == "Running"' >/dev/null; do
      sleep 2
    done
  '';
in
{
  services.postgresql.package = pkgs.postgresql_17;

  services.miniflux = {
    enable = true;
    # The database comes from 2.3.7 (schema 138); older versions can't use it.
    package = pkgs-unstable.miniflux;
    config = {
      LISTEN_ADDR = "127.0.0.1:8080";
      CREATE_ADMIN = false; # users come from the restored database
      POLLING_FREQUENCY = 60;
      # More workers make YouTube answer 503.
      WORKER_POOL_SIZE = 2;
    };
  };

  systemd.services.miniflux-base-url = {
    description = "Set the Miniflux BASE_URL from the Tailscale name";
    after = [ "tailscaled.service" ];
    wants = [ "tailscaled.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "infinity";
    };
    script = ''
      set -euo pipefail
      ${waitForTailscale}
      name=$(${tailscale} status --json | ${jq} -er '.Self.DNSName | rtrimstr(".") | select(. != "")')
      echo "BASE_URL=https://$name/" > ${baseUrlEnv}
    '';
  };
  systemd.services.miniflux = {
    requires = [ "miniflux-base-url.service" ];
    after = [ "miniflux-base-url.service" ];
    serviceConfig.EnvironmentFile = baseUrlEnv;
  };

  systemd.services.tailscale-serve-miniflux = {
    description = "Tailscale serve: Miniflux, its backup and PS2 saves";
    after = [ "tailscaled.service" ];
    requires = [ "tailscaled.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "5min";
      Restart = "on-failure";
      RestartSec = 30;
    };
    script = ''
      ${waitForTailscale}
      ${tailscale} serve reset
      ${tailscale} serve --bg http://127.0.0.1:8080
      ${tailscale} serve --bg --set-path /backup/ ${backupDir}
      ${tailscale} serve --bg --set-path /ps2/ http://127.0.0.1:8090
    '';
  };

  # Encrypted for asahina, which fetches it from /backup/ at 04:50.
  systemd.tmpfiles.rules = [ "d ${backupDir} 0755 root root -" ];
  systemd.services.miniflux-dump = {
    description = "Encrypted Miniflux database dump";
    after = [ "postgresql.target" ];
    requires = [ "postgresql.target" ];
    path = [
      config.services.postgresql.package
      pkgs.gnupg
      pkgs.util-linux
    ];
    serviceConfig = {
      Type = "oneshot";
      PrivateTmp = true;
    };
    script = ''
      set -euo pipefail
      umask 077
      T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
      cd /
      runuser -u postgres -- pg_dump -Fc miniflux > "$T/dump"
      pg_restore --list "$T/dump" >/dev/null
      mkdir "$T/gpg"
      gpg --homedir "$T/gpg" --batch --quiet --trust-model always \
          --recipient-file ${./miniflux-backup.asc} -o "$T/out" --encrypt "$T/dump"
      install -m 644 "$T/out" ${backupDir}/.new
      mv ${backupDir}/.new ${backupDir}/miniflux.dump.gpg
    '';
  };
  systemd.timers.miniflux-dump = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 04:20:00";
      Persistent = true;
    };
  };
}
