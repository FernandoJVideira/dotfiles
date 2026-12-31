import QtQuick

SettingsSection {
  required property var backend
  title: "AI integration"

  ButtonRow {
    label: Skein.ai ? "Skein AI is on" : "Skein AI is off"
    description: "Enables the Agents panel, shortcut, local usage, skills and crash diagnosis. Turning it off keeps your agents, settings, logins and personal skills. Review the NixOS rebuild before applying it."
    buttonText: Skein.ai ? "Review disabling" : "Review enabling"
    // Own scope: the switch restarts the bar, which would close a window started inside it.
    // Reopened from that scope, not with `true`: the bar restart kills the process that would wait.
    onClicked: backend.external(["uwsm-app", "--", "sh", "-c",
      'kitty --hold skein-exec skein-ai "$1"; qs -c skein ipc call settings page agents',
      "sh", Skein.ai ? "off" : "on"], false)
  }
}
