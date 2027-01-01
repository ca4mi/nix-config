# nix-config

NixOS + Home Manager config for `asahina`, plus NixOS for `taniguchi` (Miniflux on
a Pixel 7a).

## TL;DR (fresh install)

```sh
# 1. SSH key: copy it to ~/.ssh/ca4mi first
chmod 700 ~/.ssh && chmod 600 ~/.ssh/ca4mi
eval "$(ssh-agent -s)" && ssh-add ~/.ssh/ca4mi
ssh -T git@github.com

# 2. Flakes + git
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
nix-shell -p git

# 3. Clone
git clone git@github.com:ca4mi/nix-config.git ~/Git/nix-config
cd ~/Git/nix-config

# 4. Apply (new disk? update the UUIDs in nixos/asahina/hardware.nix first)
sudo nixos-rebuild switch --flake "git+file:.#asahina"
nix run home-manager/release-26.05 -- switch --flake "git+file:.#ca4mi@asahina"
```

## Layout

| Path | What it is |
| --- | --- |
| `flake.nix` | Inputs, the `asahina` system and the `ca4mi@asahina` home |
| `nixos/asahina/` | Host config: desktop, GPU, services, apps, disks |
| `nixos/taniguchi/` | Android Terminal VM on the Pixel 7a: Miniflux, its backup, no secrets |
| `nixos/_common/` | Shared base: users, SSH, Nix settings, CLI tools |
| `nixos/_common/secrets/` | agenix secret declarations |
| `nixos/_common/tailscale/` | Tailscale and its firewall rules |
| `users/ca4mi/` | Home Manager: shell, terminal, git |
| `pkgs/` | Overlays: Mongolian keyboard layout, KWin zoom patch |

Private inputs, fetched over SSH: `secrets` (encrypted `.age` files) 

## What's on asahina

- **Base:** NixOS 26.05, systemd-boot, latest kernel from unstable
- **Desktop:** KDE Plasma 6 with SDDM, PipeWire, Bluetooth, Flatpak (Flathub)
- **GPU:** Intel + NVIDIA with PRIME offload, proprietary production driver
- **Services:** Ollama (CUDA, localhost only), Sunshine, Podman (with `docker` alias)
- **Network:** NetworkManager and Tailscale. The firewall opens no TCP ports, so
  SSH (key only) and other services are reachable through Tailscale only.
  `tailscale serve` publishes the dashboard on local port 8700 to the tailnet.
- **Shell:** zsh + oh-my-zsh, tmux, kitty, fzf, direnv, btop

KWin is patched so zoom only magnifies the screen with the mouse pointer. It is
compiled locally, so updates that touch KWin take longer.

## Common tasks

```sh
# Update all inputs, then apply with the two commands from step 4
nix flake update

# Check that the system builds without switching to it
nixos-rebuild build --flake "git+file:.#asahina"

# Go back to the previous system
sudo nixos-rebuild switch --rollback
```

New files must be `git add`ed before a build, or the flake won't see them.
Old generations are deleted automatically after 7 days.

### taniguchi

Runs inside the Android 17 Linux Terminal app, on Android's own kernel. It builds
on the phone, because asahina can't build aarch64:

```sh
nixos-rebuild switch --flake "git+file:.#taniguchi" \
  --target-host droid@taniguchi --build-host droid@taniguchi --sudo
```

After a phone restart, unlock it and open Terminal once.

### Secrets

```sh
# In a checkout of the secrets repo; commit and push afterwards
RULES=./agenix-rules.nix agenix -e <name>.age -i ~/.ssh/ca4mi

# Then in this repo
nix flake update secrets
```

A new secret also needs an entry in `nixos/_common/secrets/default.nix`.
Secrets are decrypted with `/ssh/ssh_host_ed25519_key` or `~/.ssh/ca4mi`.
