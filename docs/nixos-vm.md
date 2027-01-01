# The NixOS development VM

The flake's `vm` output targets an x86_64 VirtualBox guest. It uses EFI, a SATA disk,
Intel HD Audio and a network adapter with DHCP. NAT with a loopback-only SSH forward
lets the host reach the guest without exposing its SSH port to the LAN.

## Disk and installation

Use a blank virtual disk. The guest expects a GPT with a 1 GiB FAT32 EFI system
partition labelled `ESP` mounted at `/mnt/boot` and an ext4 partition labelled
`nixos` mounted at `/mnt`. Mount the root partition first. Confirm both mounts
with `findmnt -R /mnt` before installing.

The installer can show which drivers are needed to see the disk with
`nixos-generate-config --show-hardware-config --root /mnt`. The VM module uses
those drivers and filesystem labels so each new disk can have its own UUIDs.

From this checkout in the official NixOS installer, run
`sudo nixos-install --flake .#vm --no-root-passwd`. Set the normal user's password
with `sudo nixos-enter --root /mnt -c 'passwd dev'` before rebooting. Put only
the public SSH key in the user's `.ssh/authorized_keys` in the guest. Keep the
directory and file owned by the user with modes 700 and 600. SSH accepts keys only.

## First boot

Boot from the disk, eject the installer, and log in as the normal user. Check the
running system from the checkout.

```sh
findmnt /
findmnt /boot
curl -fsS https://cache.nixos.org/nix-cache-info
wpctl status
readlink -f /run/current-system
nix build --no-link --print-out-paths .#nixosConfigurations.vm.config.system.build.toplevel
```

The last two paths should agree. Building a new system produces a store path.
The running system stays on its current generation until a switch or reboot
into another generation.

Seeing an audio sink alone is insufficient. Play two seconds of silence and
check that the hardware pointer advances during playback. A stalled stream
times out. The VM uses the HDA link position register because the default
position buffer stayed at zero.

```sh
head -c 384000 /dev/zero | timeout 10 pw-play --raw --rate=48000 --channels=2 --format=s16 - &
player=$!
sleep 1
grep hw_ptr /proc/asound/card0/pcm0p/sub0/status
wait "$player"
```

## Verify all eight boots

Run `tests/skeinos-modules.sh` to check the flake outputs before deployment.
For each output below, boot the matching generation in the guest, sign in
graphically and run `tests/vm-matrix.sh OUTPUT` as the normal user. For
example, run `tests/vm-matrix.sh vm-work-ai` after booting Work/Development
with AI enabled.

| Profile | AI off | AI on |
|---|---|---|
| Minimal | `vm` | `vm-ai` |
| Work/Development | `vm-work` | `vm-work-ai` |
| Gaming | `vm-gaming` | `vm-gaming-ai` |
| Hybrid | `vm-hybrid` | `vm-hybrid-ai` |

The runner checks the booted generation, profile and AI selection before
running the home, desktop, AI and profile checks. Use a test account without
agent clients or local model runtimes. In the off state, Settings retains the
rebuild switch. The panel, agent helpers, bundled skills, crash watcher and
Skein Core must be absent. User data and earlier generations can remain.

## Minimal desktop

Both `vm` and `vm-ai` select Minimal. NetworkManager handles DHCP for the
guest. When moving from the previous DHCP service, use the VM console.
Activation can interrupt SSH. The previous generation restores the old DHCP
service.

Run `tests/skeinos-modules.sh` from the checkout to evaluate all four profiles
with AI off and on. Build and boot each Minimal variant on the Linux test
machine. In a terminal inside a fresh graphical session, before customizing
the default apps, run the following checks. Use `on` for `vm-ai`.

```sh
tests/vm-home.sh
tests/vm-desktop.sh
tests/vm-minimal.sh
tests/vm-ai.sh off
```

Open a link in Brave Origin, a directory in Nautilus and a media file in mpv.
Check screenshot selection, editing and clipboard paste. The Bluetooth service
check requires a controller in the guest.

