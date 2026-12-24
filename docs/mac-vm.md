# The virtual Mac for testing the bootstrap

A disposable macOS in [Tart](https://tart.run), to run `bootstrap.sh` on a clean Mac without touching the real one.
There are two machines:

- `skein-clean`: macOS with an account and nothing else. Never test in it; it is the state to go back to.
- `skein-test`: a clone of it, where the tests run. Throw it away after each one.

A clone takes seconds and almost no disk space, because APFS only stores what changes afterwards.

Tart's ready-made images are not used: they already have the Command Line Tools and an `admin` account, and some
have Gatekeeper turned off, so they are not a clean Mac.

## Create the clean one, once

```bash
tart create skein-clean --from-ipsw latest --disk-size 120   # downloads macOS from Apple
tart set skein-clean --cpu 6 --memory 16384 --display 1440x900
tart run skein-clean
```

In Apple's setup assistant:

- The account name must be `fvideira`: the Flake is for that user, and the bootstrap refuses any other.
- Use a password made up for this machine, not a real one.
- Skip the Apple Account, and FileVault if it asks.

Install nothing. Then shut it down from the Apple menu, not by closing the window.

## Run a test

```bash
tart clone skein-clean skein-test
tart run skein-test
```

In the virtual Mac's Terminal, get `bootstrap.sh` on its own, as a new Mac would:

```bash
curl -fLO https://raw.githubusercontent.com/FernandoJVideira/dotfiles/master/bootstrap.sh
bash bootstrap.sh
```

To test a branch, put its name in the address instead of `master`. The script still clones `master`, so switch the
clone to the branch before going on:

```bash
git -C ~/Developer/Personal/dotfiles switch <branch>
~/Developer/Personal/dotfiles/bootstrap.sh
```

Only pushed commits get there this way.

## Reset

Shut the test machine down, then:

```bash
tart delete skein-test
tart clone skein-clean skein-test
```

To keep a state halfway, such as "Nix installed", shut it down and clone it under another name:
`tart clone skein-test skein-with-nix`.

## Good to know

- Apple allows two virtual Macs running at the same time on one Mac.
- Virtual machines do not run inside it, so OrbStack installs but cannot start its own.
- Do not put real tokens in `skein-clean`: every clone would have them.
- `tart list` shows the machines and their size. They are in `~/.tart/vms`, and the macOS download is in
  `~/.tart/cache`.
