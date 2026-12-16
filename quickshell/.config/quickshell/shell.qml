import Quickshell
import Quickshell.Io
import "./modules"
import "./modules/pill"
import "./modules/files"
import Quickshell.Hyprland
import "./theme"

ShellRoot {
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

    // The pill at the top centre: workspaces, clock, status, and every panel.
    Pill {
        id: pill
        notifications: notifications
        wallpaper: wallpaper
    }

    Notifications {
        id: notifications
    }

    LockScreen {
        id: lockScreen
        notifications: notifications
    }

    Wallpaper {
        id: wallpaper
    }

    // Theme picker:  qs ipc call theme toggle
    //   Hyprland:    bind = $mod, T, exec, qs ipc call theme toggle
    // Live theme:  qs ipc call theme preset tokyo-night
    //              qs ipc call theme get accent
    IpcHandler {
        target: "theme"
        function toggle(): void { pill.toggleAppearance("themes") }
        function open(): void   { if (!(pill.surface === "appearance")) pill.toggleAppearance("themes") }
        function close(): void  { pill.close() }
        function preset(id: string): void { wallpaper.applyScheme(id) }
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
        function toggle(): void { pill.toggle("power") }
        function open(): void   { pill.open("power") }
        function close(): void  { pill.close() }
    }

    // Toggle from a terminal:   qs ipc call dashboard toggle
    // Toggle from Hyprland:     bind = $mod, D, exec, qs ipc call dashboard toggle
    IpcHandler {
        target: "dashboard"
        function toggle(): void { pill.toggle("dashboard") }
        function open(): void   { pill.open("dashboard") }
        function close(): void  { pill.close() }
        // qs ipc call dashboard picker wifi   (wifi | bluetooth)
        function picker(name: string): void { pill.openDashboardPicker(name) }
    }

    // Open the picker grid:                         qs ipc call wallpaper toggle
    // Random wallpaper from ~/Pictures/Wallpapers:  qs ipc call wallpaper next
    // Specific file:                                qs ipc call wallpaper set /path/to/image.jpg
    // Hyprland keybind:      bind = $mod, W, exec, qs ipc call wallpaper toggle
    IpcHandler {
        target: "wallpaper"
        function toggle(): void { pill.toggleAppearance("wallpapers") }
        function open(): void   { if (!(pill.surface === "appearance")) pill.toggleAppearance("wallpapers") }
        function close(): void  { pill.close() }
        function next(): void { wallpaper.next() }
        function set(path: string): void { wallpaper.set(path) }
    }

    // Toggle from a terminal:   qs ipc call launcher toggle
    IpcHandler {
        target: "launcher"
        function toggle(): void { pill.toggle("launcher") }
        function open(): void   { pill.open("launcher") }
        function close(): void  { pill.close() }
    }

    // Open a surface:      qs ipc call pill toggle launcher   (launcher | power | notifications | dashboard | appearance | clipboard)
    // Brightness OSD:      qs ipc call pill brightness        (after brightnessctl changes it)
    // Current mode:        qs ipc call pill mode
    IpcHandler {
        target: "pill"
        function toggle(name: string): void { pill.toggle(name) }
        function close(): void { pill.close() }
        function brightness(): void { pill.showBrightness() }
        function mode(): string { return pill.mode + " " + Math.round(pill.targetSize.width) + "x" + Math.round(pill.targetSize.height) }
    }

    // Clear history:            qs ipc call notifications clear
    // Toggle do-not-disturb:    qs ipc call notifications dndToggle
    // Hyprland keybind:  bind = $mod, N, exec, qs ipc call notifications dndToggle
    IpcHandler {
        target: "notifications"
        function clear(): void     { notifications.clearAll() }
        function dndToggle(): void { notifications.toggleDnd() }
    }
}
