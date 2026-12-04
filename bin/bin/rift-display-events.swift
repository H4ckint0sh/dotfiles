// Runs a command whenever macOS reconfigures displays (plugged in, unplugged,
// rearranged, resolution changed). Built and started by `rift-displays watch`.
//   rift-display-events <command> [args...]
// Changes come in bursts, so the command runs once, 1s after the last one,
// with macOS's active display count appended as the last argument.
// Runs as a hidden AppKit app: a bare CLI run loop got no display events.
import AppKit

let argv = Array(CommandLine.arguments.dropFirst())
guard !argv.isEmpty else {
    FileHandle.standardError.write("usage: rift-display-events <command> [args...]\n".data(using: .utf8)!)
    exit(2)
}

var pending: DispatchWorkItem?

func changed() {
    pending?.cancel()
    let work = DispatchWorkItem {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: argv[0])
        p.arguments = Array(argv.dropFirst()) + [String(NSScreen.screens.count)]
        try? p.run()
    }
    pending = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited) // no Dock icon, no menu bar
NotificationCenter.default.addObserver(
    forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
) { _ in changed() }
CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
    if !flags.contains(.beginConfigurationFlag) { DispatchQueue.main.async { changed() } }
}, nil)
app.run()
