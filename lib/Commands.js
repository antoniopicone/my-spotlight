// The system / Ubuntu + Hyprland command catalogue. Every entry is data: the QML
// side dispatches on `kind` and never evaluates a string from here as QML.
//
//   kind "shell"  -> run as an argv vector, never as a shell string
//   kind "summon" -> hand off to another shell surface over IPC
//   kind "appearance-menu" -> open an appearance action through the helper
//   kind "url"    -> open in the default browser
//   kind "spotlight-*" -> a local Spotlight maintenance action
//
// Optional on a "shell" entry, and what turns a plain action row into a live
// toggle row with a switch:
//
//   state -> an id `bin/spotlight-helper toggle-states` knows how to probe.
//            Presence of this field is what draws the switch. Keep the ids
//            in sync with TOGGLE_FLAGS / TOGGLE_PROBES in the helper.

function commands() {
  return [
    // ---------------------------------------------------------- spotlight
    { key: "spotlight.settings", title: "Spotlight Settings", subtitle: "Search, AI, weather location and result limits", icon: "󰒓", kind: "spotlight-settings", secondaryLabel: "Edit spotlight.json", keywords: "spotlight settings preferences config edit file weather location city" },
    { key: "spotlight.plugin",   title: "Open Spotlight Folder", subtitle: "Open the installed Spotlight files", icon: "󰉋", kind: "spotlight-plugin", keywords: "spotlight settings folder directory plugin" },
    { key: "spotlight.data",     title: "Open Spotlight Data Folder", subtitle: "Open local ranking data", icon: "󰉋", kind: "spotlight-data", keywords: "spotlight settings folder directory data usage learning" },
    { key: "spotlight.tour",     title: "Run Setup Tour", subtitle: "Shortcut, search sources and a quick try-out", icon: "󰋗", kind: "spotlight-tour", keywords: "spotlight setup tour welcome onboarding first run help" },

    // ---------------------------------------------------------- capture
    { key: "cap.region",  title: "Screenshot Region",        subtitle: "Select an area",              icon: "󰩭", kind: "shell", argv: ["spotlight-ctl", "screenshot", "region"],     keywords: "screenshot screen capture snip grab area grim slurp" },
    { key: "cap.window",  title: "Screenshot Window",        subtitle: "Capture focused window",      icon: "󰹑", kind: "shell", argv: ["spotlight-ctl", "screenshot", "window"],     keywords: "screenshot window capture grim" },
    { key: "cap.full",    title: "Screenshot Full Screen",   subtitle: "Whole display",               icon: "󰹑", kind: "shell", argv: ["spotlight-ctl", "screenshot", "fullscreen"], keywords: "screenshot fullscreen display capture grim" },
    { key: "cap.text",    title: "Capture Text (OCR)",       subtitle: "Read text off the screen",    icon: "󰚞", kind: "shell", argv: ["spotlight-ctl", "ocr"],                      keywords: "ocr text extract copy read tesseract" },
    { key: "cap.color",   title: "Color Picker",             subtitle: "Pick a hex color off screen", icon: "󰈊", kind: "shell", argv: ["spotlight-ctl", "color-picker"],             keywords: "color colour picker hex hyprpicker eyedropper" },
    { key: "cap.rec",     title: "Start Screen Recording",   subtitle: "Record a region",             icon: "󰑊", kind: "shell", argv: ["spotlight-ctl", "record", "region"],         keywords: "record recording video screencast wf-recorder" },
    { key: "cap.recfull", title: "Record Full Screen",       subtitle: "Record the whole display",    icon: "󰑊", kind: "shell", argv: ["spotlight-ctl", "record", "fullscreen"],     keywords: "record recording video fullscreen wf-recorder" },
    { key: "cap.recstop", title: "Stop Screen Recording",    subtitle: "End the active recording",    icon: "󰙦", kind: "shell", argv: ["spotlight-ctl", "record", "stop"],           keywords: "stop record recording end wf-recorder" },

    // ---------------------------------------------------------- appearance (macish)
    { key: "theme.dark",  title: "Toggle Dark Mode",         subtitle: "Switch Macish dark / light",  icon: "󰔎", kind: "shell", argv: ["spotlight-ctl", "theme", "toggle"], state: "darkmode", keywords: "dark light mode theme appearance macish macos" },
    { key: "theme.pick",  title: "Change Theme",             subtitle: "Switch Macish dark / light",  icon: "󰸌", kind: "appearance-menu", id: "theme",      keywords: "theme colors colours appearance style dark light macish" },
    { key: "theme.bg",    title: "Change Background",        subtitle: "Open Pictures folder",        icon: "󰸉", kind: "appearance-menu", id: "background", keywords: "wallpaper background image desktop" },
    { key: "night",       title: "Toggle Night Light",       subtitle: "Warm the screen (hyprsunset)",icon: "󰖔", kind: "shell", argv: ["spotlight-ctl", "toggle-nightlight"], state: "nightlight", keywords: "nightlight blue light warm temperature gamma hyprsunset" },
    { key: "bar.toggle",  title: "Toggle Status Bar",        subtitle: "Show or hide Waybar",         icon: "󱂪", kind: "shell", argv: ["spotlight-ctl", "toggle-bar"],        state: "bar", keywords: "bar status hide show topbar waybar" },

    // ---------------------------------------------------------- windows / Hyprland
    { key: "keys",        title: "Keybindings",              subtitle: "Inspect Hyprland keybindings",icon: "󰌌", kind: "shell", argv: ["spotlight-ctl", "keybindings"], keywords: "keybinding shortcut keys hotkey hyprland" },
    { key: "win.gaps",    title: "Toggle Window Gaps",       subtitle: "Zero gaps or default",        icon: "󰆾", kind: "shell", argv: ["spotlight-ctl", "toggle-gaps"],         state: "gaps", keywords: "gaps spacing window layout hyprland" },
    { key: "win.trans",   title: "Toggle Window Transparency", subtitle: "For the focused window",    icon: "󰆧", kind: "shell", argv: ["spotlight-ctl", "toggle-transparency"], state: "transparency", keywords: "transparency opacity window focused" },
    { key: "win.layout",  title: "Toggle Workspace Layout",  subtitle: "Master instead of dwindle",   icon: "󰕰", kind: "shell", argv: ["spotlight-ctl", "toggle-layout"],       state: "layout", keywords: "layout dwindle master tiling workspace" },
    { key: "win.tfs",     title: "Toggle Tiled Fullscreen",  subtitle: "For the focused window",      icon: "󰊓", kind: "shell", argv: ["spotlight-ctl", "toggle-fullscreen"],   state: "fullscreen", keywords: "fullscreen tiled maximize window" },

    // ---------------------------------------------------------- devices
    { key: "dev.dnd",     title: "Toggle Do Not Disturb",    subtitle: "Silence notifications",       icon: "󰂛", kind: "shell", argv: ["spotlight-ctl", "toggle-dnd"],       state: "dnd", keywords: "notification silence dnd disturb mute quiet" },
    { key: "dev.idle",    title: "Toggle Stay Awake",        subtitle: "Pause hypridle and auto-lock",icon: "󰅶", kind: "shell", argv: ["spotlight-ctl", "toggle-idle"],      state: "idle", keywords: "idle awake caffeine sleep inhibit lock hypridle" },
    { key: "dev.bt",      title: "Toggle Bluetooth",         subtitle: "Radio on or off",             icon: "󰂯", kind: "shell", argv: ["spotlight-ctl", "toggle-bluetooth"], state: "bluetooth", keywords: "bluetooth radio wireless pair" },
    { key: "dev.wifi",    title: "Toggle Wi-Fi",             subtitle: "Radio on or off",             icon: "󰖩", kind: "shell", argv: ["spotlight-ctl", "toggle-wifi"],      state: "wifi", keywords: "wifi wlan wireless network radio internet" },
    { key: "dev.speaker", title: "Toggle Speaker",           subtitle: "Mute or unmute output",       icon: "󰝾", kind: "shell", argv: ["spotlight-ctl", "toggle-speaker"],   state: "speaker", keywords: "speaker audio output sound mute unmute volume silence" },
    { key: "dev.mic",     title: "Toggle Microphone",        subtitle: "Mute or unmute input",        icon: "󰍬", kind: "shell", argv: ["spotlight-ctl", "toggle-mic"],       state: "mic", keywords: "microphone mic audio input mute unmute record" },

    // ---------------------------------------------------------- apps and places
    { key: "run.files",   title: "Files",                    subtitle: "Open Nautilus file manager",  icon: "󰉋", kind: "shell", argv: ["spotlight-ctl", "files"],    keywords: "files nautilus finder explorer folder browse" },
    { key: "run.term",    title: "Terminal",                 subtitle: "Open a terminal",             icon: "󰆍", kind: "shell", argv: ["spotlight-ctl", "terminal"], keywords: "terminal shell console ghostty kitty alacritty" },
    { key: "run.editor",  title: "Editor",                   subtitle: "Open the default editor",     icon: "󰅩", kind: "shell", argv: ["spotlight-ctl", "editor"],   keywords: "editor code nvim vim ide" },
    { key: "run.about",   title: "About This System",        subtitle: "fastfetch system info",       icon: "󰋼", kind: "shell", argv: ["spotlight-ctl", "about"],    keywords: "about system info fastfetch specs ubuntu version" },

    // ---------------------------------------------------------- maintenance
    { key: "sys.update",  title: "Update Ubuntu Packages",   subtitle: "apt update & upgrade",        icon: "󰚰", kind: "shell", argv: ["spotlight-ctl", "update"],  keywords: "update upgrade packages apt ubuntu system" },
    { key: "sys.shellres",title: "Restart Spotlight",        subtitle: "Reload Quickshell overlay",   icon: "󰜉", kind: "shell", argv: ["spotlight-ctl", "restart"], keywords: "restart shell quickshell reload spotlight" },
    { key: "sys.hypr",    title: "Reload Hyprland Config",   subtitle: "Re-read hyprland.conf",       icon: "󰑓", kind: "shell", argv: ["hyprctl", "reload"],        keywords: "reload hyprland config compositor" },

    // ---------------------------------------------------------- session
    { key: "ses.lock",    title: "Lock Screen",              subtitle: "Lock with hyprlock",          icon: "󰌾", kind: "shell", argv: ["spotlight-ctl", "lock"],     keywords: "lock screen session secure away hyprlock" },
    { key: "ses.suspend", title: "Suspend",                  subtitle: "Put the machine to sleep",    icon: "󰒲", kind: "shell", argv: ["spotlight-ctl", "suspend"],  keywords: "suspend sleep standby power", confirm: true },
    { key: "ses.logout",  title: "Log Out",                  subtitle: "Exit Hyprland session",       icon: "󰗽", kind: "shell", argv: ["spotlight-ctl", "logout"],   keywords: "logout log out sign out exit session", confirm: true },
    { key: "ses.reboot",  title: "Restart",                  subtitle: "Reboot the machine",          icon: "󰜉", kind: "shell", argv: ["spotlight-ctl", "reboot"],   keywords: "reboot restart", confirm: true },
    { key: "ses.off",     title: "Shut Down",                subtitle: "Power off",                   icon: "󰐥", kind: "shell", argv: ["spotlight-ctl", "shutdown"], keywords: "shutdown power off halt", confirm: true }
  ]
}

