# Skein's two branches

What differs between Skein's `nobara` and `arch` branches, as input for the single main branch with one adapter per
distribution (phase 4 in `TODO.md`). It comes from reading the code; nothing was run on either distribution.

| | Files |
|---|---|
| Identical on both | 857 |
| Changed | 43 |
| Only on `nobara` | 17 |
| Only on `arch` | 8 |

`master` has nothing of its own: only merge commits of `nobara`. To see the current differences, run this in the Skein
repository:

```bash
git diff -M --stat origin/nobara origin/arch
```

## Shared

The 857 identical files are the shared core: the Quickshell shell except its Display page, the greeter's QML, the
Hyprland configuration, themes, wallpapers, `skeinctl`, the agent helpers and skills, and most of `libexec/`.

Some of them already ask the running system which distribution it is, which is the pattern the adapter can follow:
`skein-about-info`, `skein-about-packages`, `skein-os-name`, `skein-launch-wifi`, `skein-bar-network`.

### Shared files that assume one distribution

Identical on both branches, so a diff does not show them.

| File | Problem |
|---|---|
| `lib/browser.sh` | **Probably a bug on Arch.** Web apps fall back to `chromium-browser.desktop`, Fedora's name. The rest of the `arch` branch uses `chromium.desktop`, so they should fail to open when the default browser is Chromium or Firefox |
| 14 migrations | They use dnf, COPR or rpm. A new install marks them all as done, so only an older Arch install could run them |
| `skein` and `diagnose-crash` skills, `detect-keyboard-layout.sh` | Their text says Fedora or Nobara |
| `skein-bar.service`, `skein-fcitx5.service`, `skein-hyprland-monitor.service`, `default/bash/`, `default/greeter/shell.qml`, `install/config/theme.sh`, `skein-dock` and others | Fixed `/usr` paths. Fine on both of these, not on NixOS (4.6) |

The migrations: 1757485855, 1758097171, 1767603395, 1767775881, 1767867303, 1769590041, 1777021564, 1783063963,
1783391723, 1783461138, 1785113563, 1791415600, 1791417000, 1791440000.

## Distribution-specific

These differences are real and belong in the adapters.

| Area | Nobara and Fedora | Arch | Files |
|---|---|---|---|
| Start of the install | dnf | pacman, branch `arch` | `boot.sh`, `install.sh`, `install/preflight/all.sh` |
| Supported systems | Fedora or Nobara 44, x86_64 and aarch64 | Arch, x86_64, no other login manager enabled | `install/preflight/guard.sh` |
| Repositories | COPR | Full upgrade, then builds `yay` | `install/preflight/dnf.sh`, `install/preflight/pacman.sh` |
| Package lists | 72 names are the same; the rest are mostly other names for the same thing, plus groups | The Hyprland tools come from the normal repositories | `install/skein-base.packages`, `install/skein-base.groups`, `install/skein-copr.packages`, `install/skein-aur.packages` |
| Package install | Nobara exceptions, a version lock on `glaze-devel` | Plain install | `install/packaging/base.sh`, `migrations/1793372101.sh`, `migrations/1791470000.sh` |
| Removed packages | Fedora only | None | `install/skein-removed.groups`, `install/skein-removed.packages`, `install/post-install/clean-up.sh` |
| Installing one package | dnf | pacman and yay | `libexec/skein-pkg-install`, `libexec/skein-pkg-remove`, `libexec/skein-default-browser`, `libexec/skein-default-editor`, `libexec/skein-default-terminal` |
| System updates | `nobara-sync` or dnf5, with security advisories | yay or pacman, advisories always empty | `lib/update.sh`, `libexec/skein-update-system-pkgs`, `libexec/systemd/skein-update-check`, `libexec/waybar/skein-waybar-update` |
| Fingerprint and security keys | authselect | Edits `/etc/pam.d` | `libexec/skein-setup-security-fingerprint`, `libexec/skein-remove-security-fingerprint`, `libexec/skein-setup-security-fido2`, `libexec/skein-remove-security-fido2` |
| Keyring | GNOME Keyring, or KWallet on Nobara | GNOME Keyring | `install/login/login-keyring.sh`, `libexec/skein-greeter` |
| SELinux | A policy for the keyring | None | `install/login/selinux.sh`, `install/login/selinux/local_skein_gnome_keyring.te`, `install/login/all.sh` |
| Password prompt agent | One path | Another path, and the package's own autostart is hidden | `config/systemd/user/skein-polkitagent.service`, `config/autostart/xfce-polkit.desktop` |
| Removing KDE | Nobara only | None | `libexec/skein-remove-kde`, `bin/skein-remove-kde`, `bin/omadora-remove-kde` |
| Network | iwd on Fedora, NetworkManager on Nobara | NetworkManager | `install/config/hardware/network.sh` |
| Services | Already enabled | Enables power profiles and Bluetooth | `install/config/hardware/power.sh` |
| Default apps | Nobara keeps the user's; Chromium's Fedora name | Sets them; Chromium's Arch name | `install/config/mimetypes.sh` |
| Boot splash | Set on Fedora, Nobara keeps its own | Not done yet | `install/login/plymouth.sh` |
| Text and reports | | | `README.md`, `FAQ.md`, `libexec/skein-debug`, `libexec/systemd/skein-hyprland-monitor-watch` |
| `socat` for older installs | A migration | None | `migrations/1793372200.sh` |

