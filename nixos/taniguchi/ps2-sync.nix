{ inputs, ... }:
let
  library = "/var/lib/ps2-library";
in
{
  imports = [ inputs.ps2-sync.nixosModules.default ];

  services.ps2-sync = {
    package = inputs.ps2-sync.packages.x86_64-linux.cross-aarch64;
    server = {
      enable = true;
      libraryDir = library;
      manageLibrary = true;
    };
  };

  systemd.tmpfiles.rules = [ "d ${library} 0755 root root -" ];
  users.users.droid.extraGroups = [ "ps2-library" ];
}
