// Siri & Shortcuts support (iOS 16+ / macOS 13+).
//
// Phrases work without any setup: "Turn on the receiver with Onkyo Control",
// "Set the volume with Onkyo Control", "Switch input with Onkyo Control"...
// The intents read the connection settings the Flutter app saved
// (shared_preferences keys are stored in UserDefaults with a "flutter." prefix)
// and send eISCP commands directly, or via the bridge if the app uses one.

import AppIntents
import Foundation
import Network

// MARK: - Sending commands

enum ReceiverLinkError: Error, CustomLocalizedStringResourceConvertible {
  case notConfigured, unreachable

  var localizedStringResource: LocalizedStringResource {
    switch self {
    case .notConfigured: return "Open Onkyo Control and set up your receiver first."
    case .unreachable: return "I couldn't reach the receiver. Is it on the same Wi-Fi?"
    }
  }
}

struct ReceiverLink {
  private let defaults = UserDefaults.standard
  private func pref(_ key: String) -> String? { defaults.string(forKey: "flutter.\(key)") }

  var volumeCap: Int {
    let v = defaults.integer(forKey: "flutter.volumeCap")
    return v == 0 ? 70 : v
  }
  var spotifyInput: String? { pref("spotifyInput") }

  func send(_ commands: [String]) async throws {
    let host = pref("host") ?? ""
    if pref("mode") == "bridge", let base = pref("bridgeUrl"), !base.isEmpty {
      try await sendViaBridge(base: base, host: host, commands: commands)
    } else {
      guard !host.isEmpty else { throw ReceiverLinkError.notConfigured }
      try await sendDirect(host: host, commands: commands)
    }
  }

  private func sendViaBridge(base: String, host: String, commands: [String]) async throws {
    let root = base.contains("://") ? base : "http://\(base)"
    for cmd in commands {
      var comps = URLComponents(string: root)!
      comps.path = "/api/cmd/\(cmd)"
      if !host.isEmpty { comps.queryItems = [URLQueryItem(name: "host", value: host)] }
      var req = URLRequest(url: comps.url!)
      req.timeoutInterval = 5
      let (_, resp) = try await URLSession.shared.data(for: req)
      guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw ReceiverLinkError.unreachable }
    }
  }

  static func packet(_ command: String) -> Data {
    let payload = Array("!1\(command)\r".utf8)
    var d = Data("ISCP".utf8)
    d.append(contentsOf: [0, 0, 0, 16])
    let n = UInt32(payload.count).bigEndian
    withUnsafeBytes(of: n) { d.append(contentsOf: $0) }
    d.append(contentsOf: [1, 0, 0, 0])
    d.append(contentsOf: payload)
    return d
  }

  private func sendDirect(host: String, commands: [String]) async throws {
    let parts = host.split(separator: ":")
    let port = parts.count > 1 ? UInt16(parts[1]) ?? 60128 : 60128
    let conn = NWConnection(host: NWEndpoint.Host(String(parts[0])),
                            port: NWEndpoint.Port(rawValue: port)!, using: .tcp)
    defer { conn.cancel() }
    try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
      var resumed = false
      let finish: (Error?) -> Void = { err in
        guard !resumed else { return }
        resumed = true
        if let err { cont.resume(throwing: err) } else { cont.resume() }
      }
      conn.stateUpdateHandler = { state in
        switch state {
        case .ready: finish(nil)
        case .failed, .cancelled: finish(ReceiverLinkError.unreachable)
        case .waiting: finish(ReceiverLinkError.unreachable)
        default: break
        }
      }
      conn.start(queue: .global())
      DispatchQueue.global().asyncAfter(deadline: .now() + 5) { finish(ReceiverLinkError.unreachable) }
    }
    for cmd in commands {
      try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
        conn.send(content: Self.packet(cmd), completion: .contentProcessed { err in
          if let err { cont.resume(throwing: err) } else { cont.resume() }
        })
      }
      // The receiver needs a moment between commands (e.g. power on, then input).
      try await Task.sleep(nanoseconds: cmd.hasPrefix("PWR01") ? 1_500_000_000 : 150_000_000)
    }
  }
}

// MARK: - Inputs

enum ReceiverInput: String, AppEnum {
  case spotify, bdDvd, cblSat, stbDvr, game, pc, aux, tvCd, phono, fm, am, net, usb

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Input"
  static var caseDisplayRepresentations: [ReceiverInput: DisplayRepresentation] = [
    .spotify: "Spotify", .bdDvd: "Blu-ray", .cblSat: "Cable", .stbDvr: "DVR", .game: "Game",
    .pc: "PC", .aux: "Aux", .tvCd: "TV", .phono: "Phono", .fm: "FM Radio", .am: "AM Radio",
    .net: "Network", .usb: "USB",
  ]

