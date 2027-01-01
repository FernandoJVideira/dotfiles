# SkeinOS on physical hardware

NixOS reads a hardware report from `nixos-facter` and sets up the machine from it. SkeinOS adds no detection of its
own.

## Make a report

On the machine, as root:

```sh
sudo nix run nixpkgs#nixos-facter -- -o facter.json
```

A host imports `nixosModules.default` and `nix/skeinos/hardware.nix`, and sets `hardware.facter.reportPath` to the
report. Without a report the build fails. The VirtualBox guest uses `nix/skeinos/hardware-vm.nix` instead.

## A physical host

The host keeps its own flake outside this repository, for example in `/etc/nixos`, with its disks and boot loader.
Replace the `<...>` parts:

```nix
{
  inputs.dotfiles.url = "github:<owner>/dotfiles";
  inputs.nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  inputs.dotfiles.inputs.nixpkgs-unstable.follows = "nixpkgs-unstable";
  outputs = { dotfiles, ... }: {
    nixosConfigurations.<host> = dotfiles.inputs.nixpkgs.lib.nixosSystem {
      modules = [
        dotfiles.nixosModules.default
        "${dotfiles}/nix/skeinos/hardware.nix"
        ./hardware-configuration.nix # the disks, from nixos-generate-config
        {
          hardware.facter.reportPath = ./facter.json;
          boot.loader.systemd-boot.enable = true; # or the loader the machine has
          skein = builtins.fromJSON (builtins.readFile ./skein.json);
          services.xserver.xkb.layout = "<layout, for example pt>";
          system.stateVersion = "<the release first installed>";
        }
      ];
    };
  };
}
```

The two `nixpkgs-unstable` lines give the agents a version of their own. Without them, updating `dotfiles` can move the
agents back to older versions.

`skein.json`, next to the flake, holds the profile (`minimal`, `work-development`, `gaming` or `hybrid`), the AI
choice and the agents. If the folder is a Git repository, add the file to it.

```json
{ "profile": "gaming", "ai": { "enable": false, "clients": ["claude-code", "codex"] } }
```

`services.xserver.xkb.layout`, with `services.xserver.xkb.variant` if needed, sets the keyboard of the login screen and
of Hyprland. Without it both use `us`.

Everything in the flake's folder is copied to the Nix store, which every user can read. Keep password hashes and other
secrets out of it.

The desktop user is `dev`. Give it a password before the first start: `users.users.dev.hashedPasswordFile`, pointing to
a file outside the flake's folder that only root can read. NixOS uses it only when it creates the account. The editor
and tmux settings are links into `~/Projects/dotfiles`, so `dev` also needs a clone of this repository there. Update the
clone with `git pull`; a rebuild does not.

To use the Zsh and Fastfetch files of this repository too, instead of Skein's, add
`imports = [ { skein.dotfiles.enable = true; } ];` to `host.nix`.

Skein's AI and profile switches (`skein-ai on|off` and `skein-profile <name>`) build this flake from a copy with the new
choice, without updating its lock file. The attribute must be named after the host name. They show the package changes and
ask. A yes writes `skein.json` and switches. Other pending edits in the folder are built too.

Coding agents are managed with `skein-core install|update|remove <agent>`, `skein-core default` chooses one, and
`skein-core login claude` or `codex` starts that agent's own sign-in. Here `skein-core` calls `skein-ai` to install,
update and remove. With AI off there is no `skein-core`, so use `skein-ai` through `skein-exec`:

```sh
skein-exec skein-ai install codex   # also: claude opencode agy copilot crush cursor-agent grok muse omp pi
skein-exec skein-ai remove codex    # its logins, settings and data stay
skein-exec skein-ai update          # all agents from Nix together; nothing else in flake.lock moves
```

They work like the switches above, except that `update` writes `flake.lock` instead of `skein.json`. They exit 0 only
when the change is applied or already so. Ori is not in Nixpkgs.

The bar's update button runs Skein's update. For the system it updates every input of your flake, and keeps your
profile, AI choice and agents. It builds the new system, shows what changes and asks. A no changes nothing and ends the
update. A yes writes `flake.lock` and switches. The button also updates Flatpak, Cargo and firmware where the machine
has them. Its number counts the flake inputs that moved, such as `dotfiles`, plus those updates. It does not count Nix
packages. The check only compares revisions, and downloads no system update until you click. To go back, run the
rollback command below, and put the old `flake.lock` back. Otherwise the next rebuild brings the update back.

Local models are up to you. Skein installs no program for them, such as Ollama or LM Studio, downloads no model and starts no
model server, whether AI is on or off. To use one, add it to your own configuration.

To go back, run `sudo nixos-rebuild switch --rollback --no-flake --no-reexec`, then set `skein.json` back by hand.
Otherwise the next rebuild brings the choice back.
The boot menu shows the newest 10 generations; set `boot.loader.systemd-boot.configurationLimit` in your own
configuration to change that number. Older generations stay on the disk until you delete them.