## Work/Development

Build `vm-work` or `vm-work-ai` in place of `vm` or `vm-ai`. Both reuse the
same guest hardware and desktop. After a fresh graphical login, run
`tests/vm-development.sh` in place of `tests/vm-minimal.sh`. Keep the home,
desktop and AI checks.

- Java 27 is on PATH. Use `"$JAVA17_HOME/bin/java"` for Java 17.
- Run `conda-shell` to install Miniconda into `~/.conda` on first use and
  work inside its Linux compatibility environment. The system Python stays
  available outside that shell.
- Docker runs in the user session. Use `docker compose` for Compose.
- Start Zed with `zeditor`. Proton Pass CLI is available as `pass-cli`
  without an account or SSH agent configured by the profile.

## Gaming

Use `vm-gaming` for Gaming or `vm-gaming-ai` for Gaming with AI enabled.
Run the home, desktop and AI checks from the [Minimal desktop](#minimal-desktop)
section, replacing `tests/vm-minimal.sh` with `tests/vm-gaming.sh`.

Steam provides the controller rules and 32-bit graphics and audio support.
Proton-GE is available under a game's compatibility settings. The profile
leaves Steam's firewall options off and keeps Skein as the desktop session.
Use `gamemoderun %command%` in a game's Steam launch options to request
GameMode for that game.

The guest checks installed tools and controller rules without signing in
or downloading a game. Real games, physical controllers and performance
measurements need the hardware checks in phase 9.

## Hybrid

Use `vm-hybrid` or `vm-hybrid-ai`. Both combine the same Development and
Gaming modules on the Minimal desktop. In a fresh graphical login, run
`tests/vm-home.sh`, `tests/vm-desktop.sh`, `tests/vm-ai.sh off` (or `on` for
`vm-hybrid-ai`) and `tests/vm-gaming.sh --hybrid`. The last command runs
the development checks alongside the Steam and graphics checks.

## Change an installed profile

Use a checkout at `~/Projects/dotfiles` that contains the eight VM outputs.
Run `skein-exec skein-profile` to see the running profile. To change it, pass
`minimal`, `work-development`, `gaming` or `hybrid`. The command keeps the
running AI choice. The AI switch likewise keeps the running profile.

Review the output name and package changes before answering yes. This
activates the reviewed store path and makes it the boot default. Removing
a capability can stop its services, so save work and stop containers first.
An empty answer cancels. To go back, select the previous generation at boot
or follow the rollback procedure below. A rollback does not restore user
data from a backup.

For future manual rebuilds use the matching flake output. The running
generation records both choices in `/run/current-system/etc/skein/selection`.
A machine with `/etc/nixos/skein.json` builds its own flake instead, see
[skeinos-hardware.md](skeinos-hardware.md). Switching does not edit the checkout. Home Manager keeps the same home
directory and the desktop seeds the theme only when it is missing.

To check a round trip starting on Minimal, run the following in the guest.
Repeat with AI enabled, saving a new baseline after changing AI.

```sh
baseline=$(tests/vm-profile.sh save)
skein-exec skein-profile hybrid
tests/vm-profile.sh check "$baseline" hybrid
skein-exec skein-profile minimal
tests/vm-profile.sh check "$baseline" minimal
```

The baseline contains a test document and checksums for the selected
background, theme name and existing desktop preferences. Remove the
printed baseline directory when finished.

## Shared Home Manager configuration

Keep the guest checkout at `~/Projects/dotfiles` for the normal user. Home
Manager links the terminal files into that checkout, so edits work immediately.
On a fresh installation, put the checkout there before using those links.
Build from the full checkout. An older copy of the flake under `/etc/nixos`
may lack the shared modules and files.

`nix/home-common.nix` supplies the Git alias, CLI packages and links for Zsh,
Tmux, Neovim and Fastfetch. Each host supplies its checkout path. The Mac
adds its own apps, Git identity, credential helpers and activation steps.
On SkeinOS, Zsh is the login shell of every account. After the update that
brings it, restart the computer: logging out is not always enough, because the
session can keep the old shell.
The Zsh, Fastfetch, tmux and Neovim
links are only made with `skein.dotfiles.enable = true`; without it, which is the
default, Skein's own files apply (Fastfetch's logo is yours to edit in
`~/.config/skein/branding/about.txt`). Kitty's configuration, which follows the
theme, and the Neovim setup are copied to `~/.config/kitty/kitty.conf` and
`~/.config/nvim` once, and are yours too. Before you turn the option on later, move
`~/.config/nvim` aside: the switch does not overwrite it. Neovim, and Zsh with the links, can fetch
plugins on first interactive use. Tmux starts without its optional plugin manager.

