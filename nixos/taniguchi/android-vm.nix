# Android 17 Linux Terminal VM. Android boots its own kernel and initrd with
# root=/dev/vda1 and then runs /sbin/init, so NixOS provides neither.
# Android 16 and older work differently; see github:nix-community/nixos-avf.
{ lib, pkgs, ... }:
{
  nixpkgs.hostPlatform = "aarch64-linux";

  boot = {
    kernel.enable = false;
    initrd.enable = false;
    initrd.systemd.enable = false;
    modprobeConfig.enable = false;
    loader.grub.enable = false;
  };

  # The VM starts /sbin/init directly, with the disk mounted read-only. Going
  # through the system profile makes nixos-rebuild --rollback work.
  system.build.installBootLoader = pkgs.writeShellScript "install-sbin-init" ''
    set -e
    export PATH=${lib.makeBinPath [ pkgs.coreutils ]}
    mkdir -p /sbin
    cat > /sbin/init.new <<'EOF'
    #!/bin/sh
    system=/nix/var/nix/profiles/system
    $system/sw/bin/mount -n -o remount,rw /dev/vda1 /
    exec $system/init "$@"
    EOF
    chmod 755 /sbin/init.new
    sync /sbin/init.new
    mv -T /sbin/init.new /sbin/init
  '';

  fileSystems."/" = {
    device = "/dev/vda1";
    fsType = "ext4";
    options = [ "discard" ];
  };
  # Android's shared storage
  fileSystems."/mnt/shared" = {
    device = "android";
    fsType = "virtiofs";
    options = [ "nofail" ];
  };
  # Guest agent binary, supplied by the Terminal app
  fileSystems."/mnt/cidata" = {
    device = "/dev/vdb";
    fsType = "iso9660";
    options = [
      "ro"
      "nofail"
    ];
  };

  zramSwap = {
    enable = true;
    memoryPercent = 25;
  };

  systemd.slices.system.sliceConfig.MemoryHigh = "700M";
  systemd.slices.user.sliceConfig.MemoryHigh = "250M";

  # The Android kernel lacks nft reject/log/inet-fib, which the NixOS nftables
  # firewall needs.
  networking.nftables.enable = false;

  networking.useDHCP = false;
  networking.useNetworkd = true;
  systemd.network.wait-online.anyInterface = true;
  systemd.network.networks."10-en" = {
    matchConfig.Name = "en*";
    networkConfig.DHCP = "yes";
  };

  # Terminal app: it connects to vsock port 7681.
  systemd.services.ttyd-uds = {
    description = "ttyd for the Android Terminal app";
    wantedBy = [ "multi-user.target" ];
    restartIfChanged = false;
    serviceConfig = {
      RuntimeDirectory = "ttyd";
      ExecStart = "${lib.getExe pkgs.ttyd} -i /run/ttyd/ttyd.sock -t disableLeaveAlert=true -W ${pkgs.shadow}/bin/login -f droid";
      Restart = "always";
      RestartSec = 3;
    };
  };
  systemd.services.ttyd-vsock-bridge = {
    description = "vsock to ttyd bridge";
    wantedBy = [ "multi-user.target" ];
    after = [ "ttyd-uds.service" ];
    requires = [ "ttyd-uds.service" ];
    restartIfChanged = false;
    serviceConfig = {
      ExecStart = "${lib.getExe pkgs.socat} VSOCK-LISTEN:7681,fork,reuseaddr UNIX-CONNECT:/run/ttyd/ttyd.sock";
      Restart = "always";
      RestartSec = 3;
    };
  };

  # Android's guest agent (shutdown, disk and port handling). It is a prebuilt
  # binary that expects /lib/ld-linux-aarch64.so.1; nix-ld provides that.
  programs.nix-ld.enable = true;
  systemd.tmpfiles.rules = [
    "L+ /usr/lib/openssh/sftp-server - - - - ${pkgs.openssh}/libexec/sftp-server"
  ];
  systemd.services.linux-vm-manager = {
    description = "Android guest agent";
    wantedBy = [ "multi-user.target" ];
    unitConfig = {
      RequiresMountsFor = "/mnt/cidata";
      ConditionPathExists = "/mnt/cidata/root_files/usr/bin/linux_vm_manager";
    };
    path = [
      "/run/current-system/sw"
      pkgs.socat
    ];
    restartIfChanged = false;
    serviceConfig = {
      ExecStart = "/mnt/cidata/root_files/usr/bin/linux_vm_manager";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
