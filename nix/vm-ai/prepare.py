"""Adapt the pinned mutable desktop to the selected NixOS generation."""
from pathlib import Path
import shutil
import sys

enabled = sys.argv[1] == "on"
qml = Path("config/quickshell/skein")
units = Path("config/systemd/user")
helpers = Path("libexec")


def section(path, start, end, value=""):
    """Fail the build if a new Skein revision moves a boundary."""
    text = path.read_text()
    first = text.index(start)
    last = text.index(end, first + len(start))
    path.write_text(text[:first] + value + text[last:])


# Settings can review a rebuild, but a stale user flag must never decide
# what the running generation exposes.
section(qml / "Skein.qml", "  // Skein's AI integration", "  // Menu bar settings",
        f"  readonly property bool ai: {str(enabled).lower()}\n\n")
section(qml / "Skein.qml", "  // The file comes and goes", "  FileView {\n    id: themeView")
section(qml / "shell.qml", "    // skein-ai turned", "    // Hide/show")
section(Path("default/hypr/bindings/utilities.lua"), "local ai = io.open", 'o.bind("SUPER + CTRL + B"',
        'o.bind("SUPER + SHIFT + CTRL + A", "Agent", o.libexec("skein-agent --pick"))\n' if enabled else "")
section(Path("default/bash/aliases"), "# Coding agents,", "# Git")
for name in ("skein-core-build", "skein-agent-skills-link"):
    (helpers / name).unlink()

switch = "  AiSwitch { backend: root.backend }\n"
if enabled:
    section(qml / "AgentsPage.qml", '  SettingsSection {\n    title: "AI integration"',
            '  SettingsSection {\n    title: "Default agent"', switch + "\n")
    section(units / "skein-crash-watch.service", "# Set by skein-ai.", "# Set by skein-toggle")
else:
    # Keep only the rebuild control. No panel, usage reader, agent launcher,
    # skill payload or crash service in the disabled output.
    (qml / "AgentsPage.qml").write_text("import QtQuick\nSettingsPage {\n  id: root\n" + switch + "}\n")
    section(qml / "Bar.qml", '    case "agents":', '    case "notifications":')
    section(qml / "Bar.qml", "  Component {\n    id: cAgents", "  Component {\n    id: cNotifications")
    section(units / "skein-session.target", "Wants=skein-crash-watch.service", "\n")
    section(helpers / "skein-settings-state", "claude_hook=false", "jq -nc", "claude_hook=false\n\n")
    section(helpers / "skein-settings-state", "  --arg agent ", "  --arg browser ", '  --arg agent "" ')
    for folder in (Path("default/agents"), helpers / "agents"):
        shutil.rmtree(folder)
    for path in [qml / "AgentsPanel.qml", qml / "AgentsModule.qml", units / "skein-crash-watch.service",
                 helpers / "skein-default-agent", helpers / "skein-toggle-crash-capture",
                 *helpers.glob("skein-agent*"), *helpers.glob("skein-crash-*")]:
        path.unlink()