To try the configuration without changing the boot default, run
`sudo nixos-rebuild test --flake .#vm` inside the guest. Home Manager still
writes links in the home directory. Open a fresh login and run
`tests/vm-home.sh` from the checkout. The test uses a private Tmux server
and skips plugin downloads. A reboot returns to the previous boot default
and can leave the home links in place.

## Test the Skein runtime

The NixOS adapter and runtime package live in Skein's `distro/nixos`.
The VM uses the Skein revision pinned in `flake.lock`. Build and test it
from the dotfiles checkout in the VM. No separate Skein checkout is needed.

```sh
system=$(nix build --no-link --print-out-paths --no-write-lock-file \
  .#nixosConfigurations.vm.config.system.build.toplevel)
sudo "$system/bin/switch-to-configuration" test
```

Open a fresh login and run `tests/vm-skein.sh` after the first activation.
The system provides the executables. Home Manager links the packaged runtime
into the home directory and initializes migration markers once. Later
activations preserve pending and skipped migrations. A test activation
changes the running system and writes user state. The boot default stays
unchanged. Compare `skeinctl info version` with the first seven characters
of the locked Skein revision.

## Roll back a working but incomplete generation

Run this exercise only in the test VM. A switch changes both the running
system and the default boot entry. Keep the previous generation available
in the boot menu. Start with Git supplied by the system and the running
system identical to the system profile.

From the checkout, copy the VM configuration to a temporary directory.
Remove Git there so a successful build produces an observable failure.

```sh
before=$(readlink -f /run/current-system)
profile=/nix/var/nix/profiles/system
test "$before" = "$(readlink -f "$profile")" && git --version
trial=$(mktemp -d)
git ls-files -z flake.nix flake.lock nix/hosts/vm.nix nix/home-common.nix nix/links.nix nix/skeinos \
  nix/ai-option.nix nix/agents.nix nix/vm-ai \
  common/.zshenv common/.config/{zsh,tmux,nvim,fastfetch} |
  tar --null -T - -cf - | tar -xf - -C "$trial"
sed 's/\[ pkgs.git \]/[ ]/' nix/skeinos/base.nix > "$trial/nix/skeinos/base.nix"
sudo nixos-rebuild switch --flake "$trial#vm"
```

Confirm the switch succeeded and the store path changed before rolling
back. Otherwise a rollback could select an older, unrelated generation.

```sh
readlink -f /run/current-system
hash -r
git --version  # Expected to fail with command not found.
```

Use the installed rebuild tool. The flag `--no-reexec` avoids rebuilding
the tool from a legacy configuration that this flake-only VM lacks.

```sh
sudo nixos-rebuild switch --rollback --no-flake --no-reexec
test "$(readlink -f /run/current-system)" = "$before"
test "$(readlink -f "$profile")" = "$before"
git --version
sudo bootctl list --no-pager
```

The previous generation should be the default again. The test generation
can still appear in the menu. A rollback restores the system configuration
and leaves files in the home directory alone.

## Graphical login