  func code(_ link: ReceiverLink) -> String? {
    switch self {
    case .spotify: return link.spotifyInput
    case .bdDvd: return "10"
    case .cblSat: return "01"
    case .stbDvr: return "00"
    case .game: return "02"
    case .pc: return "05"
    case .aux: return "03"
    case .tvCd: return "23"
    case .phono: return "22"
    case .fm: return "24"
    case .am: return "25"
    case .net: return "2B"
    case .usb: return "29"
    }
  }
}

// MARK: - Intents

struct PowerOnIntent: AppIntent {
  static var title: LocalizedStringResource = "Turn On Receiver"
  func perform() async throws -> some IntentResult & ProvidesDialog {
    try await ReceiverLink().send(["PWR01"])
    return .result(dialog: "Receiver on.")
  }
}

struct PowerOffIntent: AppIntent {
  static var title: LocalizedStringResource = "Turn Off Receiver"
  func perform() async throws -> some IntentResult & ProvidesDialog {
    try await ReceiverLink().send(["PWR00"])
    return .result(dialog: "Receiver off.")
  }
}

struct SetVolumeIntent: AppIntent {
  static var title: LocalizedStringResource = "Set Receiver Volume"
  @Parameter(title: "Volume", inclusiveRange: (0, 100)) var level: Int
  static var parameterSummary: some ParameterSummary { Summary("Set receiver volume to \(\.$level)") }
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let link = ReceiverLink()
    let v = min(max(level, 0), link.volumeCap)
    try await link.send([String(format: "MVL%02X", v)])
    return .result(dialog: v < level ? "Volume \(v), that's your limit." : "Volume \(v).")
  }
}

struct VolumeUpIntent: AppIntent {
  static var title: LocalizedStringResource = "Receiver Volume Up"
  func perform() async throws -> some IntentResult {
    try await ReceiverLink().send(["MVLUP", "MVLUP", "MVLUP"])
    return .result()
  }
}

struct VolumeDownIntent: AppIntent {
  static var title: LocalizedStringResource = "Receiver Volume Down"
  func perform() async throws -> some IntentResult {
    try await ReceiverLink().send(["MVLDOWN", "MVLDOWN", "MVLDOWN"])
    return .result()
  }
}

struct MuteIntent: AppIntent {
  static var title: LocalizedStringResource = "Mute Receiver"
  func perform() async throws -> some IntentResult {
    try await ReceiverLink().send(["AMTTG"])
    return .result()
  }
}

struct SelectInputIntent: AppIntent {
  static var title: LocalizedStringResource = "Switch Receiver Input"
  @Parameter(title: "Input") var input: ReceiverInput
  static var parameterSummary: some ParameterSummary { Summary("Switch receiver to \(\.$input)") }
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let link = ReceiverLink()
    guard let code = input.code(link) else {
      return .result(dialog: "Set the Spotify input in Onkyo Control's settings first.")
    }
    try await link.send(["PWR01", "SLI\(code)"])
    return .result(dialog: "Switched to \(ReceiverInput.caseDisplayRepresentations[input]!.title).")
  }
}

struct ReceiverShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(intent: PowerOnIntent(), phrases: [
      "Turn on the receiver with \(.applicationName)",
      "\(.applicationName) on",
    ], shortTitle: "Receiver On", systemImageName: "power")
    AppShortcut(intent: PowerOffIntent(), phrases: [
      "Turn off the receiver with \(.applicationName)",
      "\(.applicationName) off",
    ], shortTitle: "Receiver Off", systemImageName: "power")
    AppShortcut(intent: SetVolumeIntent(), phrases: [
      "Set the volume with \(.applicationName)",
      "Change receiver volume with \(.applicationName)",
    ], shortTitle: "Set Volume", systemImageName: "speaker.wave.2")
    AppShortcut(intent: VolumeUpIntent(), phrases: [
      "Turn it up with \(.applicationName)",
      "Louder with \(.applicationName)",
    ], shortTitle: "Volume Up", systemImageName: "speaker.plus")
    AppShortcut(intent: VolumeDownIntent(), phrases: [
      "Turn it down with \(.applicationName)",
      "Quieter with \(.applicationName)",
    ], shortTitle: "Volume Down", systemImageName: "speaker.minus")
    AppShortcut(intent: MuteIntent(), phrases: [
      "Mute with \(.applicationName)",
    ], shortTitle: "Mute", systemImageName: "speaker.slash")
    AppShortcut(intent: SelectInputIntent(), phrases: [
      "Switch to \(\.$input) with \(.applicationName)",
      "Play \(\.$input) on \(.applicationName)",
      "Switch input with \(.applicationName)",
    ], shortTitle: "Switch Input", systemImageName: "rectangle.on.rectangle")
  }
}