// Named destinations, the Raycast "Quicklinks" idea in miniature.
function quicklinks() {
  return [
    { key: "ql.ubuntu",  title: "Ubuntu Docs",     subtitle: "help.ubuntu.com",      icon: "󰕈", kind: "url", url: "https://help.ubuntu.com/",          keywords: "ubuntu manual docs help handbook" },
    { key: "ql.ubpkg",   title: "Ubuntu Packages", subtitle: "packages.ubuntu.com",  icon: "󰕈", kind: "url", url: "https://packages.ubuntu.com/",      keywords: "ubuntu packages apt deb search" },
    { key: "ql.hypr",    title: "Hyprland Wiki",   subtitle: "wiki.hypr.land",       icon: "󰖟", kind: "url", url: "https://wiki.hypr.land/",           keywords: "hyprland wiki docs config" },
    { key: "ql.github",  title: "GitHub",          subtitle: "github.com",           icon: "󰊤", kind: "url", url: "https://github.com/",               keywords: "github git repos code" },
    { key: "ql.mail",    title: "Gmail",           subtitle: "mail.google.com",      icon: "󰊫", kind: "url", url: "https://mail.google.com/",          keywords: "mail email gmail inbox" },
    { key: "ql.cal",     title: "Google Calendar", subtitle: "calendar.google.com",  icon: "󰸗", kind: "url", url: "https://calendar.google.com/",      keywords: "calendar google events schedule agenda" }
  ]
}

function argvId(argv) {
  return Array.isArray(argv) ? argv.join("-") : ""
}

// Build rows from any external IPC plugin projection.
function fromPlugins(plugins, ignoreId) {
  if (!Array.isArray(plugins)) return []
  var known = Object.create(null)
  var catalogue = commands()
  for (var k = 0; k < catalogue.length; k++) {
    if (catalogue[k].kind === "summon") known[catalogue[k].id] = true
  }
  var out = []
  for (var i = 0; i < plugins.length; i++) {
    var p = plugins[i]
    if (!p || !p.id || p.id === ignoreId || known[p.id]) continue
    known[p.id] = true
    out.push({
      key: "plugin:" + p.id,
      title: p.name,
      subtitle: "Open plugin panel",
      icon: "🧩",
      kind: "summon",
      id: p.id,
      keywords: (p.name + " " + p.id + " " + p.id.replace(/[-.]/g, " ") + " plugin").toLowerCase()
    })
  }
  out.sort(function(a, b) { return a.title.localeCompare(b.title) })
  return out
}

if (typeof module !== "undefined") {
  module.exports = {
    commands: commands,
    quicklinks: quicklinks,
    argvId: argvId,
    fromPlugins: fromPlugins
  }
}
