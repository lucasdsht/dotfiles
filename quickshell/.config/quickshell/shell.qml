import Quickshell
import Quickshell.Io
import "./modules"
import "./modules/pill"
import "./modules/files"
import "./modules/wallbrowser"
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import "./theme"

ShellRoot {
    id: root
    // File manager window (Super+E)
    FileManager {
        id: files
    }

    // qs ipc call files toggle | open | openPath <dir>
    // backingWindowVisible is whether the window is really on screen.
    IpcHandler {
        id: filesIpc
        target: "files"

        function mapped(): bool {
            return files.backingWindowVisible
        }
        function focused(): bool {
            return !!Hyprland.activeToplevel && Hyprland.activeToplevel.title === "Files"
        }
        function show(path: string): void {
            if (filesIpc.mapped()) {
                if (path) files.navigate(path)
                Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.focus({ window = "title:^(Files)$" })'
                                                    : "focuswindow title:^(Files)$")
            } else {
                files.open(path)
            }
        }

        function open(): void { filesIpc.show("") }
        function openPath(path: string): void { filesIpc.show(path) }
        function toggle(): void {
            if (filesIpc.mapped() && filesIpc.focused()) files.visible = false
            else filesIpc.show("")
        }
    }

    // Wallpaper browser window (Super+Shift+W): Wallhaven + GitHub collections
    WallpaperBrowser {
        id: wallBrowser
        wallpaper: wallpaperService
    }

    // qs ipc call wallbrowser toggle | open
    IpcHandler {
        target: "wallbrowser"
        function mapped(): bool { return wallBrowser.backingWindowVisible }
        function open(): void {
            if (wallBrowser.backingWindowVisible)
                Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.focus({ window = "title:^(Wallpapers)$" })'
                                                    : "focuswindow title:^(Wallpapers)$")
            else wallBrowser.open()
        }
        function toggle(): void {
            const focused = !!Hyprland.activeToplevel && Hyprland.activeToplevel.title === "Wallpapers"
            if (wallBrowser.backingWindowVisible && focused) wallBrowser.visible = false
            else open()
        }
    }

    // The pill at the top centre: workspaces, clock, status, and every panel.
    // One per screen (a screen plugged in later gets one too).
    Variants {
        id: pills
        model: Quickshell.screens

        Pill {
            id: screenPill
            required property var modelData
            screen: modelData
            notifications: notificationService
            wallpaper: wallpaperService
            polkit: polkitAgent
            // one panel at a time across screens
            onOpened: {
                for (const p of pills.instances)
                    if (p !== screenPill) p.close()
            }
        }
    }

    // The pill on the focused monitor: keybinds and IPC act on it.
    function pill() {
        const list = pills.instances
        return list.find(p => p.active) || list[0]
    }
    function closePills() {
        for (const p of pills.instances) p.close()
    }

    // cliphist recording for the clipboard panel (once, not per screen)
    ClipboardWatcher {}

    // The polkit agent: when an app asks for admin rights, the password
    // prompt opens in the pill of the focused screen (pill/PolkitSurface.qml).
    // Replaces hyprpolkitagent: only one agent can be registered.
    PolkitAgent {
        id: polkitAgent
        onAuthenticationRequestStarted: root.pill().open("polkit")
        // done (authorized, refused or cancelled by the app): close the prompt
        onIsActiveChanged: if (!isActive) {
            for (const p of pills.instances)
                if (p.surface === "polkit") p.surface = ""
        }
    }

    Notifications {
        id: notificationService
    }

    LockScreen {
        id: lockScreen
        notifications: notificationService
    }

    Wallpaper {
        id: wallpaperService
    }

    // Theme picker:  qs ipc call theme toggle
    //   Hyprland:    bind = $mod, T, exec, qs ipc call theme toggle
    // Live theme:  qs ipc call theme preset tokyo-night
    //              qs ipc call theme get accent
    IpcHandler {
        target: "theme"
        function toggle(): void { root.pill().toggleAppearance("themes") }
        function open(): void   { if (!(root.pill().surface === "appearance")) root.pill().toggleAppearance("themes") }
        function close(): void  { root.closePills() }
        function preset(id: string): void { wallpaperService.applyScheme(id) }
        function get(key: string): string { return String(Colors[key]) }
    }

    // Toggle from a terminal:   qs ipc call lockscreen lock
    // Hyprland lock keybind:    bind = $mod, L, exec, qs ipc call lockscreen lock
    // hypridle lock_cmd:        lock_cmd = qs ipc call lockscreen lock
    IpcHandler {
        target: "lockscreen"
        function lock(): void { lockScreen.lock() }
    }

    // Toggle from a terminal:   qs ipc call logout toggle
    // Toggle from Hyprland:     bind = $mod, X, exec, qs ipc call logout toggle
    IpcHandler {
        target: "logout"
        function toggle(): void { root.pill().toggle("power") }
        function open(): void   { root.pill().open("power") }
        function close(): void  { root.closePills() }
    }

    // Toggle from a terminal:   qs ipc call dashboard toggle
    // Toggle from Hyprland:     bind = $mod, D, exec, qs ipc call dashboard toggle
    IpcHandler {
        target: "dashboard"
        function toggle(): void { root.pill().toggle("dashboard") }
        function open(): void   { root.pill().open("dashboard") }
        function close(): void  { root.closePills() }
        // qs ipc call dashboard picker wifi   (wifi | bluetooth)
        function picker(name: string): void { root.pill().openDashboardPicker(name) }
    }

    // Open the picker grid:                         qs ipc call wallpaper toggle
    // Random wallpaper from ~/Pictures/Wallpapers:  qs ipc call wallpaper next
    // Specific file:                                qs ipc call wallpaper set /path/to/image.jpg
    // Hyprland keybind:      bind = $mod, W, exec, qs ipc call wallpaper toggle
    IpcHandler {
        target: "wallpaper"
        function toggle(): void { root.pill().toggleAppearance("wallpapers") }
        function open(): void   { if (!(root.pill().surface === "appearance")) root.pill().toggleAppearance("wallpapers") }
        function close(): void  { root.closePills() }
        function next(): void { wallpaperService.next() }
        function set(path: string): void { wallpaperService.set(path) }
    }

    // Toggle from a terminal:   qs ipc call launcher toggle
    IpcHandler {
        target: "launcher"
        function toggle(): void { root.pill().toggle("launcher") }
        function open(): void   { root.pill().open("launcher") }
        function close(): void  { root.closePills() }
    }

    // Open a surface:      qs ipc call pill toggle launcher   (launcher | power | notifications | dashboard | appearance | clipboard)
    // Brightness OSD:      qs ipc call pill brightness        (after brightnessctl changes it)
    // Current mode:        qs ipc call pill mode
    IpcHandler {
        target: "pill"
        function toggle(name: string): void { root.pill().toggle(name) }
        function close(): void { root.closePills() }
        function brightness(): void { root.pill().showBrightness() }
        function mode(): string { return root.pill().mode + " " + Math.round(root.pill().targetSize.width) + "x" + Math.round(root.pill().targetSize.height) }
    }

    // Clear history:            qs ipc call notifications clear
    // Toggle do-not-disturb:    qs ipc call notifications dndToggle
    // Hyprland keybind:  bind = $mod, N, exec, qs ipc call notifications dndToggle
    IpcHandler {
        target: "notifications"
        function clear(): void     { notificationService.clearAll() }
        function dndToggle(): void { notificationService.toggleDnd() }
    }
}
