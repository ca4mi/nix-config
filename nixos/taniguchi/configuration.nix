# Pixel 7a (asakura): NixOS inside Android's Linux Terminal VM.
# ../_common is not imported on purpose: it needs every asahina secret to be
# decryptable here. This host has no agenix secrets.
{ pkgs, ... }:
{
  imports = [
    ./android-vm.nix
    ./miniflux.nix
    ./ps2-sync.nix
  ];

  networking.hostName = "taniguchi";
  time.timeZone = "Asia/Ulaanbaatar";
  i18n.defaultLocale = "en_US.UTF-8";

  # The Tailscale access rules allow SSH as "droid", so keep that name.
  # The Terminal app logs in without a password.
  users.users.droid = {
    isNormalUser = true;
    uid = 1000;
    extraGroups = [ "wheel" ];
  };
  security.sudo.wheelNeedsPassword = false;

  # SSH is Tailscale SSH; there is no sshd. No auth key: the login is kept in
  # /var/lib/tailscale.
  services.tailscale = {
    enable = true;
    openFirewall = true;
    extraSetFlags = [ "--ssh" ];
  };
  networking.firewall = {
    trustedInterfaces = [ "tailscale0" ];
    checkReversePath = false;
    logRefusedConnections = false;
  };

  environment.systemPackages = with pkgs; [
    git
    tmux
    jq
  ];
  programs.neovim = {
    enable = true;
    viAlias = true;
    vimAlias = true;
    defaultEditor = true;
  };
  documentation.nixos.enable = false;

  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      # needed for nixos-rebuild --target-host as droid
      trusted-users = [ "@wheel" ];
      max-jobs = 2;
    };
    gc = {
      automatic = true;
      options = "--delete-older-than 7d";
    };
  };

  system.stateVersion = "26.05";
}
