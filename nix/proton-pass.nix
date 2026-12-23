# Proton Pass on the command line, and the background services that serve its SSH keys.
# No secret passes through Nix: the login token stays in the login Keychain and is read at start.
{ pkgs, ... }:
let
  # What the agents have in common.
  service = {
    RunAtLoad = true;
    KeepAlive = true;
    ThrottleInterval = 30; # a failed start (offline, revoked token) retries every 30 s
    WorkingDirectory = "/Users/fvideira";
  };
in
{
  environment.systemPackages = [ pkgs.proton-pass-cli ];

  # Serves the keys in the "SSH" vault. Without a usable session it logs in with the token first.
  launchd.user.agents.proton-pass-agent = {
    path = [ pkgs.proton-pass-cli ];
    script = ''
      if ! pass-cli info >/dev/null 2>&1; then
        pat="$(/usr/bin/security find-generic-password -s proton-pass-cli -a pat -w 2>/dev/null)"
        if [ -n "$pat" ]; then
          pass-cli logout --force >/dev/null 2>&1
          PROTON_PASS_PERSONAL_ACCESS_TOKEN="$pat" pass-cli login
        fi
      fi
      exec pass-cli ssh-agent start --vault-name SSH --create-new-identities SSH \
        --socket-path "$HOME/.ssh/proton-pass-agent.sock"
    '';
    serviceConfig = service // {
      Label = "com.proton.pass.agent";
      StandardOutPath = "/tmp/proton-agent.log";
      StandardErrorPath = "/tmp/proton-agent.error.log";
    };
  };

  # Serves the keys in the "Deploy" vault, with the session the agent above logs in to. It waits for
  # that agent to answer: starting both at once let this one log out the session being created.
  launchd.user.agents.proton-pass-deploy-agent = {
    path = [ pkgs.proton-pass-cli ];
    script = ''
      # ssh-add exits with 2 when no agent answers
      while
        SSH_AUTH_SOCK="$HOME/.ssh/proton-pass-agent.sock" /usr/bin/ssh-add -l >/dev/null 2>&1
        [ $? -eq 2 ]
      do
        /bin/sleep 2
      done
      exec pass-cli ssh-agent start --vault-name Deploy \
        --socket-path "$HOME/.ssh/proton-deploy-agent.sock"
    '';
    serviceConfig = service // {
      Label = "com.proton.pass.deploy-agent";
      StandardOutPath = "/tmp/proton-deploy-agent.log";
      StandardErrorPath = "/tmp/proton-deploy-agent.error.log";
    };
  };

  # Tells apps that are not started from a terminal where the main agent is. Runs once at login.
  launchd.user.agents.proton-pass-agent-env = {
    script = ''
      /bin/launchctl setenv SSH_AUTH_SOCK "$HOME/.ssh/proton-pass-agent.sock"
    '';
    serviceConfig = {
      Label = "com.proton.pass.agent-env";
      RunAtLoad = true;
    };
  };
}
