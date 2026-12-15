pragma Singleton
import Quickshell
import QtQuick

// Nerd Font glyph and kind for a file, by extension. Kinds decide the preview.
Singleton {
    readonly property var cp: ({
        folder: 0xF024B, folderOpen: 0xF0770, folderGit: 0xE5FB, file: 0xF0214,
        image: 0xF021F, video: 0xF022B, audio: 0xF0223, pdf: 0xF0226,
        archive: 0xF05C4, code: 0xF022E, text: 0xF0219, doc: 0xF0219,
        home: 0xF02DC, desktop: 0xF01C4, documents: 0xF0219, downloads: 0xF01DA,
        pictures: 0xF0E19, music: 0xF075A, videos: 0xF0FCE, trash: 0xF0A7A,
        dev: 0xF0169, branch: 0xF062C, link: 0xF0337
    })

    function glyph(name) { return String.fromCodePoint(cp[name] || cp.file) }

    readonly property var imageExt: ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "ico", "avif"]
    readonly property var videoExt: ["mp4", "mkv", "webm", "mov", "avi"]
    readonly property var audioExt: ["mp3", "flac", "ogg", "wav", "m4a", "opus"]
    readonly property var archiveExt: ["zip", "tar", "gz", "xz", "bz2", "zst", "7z", "rar", "tgz"]
    readonly property var codeExt: ["qml", "js", "ts", "tsx", "jsx", "py", "rs", "go", "c", "h", "cpp", "hpp",
        "java", "kt", "lua", "sh", "bash", "zsh", "fish", "rb", "php", "sql", "html", "css", "scss",
        "json", "toml", "yaml", "yml", "xml", "nix", "vim", "cs", "swift", "dart", "zig"]
    readonly property var textExt: ["txt", "md", "markdown", "rst", "log", "csv", "conf", "cfg", "ini",
        "env", "gitignore", "lock", "desktop", "service"]
    readonly property var textNames: ["Makefile", "Dockerfile", "README", "LICENSE", "CHANGELOG",
        "PKGBUILD", ".gitignore", ".stowrc", ".bashrc", ".zshrc", ".profile"]

    // "dir" | "image" | "video" | "audio" | "pdf" | "archive" | "code" | "text" | "other"
    function kind(item) {
        if (item.isDir) return "dir"
        const e = item.ext
        if (imageExt.includes(e)) return "image"
        if (videoExt.includes(e)) return "video"
        if (audioExt.includes(e)) return "audio"
        if (e === "pdf") return "pdf"
        if (archiveExt.includes(e)) return "archive"
        if (codeExt.includes(e)) return "code"
        if (textExt.includes(e) || textNames.includes(item.name)) return "text"
        return "other"
    }

    function iconFor(item) {
        if (item.isDir) return glyph(item.git ? "folderGit" : "folder")
        const k = kind(item)
        return glyph(k === "other" ? "file" : k)
    }
}
