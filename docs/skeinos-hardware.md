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

## Do not publish a raw report

It can contain serial numbers and network addresses, and this repository is public. Never commit one. For a test
report, keep only the processor fields:

```sh
jq '{version, system, virtualisation, hardware: {cpu: .hardware.cpu}}' facter.json
```

## Tests

`tests/skeinos-hardware.sh` checks the module on the reports in `tests/hardware/`.

Untested: both physical reports there (`amd.json` and `intel.json`) are handwritten, and no microcode has been loaded
on a physical machine yet.
