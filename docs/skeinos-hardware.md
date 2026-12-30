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
Gaming and Hybrid bring 32-bit graphics. Laptops and machines with a second graphics card come in step 9.5.

## Intel and AMD

NixOS sets up the kernel driver, firmware and Mesa for both. Gaming and Hybrid bring 32-bit graphics.

| Cards in the report | Driver | Added by SkeinOS | Tested |
|---|---|---|---|
| Intel graphics | `i915` or `xe`, Mesa | `intel-media-driver` for hardware video decoding | built, not run on a physical card |
| AMD graphics | `amdgpu`, Mesa with RADV | nothing | built, there is no card to test on |
| NVIDIA graphics | see [NVIDIA](#nvidia) | see [NVIDIA](#nvidia) | built, not run on a physical card |

`intel-media-driver` covers Intel graphics from Broadwell (2014) on. Older Intel graphics work without hardware video
decoding.

## Do not publish a raw report

It can contain serial numbers and network addresses, and this repository is public. Never commit one. For a test
report, keep only the processor fields and what identifies each graphics card:

```sh
jq '{version, system, virtualisation, hardware: {cpu: .hardware.cpu,
  graphics_card: [.hardware.graphics_card[]? | {vendor, device, driver_modules}]}}' facter.json
```

## Tests

`tests/skeinos-hardware.sh` checks the module on the reports in `tests/hardware/`.

Untested: both physical reports there (`amd.json` and `intel.json`) are handwritten, and no microcode has been loaded
on a physical machine yet.

No graphics driver has run on a physical card: the systems are only evaluated and built. There is no AMD card to test
on. The NVIDIA reports (`nvidia-*.json`) are handwritten too.