Use VirtualBox’s VMSVGA controller with 3D acceleration enabled. The VM loads its driver in the initrd
for Skein's Plymouth splash. The login screen runs Skein's Quickshell
greeter under Cage. After authentication, greetd hands the session to
UWSM and Hyprland. The user service manager starts Skein's desktop
through `skein-session.target`. Hyprland uses 1920×1080 at 60 Hz and 1× scale.

A test activation can start the greeter and replace the text console on
VT1. Use SSH for the rebuild. The first activation seeds Monochrome Dark in
`~/.config/skein/current`. When Skein itself changed, a later activation
renders the current theme's files again and keeps the theme and wallpaper.
The greeter uses the packaged palette so it can start without reading
a user's home directory.

To check a full boot, run `sudo nixos-rebuild switch --flake .#vm` in
the guest and reboot it. Check the splash and sign in as the VM user.
Run `tests/vm-desktop.sh` after the bar appears. Run
`qs -c skein ipc call lock lock`, verify the lock screen appears, unlock
with the same password and repeat the test. The lock uses the NixOS
`skein-lock` PAM service. If login fails, select the previous generation
in the boot menu or use SSH for the rollback described above.

Hyprland uses the virtual GPU. On VMSVGA, sharing graphics buffers between
clients and the compositor failed at login and in the desktop. Cage uses
Pixman and the two Quickshell processes use Qt Quick software rendering.
Kitty also uses software rendering so the rebuild review works on this
controller.

Skein's shell draws the wallpaper, here as on every system. It reads the
selected image and fit on startup, and the packaged wallpaper commands tell
it to reload them. A theme without a background shows its background colour.

Run `tests/vm-wallpaper.sh` from the guest checkout after activation.
It uses a temporary home and headless Sway session to check the packaged
commands and Quickshell image loader. It checks GTK preferences with the
GSettings keyfile backend so it leaves the session's dconf database alone.
The VM supplies the desktop schemas, adw-gtk3 and Yaru. White and Vantablack
use Yaru and Yaru Dark because the packaged icon set lacks their gray variants.

To check the visible desktop, choose
a different theme, wallpaper and fit in Settings → Appearance. Verify that
the image changes immediately and that the selection survives a rebuild
and a fresh login.

## AI integration

The `vm` configuration defaults to `skein.ai.enable = false`. The `vm-ai`
configuration extends it with that option set to true. Both use the same
desktop and user. The enabled configuration adds the Core, Agents panel,
usage reader, shortcut, crash watcher, shared instructions (for Codex too),
Skein's two skills, and the shared skills with the coordinator's worker for
Claude. `brain` and `sync` are left out: they need the `brain` command and the
notes vault. The shared files are links into `~/Projects/dotfiles`, so they
lead nowhere without that clone. It installs no agent or model and needs no
account.

In Settings → Agents, review the change in Kitty. The equivalent commands
are `skein-exec skein-ai on` and `skein-exec skein-ai off`. They build from
`~/Projects/dotfiles`, show the package changes and ask before switching
the running system and boot default to the reviewed store path. Declining
leaves both unchanged. Run `skein-exec skein-ai` to print the installed state.
A locked session picks up the new shell after you unlock it.

Off removes the managed links and leaves user files, installed clients and
credentials alone. A personal file at a managed path blocks activation
instead of being overwritten. Older boot generations can still contain the
Core. Select the matching flake output on future rebuilds to keep the choice.

For a temporary check, build both configurations in the VM checkout.
Run these commands only in an unlocked test session without a client,
account, custom skills at the managed paths or a model runtime. Allow the
bar to start after each activation and use a fresh login for the checks.

```sh
nix build --no-link --print-out-paths \
  .#nixosConfigurations.{vm,vm-ai}.config.system.build.toplevel
sudo nixos-rebuild test --flake .#vm-ai
tests/vm-ai.sh on
sudo nixos-rebuild test --flake .#vm
tests/vm-ai.sh off
tests/vm-desktop.sh
```