## Accidental

Nothing about the distribution explains these. The main branch should have one version of each.

**On `nobara`, missing on `arch`:**

| What | Files |
|---|---|
| Arranging the monitors in Settings, with exact saved positions and the main monitor set for X11 apps | `config/quickshell/skein/MonitorLayout.js`, `config/quickshell/skein/MonitorLayoutEditor.qml`, `config/quickshell/skein/DisplayPage.qml`, `libexec/skein-monitors-set`, `libexec/skein-xwayland-primary`, and its call in `libexec/systemd/skein-hyprland-monitor-watch` |
| The update panel refreshes after a failed update | `libexec/skein-update` |
| A failed firmware update no longer stops the whole update | `libexec/skein-update-firmware` |
| `SKEIN_NO_REBOOT`, to install without the restart at the end | `install/post-install/reboot.sh` |
| GitHub login during the install | `install/config/github-login.sh`, `install/config/all.sh`, `migrations/1791480000.sh`, and `gh` in the package list |

**Other drift:**

- `libexec/skein-menu`: the Style menu on `arch` still has Theme, Terminal Font and Background. `nobara` moved them to
  Settings.
- `libexec/skein-update-system-pkgs`: the NVIDIA version check is written twice, slightly differently.
- `install/login/systemd.sh`: `arch` has a leftover `if true`.
- `install/packaging/cargo.sh`: `arch` builds `impala`, which manages iwd, although it uses NetworkManager.
- `libexec/skein-xwayland-primary` needs `xrandr`, which no package list names. Without it the script does nothing and
  says nothing.

## To decide before 4.3

1. **SDDM on Arch.** `arch` can keep SDDM with a Skein theme instead of Skein's own login screen: `default/sddm/skein/Main.qml`,
   `default/sddm/skein/metadata.desktop`, `default/sddm/skein/theme.conf`, `libexec/skein-sddm-theme`,
   `libexec/skein-login-theme`, `install/login/session.sh` and a menu entry. Its documentation names a
   `skeinctl theme login` command, and says that the login theme follows the desktop's; no code for either was found.
   Recommendation: drop it, so there is one login screen to maintain.
2. **The Style menu.** Recommendation: `nobara`'s version, with those entries only in Settings.
3. **Restarting after the install.** Arch and Fedora restart by themselves, Nobara does not. Recommendation: ask
   everywhere, and let `SKEIN_NO_REBOOT` skip the question.

## Checks

`tests/check.sh` and its workflow are the same on both branches and check the shared code. They do not run the
installers, the updates or Hyprland itself, so moving the distribution-specific parts (4.3) still needs a test on a real
system (4.5).
