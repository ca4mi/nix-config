{ inputs, ... }:
{
  imports = [ inputs.ps2-sync.nixosModules.default ];

  services.ps2-sync.client = {
    enable = true;
    user = "ca4mi";
    url = "tailscale://taniguchi/ps2";
  };
}
