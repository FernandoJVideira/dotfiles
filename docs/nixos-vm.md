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
mkdir -p "$trial/nix/hosts"
cp flake.nix flake.lock "$trial/"
sed 's/\[ pkgs.git \]/[ ]/' nix/hosts/vm.nix > "$trial/nix/hosts/vm.nix"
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