A switch that brings a new Skein or Quickshell restarts the bar by itself, and on a locked session it waits until you
unlock. A new Hyprland needs a new login.

## What NixOS sets from it

On a physical machine:

- AMD or Intel processor microcode
- redistributable firmware
- the KVM module, `kvm-amd` or `kvm-intel`
- the disk drivers needed early in boot

NetworkManager keeps DHCP, so the report's DHCP setup is switched off. Hybrid cores are left to Linux's scheduler.
Nothing is overclocked or undervolted.

## NVIDIA

The PCI device ID of the card in the report decides the driver:

| Device ID | Cards | Driver (`hardware.nvidia.branch`) | Kernel module |
|---|---|---|---|
| `1E00` and up | Turing and newer | `stable` | open |
| `1340` to `1DFF` | Maxwell to Volta | `legacy_580` | closed |
| below `1340` | Kepler and older | none, nouveau | |

With several NVIDIA cards, one Maxwell to Volta card selects `legacy_580` for all. A Kepler or older card beside a
supported one is not used. A host overrides the choice by setting `hardware.nvidia.branch` and `hardware.nvidia.open`.
Gaming and Hybrid bring 32-bit graphics. With a second card, see [Several graphics cards](#several-graphics-cards).
SkeinOS turns on `hardware.nvidia.powerManagement.enable` for supported cards so that their outputs return after a
suspend.

## Intel and AMD

NixOS sets up the kernel driver, firmware and Mesa for both. Gaming and Hybrid bring 32-bit graphics.

| Cards in the report | Driver | Added by SkeinOS | Tested |
|---|---|---|---|
| Intel graphics | `i915` or `xe`, Mesa | `intel-media-driver` for hardware video decoding | run on a physical laptop: Wayland, Vulkan and video decoding |
| AMD graphics | `amdgpu`, Mesa with RADV | nothing | built, there is no card to test on |
| NVIDIA graphics | see [NVIDIA](#nvidia) | see [NVIDIA](#nvidia) | `legacy_580` run on a physical laptop; `stable` built only |

`intel-media-driver` covers Intel graphics from Broadwell (2014) on. Older Intel graphics work without hardware video
decoding.

## Several graphics cards

One card draws the desktop. The first rule that applies chooses it:

1. The host names it in `skein.graphics.primary`.
2. There is only one card.
3. Every screen in the report is attached to the same card: that card.
4. The machine is a laptop with exactly one card that is not NVIDIA: that card.
5. Otherwise the build stops, lists the cards and asks for `skein.graphics.primary`.

The host names a card by its PCI address, as printed in that list:

```nix
skein.graphics.primary = "0000:00:02.0";
```

Nix does not take this line in the same `{ ... }` as `skein = builtins.fromJSON ...`. Give it its own block in `modules`:
`{ skein.graphics.primary = "0000:00:02.0"; }`.

`/etc/skein/graphics` lists every card and marks the desktop's one. With two or more cards Hyprland gets all of them,
the chosen one first. This is about graphics cards only, not the Hybrid software profile.

When an Intel or AMD card draws the desktop and a supported NVIDIA card is present, `nvidia-offload <program>` runs a
program on the NVIDIA card. For a Steam game, put `nvidia-offload %command%` in its launch options. With two Intel or
AMD cards, Mesa's `DRI_PRIME=1 <program>` does the same.

With Gamescope, `nvidia-offload` goes after the `--`; in front of `gamescope` it leaves the game without a window:

```
gamescope -W 1920 -H 1080 -f -- nvidia-offload gamemoderun mangohud %command%
```

If a native OpenGL game still stays on the Intel or AMD card, `SDL_VIDEODRIVER=x11` in front of `nvidia-offload` can
move it.

Limits:

- The NVIDIA card is not powered down when idle. On some laptops the external ports belong to it.
- A card's address changes if it moves to another slot. Make the report again then, or Hyprland may not start until the
  old address is corrected from a text console or an earlier generation.
- The login screen does not follow the choice.

## Do not publish a raw report

It can contain serial numbers and network addresses, and this repository is public. Never commit one. For a test
report, keep only what the filter below keeps: the processor, each graphics card and its PCI address, which card each
screen is on, and whether the machine is a laptop:

```sh
jq '{version, system, virtualisation, hardware: {
  system: {form_factor: .hardware.system.form_factor},
  cpu: .hardware.cpu,
  graphics_card: [.hardware.graphics_card[]? | {index, sysfs_bus_id, vendor, device, driver_modules}],
  monitor: [.hardware.monitor[]? | {attached_to}]}}' facter.json
```

## Tests

`tests/skeinos-hardware.sh` checks the module on the reports in `tests/hardware/`.

`laptop-intel-nvidia.json` is a trimmed recording of a physical laptop. `amd.json`, `intel.json` and `nvidia-*.json`
are handwritten.

On hardware, a laptop with Intel graphics and an NVIDIA card has run the desktop, both graphics drivers and Intel
microcode. AMD graphics and AMD microcode are untested on hardware: there is no AMD card to test on.
