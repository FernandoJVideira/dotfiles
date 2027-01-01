# Setting up and running the Mac

One command sets this Mac up, changes it later and helps you back when something fails:

```bash
./bootstrap.sh
```

It checks the Mac, builds the configuration, shows what would change, and asks before it changes anything.

1. [Before you start](#before-you-start)
2. [A new Mac](#a-new-mac)
3. [What it changes](#what-it-changes)
4. [Changing something](#changing-something)
5. [Updating](#updating)
6. [Running it again](#running-it-again)
7. [When something goes wrong](#when-something-goes-wrong)
8. [Known limitations](#known-limitations)

## Before you start

| Needed | Details |
|---|---|
| Mac | Apple silicon. Intel is refused, because Lix, the version of Nix used here, no longer supports it |
| macOS | 27. Another version gives a warning: only 27 has been tested |
| Account | An administrator called `fvideira`; the configuration is written for that name. Do not run it as root |
| Disk | At least 15 GB free, or it stops. A new Mac needs about 40 GB with all the apps |
| Network | For Nix's packages, Homebrew's apps and GitHub |

Have these ready. You can skip each one and run the script again later:

- a Proton Pass personal access token that can read the vault `SSH`, for your SSH keys and the Brain
- a Gitea token with the `package` scope, for `~/.npmrc`
- your Affinity Photo 2 licence
- the Dank Mono files, for the ignored `fonts/` folder. It is a paid font, so it is never in Git. Without it, Kitty and
  Zed use JetBrainsMono Nerd Font.
  The installed copy is marked as monospaced, because Kitty skips it otherwise; your file is not changed.
- FileVault turned on first, if you want the disk volume that Nix gets to be encrypted

## A new Mac

A new Mac has no git to clone with, so download one file and run it:

```bash
curl -fsSLO https://raw.githubusercontent.com/FernandoJVideira/dotfiles/master/bootstrap.sh
bash bootstrap.sh
```

It asks before each of these steps:

1. **Apple's Command Line Tools**, which contain git. Apple's own window installs them.
2. **The folder for this repository.** Press Enter for `~/Developer/Personal/dotfiles`. Your config files will link into
   it, so it has to stay there. For another folder, change `skein.checkout` in `nix/hosts/mac.nix` too.
3. **Lix (Nix).** The version is pinned and both downloads are checked against a hash. The installer shows its own plan
   and asks again.
4. **The switch**, after a preview of everything it changes. The profile and the AI choices are in the preview; to change
   them, answer no, edit `nix/hosts/mac.json` (profile, AI integration, agent apps) and run
   `./bootstrap.sh`.
5. **What Nix does not set up**, such as the login to Proton Pass, the first theme and Affinity Photo 2.

During the switch, Homebrew downloads all the apps before it installs the first one. It can show nothing new for many
minutes. Leave it running.

Some things only you can do. The script lists the ones that apply at the end:

- allow Hyprspace to control the Mac, in System Settings
- open Spotify once, then run `spicetify-theme-sync`
- get Reeder, uBlock Origin Lite and Proton Pass for Safari from the App Store. The script opens the first page and
  prints links to the others. Turn the last two on in Safari's settings, under Extensions
- log out and in once, so that all of macOS's settings show, the keyboard layout among them

## What it changes

| Part | What happens |
|---|---|
| Nix | A `/nix` volume, hidden build users, a background service, and Nix's lines in the system's shell files |
| Packages and fonts | Command-line tools, languages and some apps come from Nix |
| Homebrew | Installed when it is missing, then used for the apps that work better from there |
| Dotfiles | Files in your home folder become links into this repository |
| macOS's settings | Menu bar, Dock and its apps, icon style, Finder, trackpad, windows, keyboard layout and shortcuts |
| Background services | The bar, the window borders and the Proton Pass SSH agents. Apps such as Cloudflare WARP bring their own |
| `~/.ssh/config` | One line is added, so that it reads `~/.ssh/config.d`. The rest stays yours |
| `~/.claude/settings.json` | This repository's hooks and settings, only while the AI integration is on. The rest stays yours |

- **Your files are not deleted.** One that is where a link should go is moved into a backup first.
- **Apps are not removed.** When Homebrew has something that `nix/homebrew.nix` does not list, the switch refuses to run
  and names it.
- **An app you installed yourself** that is also on the list stops the switch before it starts. Remove that copy first;
  its settings stay.
- **Passwords and tokens** never go into the repository, a log or `/nix/store`. [Where they are](#where-passwords-and-tokens-are)
  instead.

`./bootstrap.sh --check` only looks. `./bootstrap.sh --dry-run` also builds and shows the changes; the build is stored in
`/nix/store`, but nothing is activated.

## Changing something

| To change | Edit | Then |
|---|---|---|
| a dotfile that is already linked | the file in this repository | nothing, it is live |
| a new dotfile | add it to a folder that `nix/dotfiles.nix` links | `git add`, then switch |
| a command-line tool or a language | `nix/home.nix` | switch |
| a Homebrew app | `nix/homebrew.nix` | switch |
| a macOS setting or the Dock's apps | `nix/macos-settings.nix` | switch |
| the profile, the AI integration | `nix/hosts/mac.json` | switch |
| the agent apps | `nix/hosts/mac.json`, or [`skein-ai`](#agents) | switch |

To switch, run `./bootstrap.sh`, read the preview and answer yes. `./bootstrap.sh --dry-run` shows the same preview
without the question.

What Nix does then: it builds a complete new system in `/nix/store` next to the one that runs, and a switch makes the Mac
use it. The old one stays there, which is what makes going back possible.

Good to know:

- **Nix only sees files that Git knows about.** `git add` a new file, or it is as if it did not exist.
- **To find a package:** `nix search nixpkgs <name>`.
- **To remove a Homebrew app,** delete its line, run `brew uninstall --cask <name>`, then switch. Without the second step
  the switch is refused.
- **A setting changed in System Settings** lasts until the next switch, when it is one of those in
  `nix/macos-settings.nix`. Light or dark mode is not: `theme` controls it. When you changed one by hand and want Nix's
  value back, `./bootstrap.sh` sees no difference, so run `sudo darwin-rebuild switch --flake .#mac`.
- **An app in the Dock's list** that is not installed is left out until a later switch finds it.
- **Turning the AI integration off** removes its links, hooks and settings. The agent apps and your own files stay.
- **Zed's settings** are a file of their own. `zed-settings-save` copies them here, without the SSH connections.
- **The Laravel CLI** is not in nixpkgs. Its version and hash are in `nix/laravel-cli.nix`. When `laravel new` offers to
  update itself, answer no, because that installs a second copy outside Nix.
- **The Gitea server's SSH key** is pinned in `nix/mac.nix`. When the server gets a new one, change it there and switch.

`sudo darwin-rebuild switch --flake .#mac` also switches. It skips the preview, the question and the backup, and stops
when one of your files is in the way.

### The AI integration

The Skein icon's menu in the bar has **Agents…**. It opens a card that shows whether AI is on and, when it is, the
installed agents and their versions. Each agent has buttons: **Default** chooses the default agent, or none when you
press it again; **Start**, **Update** and **Remove** open Kitty and run `skein-core`. **Start** uses `~/Developer`
when it exists, otherwise your home folder. An agent that is not installed has **Install**. The button at the top opens
Kitty and runs one of these, which you can also type:

```bash
skein-ai on
skein-ai off
skein-ai status   # the running choice, the chosen one and whether a switch is unfinished, as JSON
```

`skein-ai` writes the choice to `nix/hosts/mac.json` and runs `./bootstrap.sh`, so you see the preview and are asked
before anything is switched. The preview includes every other change in the checkout. When you answer no, the build
fails or you close the window, the file gets its old choice again. When a switch stops halfway and the new system is
already the newest one, the file keeps the new choice; run `./bootstrap.sh` to finish the switch or go back. When
`skein-ai` itself is killed, the new choice stays in the file and the card says that it is not applied yet.

Hammerspoon keeps the card's old code until it restarts. After an update that changes the card, run:

```bash
killall Hammerspoon; sleep 1; open -g -a Hammerspoon
```

### Agents

Coding agents come from nixpkgs-unstable. Manage them with `skein-core install|update|remove <agent>`, and choose one
with `skein-core default`. `skein-core login claude` or `codex` starts that agent's own sign-in, now or later; the agent
keeps the login itself, and Skein never sees it. On the Mac `skein-core` calls `skein-ai` to install, update and remove.
With AI off there is no `skein-core`, so use `skein-ai` directly:

```bash
skein-ai install codex   # also: claude opencode agy copilot crush cursor-agent grok muse omp pi
skein-ai remove codex    # its logins, settings and data stay
skein-ai update          # newer versions
```

Each shows the changes and asks. A no, a failure or a closed window puts `nix/hosts/mac.json` or `flake.lock` back.
Ori is not in Nixpkgs. Herdr and T3 Code are apps in `mac.json` too, but these commands leave them as they are.

`update` moves only `nixpkgs-unstable`, so every agent from Nix, `mole-cleaner` and `proton-pass-cli` move
together. It leaves a changed `flake.lock` for you to commit.

Local models are up to you. Skein installs no program for them, such as Ollama or LM Studio, downloads no model and starts no
model server, whether AI is on or off. To use one, install it yourself. If it comes from Homebrew, add it to
`nix/homebrew.nix` too: a switch refuses to run while Homebrew has something that is not listed there.

## Updating

```bash
upd                    # Homebrew's apps, draft, and all of Nix's inputs
upd nixpkgs-unstable   # the same, but only that one input of Nix
```

`upd` upgrades Homebrew's apps and `draft` at once. For Nix it only writes newer versions into `flake.lock` and shows what
would change. Then:

- **Take the update:** run `./bootstrap.sh`, and commit `flake.lock` when everything works.
- **Drop it:** `git checkout flake.lock`. Homebrew's apps keep their new versions.

`skein-core`, which starts Claude Code with the notes that match a task, comes from the Skein repository. `upd skein` gets its
newest version from there.

When Homebrew itself comes from Nix, `upd` updates it through `flake.lock` as well. To get changes that were made on
another machine, run `git pull`, then `./bootstrap.sh`.

## Running it again

You can run `./bootstrap.sh` at any time. It does not repeat what is done, and when nothing differs it changes nothing.
You can also stop it at any point, with Ctrl-C or by closing the terminal. It says what was done and what was not, and the
next run continues. Only one run at a time can change things.

## When something goes wrong

Every switch through `./bootstrap.sh` first saves what you need to go back, in `~/.local/state/dotfiles`:

| File | What it is for |
|---|---|
| `go-back.txt` | the exact commands to return to the system from before the last switch |
| `macos-settings.sh` | puts back macOS's settings from before Nix |
| `backups/<date>/restore.txt` | the commands that return your own files |
| `previous-system` | keeps that older system from being cleaned up |

### The switch failed

The script asks whether to go back. Press Enter for yes: the previous system becomes active again and your moved files
return. Homebrew apps that were installed meanwhile stay. The reason for the failure is in the output above the question.

On a new Mac there is no earlier system to go back to. Fix the reason and run `./bootstrap.sh` again.

### It was interrupted

Run `./bootstrap.sh` again, also after a power cut. It sees the unfinished switch and asks: `f` finishes it, `b` goes back,
and Enter leaves everything as it is.

### The new system works badly

Go back one system:

```bash
sudo darwin-rebuild switch --rollback
```

Or run the first command in `~/.local/state/dotfiles/go-back.txt`, which returns to the system from before the last
`./bootstrap.sh` switch, also when you have switched with `darwin-rebuild` since.

Then undo the change in this repository too, with `git revert` or `git checkout`. Otherwise the next switch brings it back.

Going back does not change Homebrew's apps, macOS's settings, or files you edited in this repository.

### An update broke something

Go back as above, then drop the new versions:

```bash
git checkout flake.lock              # when it is not committed yet
git checkout <commit> -- flake.lock  # when it is: a commit from before the update
```

`./bootstrap.sh --dry-run` should then say that this is the system already running, unless something else changed too.

### macOS's settings should be as before Nix

First go back to a system without them, or remove them from `nix/macos-settings.nix` and switch. Otherwise the next switch
sets them again. Then run this, and log out and in:

```bash
bash ~/.local/state/dotfiles/macos-settings.sh
```

### A file of yours is gone

It was in the way of a link, so it was moved into a backup. The newest `restore.txt` in `~/.local/state/dotfiles/backups`
has the command for each file. Go back to the older system first, so that the link is not in its place. The five newest
backups are kept, plus every one that holds a moved file.

### Homebrew should not come from Nix

A Mac that had no Homebrew gets one from Nix. One that was already there is replaced only when
`skein.takeOverHomebrew = true` is in `nix/hosts/mac.nix`. Going back to an older system does not undo either. Turn the
option off, then run the commands from `go-back.txt`. For an Apple silicon Mac they are:

```bash
sudo rm /opt/homebrew/bin/brew /opt/homebrew/Library/Homebrew /opt/homebrew/.managed_by_nix_darwin
sudo rm -r /opt/homebrew/Library/.homebrew-is-managed-by-nix
```

Then run the installer from [brew.sh](https://brew.sh), and switch. The apps stay.

### Other problems

| What you see | What to do |
|---|---|
| the Nix daemon does not answer | restart the Mac, then `./bootstrap.sh --check` |
| `/nix` exists but there is no `nix` command | an installation was cut off. The script prints the command that cleans it up |
| a Homebrew app was not installed | run `./bootstrap.sh`. When it sees nothing to switch, `sudo darwin-rebuild switch --flake .#mac` tries again |
| the switch is refused over Homebrew packages | add them to `nix/homebrew.nix`, or uninstall them |
| "Another bootstrap.sh is running" | finish or stop the other one |
| the Proton Pass agent does not answer | run `./bootstrap.sh`. It tries the saved token and asks for a new one when it no longer works |
| Hyprspace does not arrange windows | run `./bootstrap.sh`. It says which permission is missing |

For problems with the tools themselves, see [guide.md](guide.md#when-something-looks-wrong).

## Where passwords and tokens are

None of them is in this repository or in `/nix/store`. Use the Keychain or Proton Pass when a program can. What has to
stay in a file must be readable only by you.

| What | Where |
|---|---|
| Proton Pass's token | Login Keychain |
| SSH keys | Proton Pass, served by its two SSH agents: vault `SSH` for your own keys, vault `Deploy` for keys that belong to one server or repository |
| GitHub (`gh`) and Docker | Login Keychain |
| Gitea (`tea`) | Login Keychain, but only after a login in the browser: `tea login add --oauth`. With `--token` it is in tea's config file |
| The npm registry's token | `~/.npmrc`. npm cannot read the Keychain. `./bootstrap.sh` offers to make the file private when others can read it |
| Projects | Their own `.env` files, which Git ignores |

**To move an SSH key from a file to Proton Pass:**

1. Import it with a login of your own. The token that the SSH agents use cannot create items, so it gives `NotAllowed`. This
   login lives in a temporary folder and leaves the agents' login alone. Run it in a new terminal window:

   ```bash
   export PROTON_PASS_KEY_PROVIDER=fs PROTON_PASS_SESSION_DIR="$(mktemp -d)"
   pass-cli login
   pass-cli item create ssh-key import --vault-name Deploy --title <name> --from-private-key <file>
   pass-cli logout && rm -r "$PROTON_PASS_SESSION_DIR"
   ```

   When the key has a passphrase, add `--password` to the import. Close the window afterwards.
2. After half a minute, `SSH_AUTH_SOCK=~/.ssh/proton-deploy-agent.sock ssh-add -l` lists it. If not,
   `pass-cli ssh-agent debug --vault-name Deploy` says whether the key is valid. When it is, the running agent missed
   it. Restart the agent, wait ten seconds and list again:

   ```bash
   launchctl kickstart -k gui/$(id -u)/com.proton.pass.deploy-agent
   ```

3. In the host's entry in `~/.ssh/config`, let `IdentityFile` name the **`.pub`** file, and add
   `IdentityAgent ~/.ssh/proton-deploy-agent.sock`. Keep `IdentitiesOnly yes`, so only this key is offered.
4. Connect once. Only when that works, delete the private file. Keep the `.pub` file.

## How it compares with Skein on Linux

The themes come from Skein itself: `theme` uses its palettes, templates, wallpapers and scripts, so a theme has the same
colors on both. Kitty, the prompt, Neovim, Zed, btop, Herdr and Spotify follow it on both.

| | Linux | Mac |
|---|---|---|
| Windows | Hyprland | Hyprspace. Focus and move are `Alt` and `H J K L` here. On Linux they are `Super` and the arrow keys, and `H J K L` is a choice in Settings |
| Workspaces | `Super` and a number | `Ctrl` and a number, because `Cmd` belongs to the apps |
| Bar and its panels | Quickshell | sketchybar, with the same look and simpler panels |
| Theme menu | `Super+Shift+Ctrl+Space` | `Alt+Shift+T`, or the Skein icon in the bar |
| List of the keys | `Super+K` | **Keyboard shortcuts** in the Skein icon's menu |
| Launcher, notifications, lock screen, settings | Skein's own | macOS's own |
| Accent color | The theme's | The nearest of macOS's eight |
| Themes from other people | Files that can run code are left out | Copied completely, so add only themes you trust |

## Known limitations

- **One user.** The account name is written in `nix/`, so another person has to change it there.
- **Removing Nix completely is not tested.** `sudo darwin-uninstaller` and then `sudo /nix/nix-installer uninstall` are
  the tools' own ways. Do the steps in [Homebrew should not come from Nix](#homebrew-should-not-come-from-nix) as well,
  because a Homebrew from Nix stops working without it. [Lix's documentation](https://lix.systems/install/) has more.
- **Homebrew's apps have no way back.** Homebrew installs their newest version, and going back does not touch them.
- **The pinned Homebrew can be older** than the one it replaces.
- **Old systems stay on the disk** until you remove them. `sudo nix-collect-garbage --delete-older-than 30d` does that, and
  afterwards you can no longer go back to them.
- **Not everything can be pinned.** Affinity Photo 2 is downloaded from Affinity, which can take it offline. Then the
  script warns and goes on, and you can get it from your Affinity account.
- **Some apps are installed by hand:** League of Legends, Teamfight Tactics and the Riot Client, which need your account
  and update themselves, and the owner's own apps, Orchestra and NotProton. The switch ignores them.
- **`dbdocs` and `dbml2sql` are not in Nixpkgs.** A project that needs them pins them in its `mise.toml`.
- **macOS asks again for permissions** for apps that come from Nix, such as Kitty, and can do so after an update of them.
- **In a virtual Mac** Kitty does not open. [mac-vm.md](mac-vm.md) explains how to test there.
