{ inputs, ... }:
let
  pkgs-unstable = import inputs.nixpkgs-unstable {
    localSystem = { system = "x86_64-linux"; };
  };
in
{
  services.jellyfin = {
    enable = true;
    package = pkgs-unstable.jellyfin;
  };

  systemd.services.jellyfin.unitConfig.RequiresMountsFor = [ "/run/media/storage" ];
}
