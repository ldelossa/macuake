import Foundation
import Darwin

// Minimal `ghostty` CLI shim for Macuake.
//
// Macuake embeds GhosttyKit (the library) but does not ship the full Ghostty
// GUI binary, so Ghostty shell integration's ssh wrapper has no `ghostty`
// executable to call. This shim implements only the commands that shell
// integration and Macuake's UI actually invoke:
//
//   +ssh-cache   -- host cache backing Ghostty's ssh terminfo installation
//   +list-themes -- list bundled Ghostty themes
//   +version     -- print a version string
//
// Anything else exits 0 silently, matching the tolerant behavior the shell
// integration expects from these helper invocations.

let cacheDirectory = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent(".cache/macuake", isDirectory: true)
let cacheFile = cacheDirectory.appendingPathComponent("ssh-cache.json")
let defaultExpireDays = 30

struct Cache: Codable {
    var expireDays: Int
    var hosts: [String: TimeInterval]
}

func loadCache() -> Cache {
    guard let data = try? Data(contentsOf: cacheFile),
          let cache = try? JSONDecoder().decode(Cache.self, from: data) else {
        return Cache(expireDays: defaultExpireDays, hosts: [:])
    }
    return cache
}

func saveCache(_ cache: Cache) {
    do {
        try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(cache)
        try data.write(to: cacheFile, options: .atomic)
    } catch {
        // Cache failures must never break ssh; treat them as a miss.
    }
}

func themeNames() -> [String] {
    let directories: [URL]
    if let env = ProcessInfo.processInfo.environment["GHOSTTY_RESOURCES_DIR"] {
        directories = [URL(fileURLWithPath: env).appendingPathComponent("themes", isDirectory: true)]
    } else {
        // Fall back to the bundled location relative to this executable:
        //   Macuake.app/Contents/Resources/ghostty/themes
        let executable = URL(fileURLWithPath: ProcessInfo.processInfo.arguments[0])
            .resolvingSymlinksInPath()
        let bundled = executable
            .deletingLastPathComponent()          // Contents/MacOS
            .deletingLastPathComponent()          // Contents
            .appendingPathComponent("Resources/ghostty/themes", isDirectory: true)
        directories = [bundled]
    }

    for directory in directories {
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        ) else { continue }
        let names = items
            .filter { $0.isFileURL }
            .map { $0.lastPathComponent }
            .sorted()
        if !names.isEmpty { return names }
    }
    return []
}

func sshCache(_ args: [String]) -> Int32 {
    var cache = loadCache()
    var host: String?
    var addHost: String?
    var removeHost: String?
    var clear = false
    var list = false
    var expireDays: Int?

    var i = 0
    while i < args.count {
        let arg = args[i]
        if arg == "--host", i + 1 < args.count { host = args[i + 1]; i += 1 }
        else if arg.hasPrefix("--host=") { host = String(arg.dropFirst("--host=".count)) }
        else if arg == "--add", i + 1 < args.count { addHost = args[i + 1]; i += 1 }
        else if arg.hasPrefix("--add=") { addHost = String(arg.dropFirst("--add=".count)) }
        else if arg == "--remove", i + 1 < args.count { removeHost = args[i + 1]; i += 1 }
        else if arg.hasPrefix("--remove=") { removeHost = String(arg.dropFirst("--remove=".count)) }
        else if arg == "--clear" { clear = true }
        else if arg == "--list" { list = true }
        else if arg == "--expire-days", i + 1 < args.count { expireDays = Int(args[i + 1]); i += 1 }
        else if arg.hasPrefix("--expire-days=") { expireDays = Int(arg.dropFirst("--expire-days=".count)) }
        i += 1
    }

    if let days = expireDays, days >= 0 {
        cache.expireDays = days
        saveCache(cache)
        return 0
    }
    if clear {
        cache.hosts.removeAll()
        saveCache(cache)
        return 0
    }
    if let target = addHost {
        cache.hosts[target] = Date().timeIntervalSince1970
        saveCache(cache)
        return 0
    }
    if let target = removeHost {
        cache.hosts.removeValue(forKey: target)
        saveCache(cache)
        return 0
    }
    if let target = host {
        guard let timestamp = cache.hosts[target] else { return 1 }
        let age = Date().timeIntervalSince1970 - timestamp
        let maxAge = TimeInterval(cache.expireDays) * 86_400
        return age < maxAge ? 0 : 1
    }
    if list || args.isEmpty {
        for target in cache.hosts.keys.sorted() { print(target) }
        return 0
    }
    return 0
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard let command = arguments.first else { exit(0) }

switch command {
case "+ssh-cache":
    exit(sshCache(Array(arguments.dropFirst())))
case "+list-themes":
    for name in themeNames() { print(name) }
    exit(0)
case "+version", "--version", "-v", "version":
    print("ghostty (macuake shim) 1.3.1")
    exit(0)
default:
    exit(0)
}
