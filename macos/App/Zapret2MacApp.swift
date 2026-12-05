import AppKit
import CryptoKit
import Foundation
import Security

// Interface language: Russian if macOS is in Russian, otherwise English
private let isRussian = Locale.preferredLanguages.first?.hasPrefix("ru") ?? false
private func L(_ ru: String, _ en: String) -> String { isRussian ? ru : en }

@_silgen_name("AuthorizationExecuteWithPrivileges")
private func executeWithPrivileges(
    _ authorization: AuthorizationRef,
    _ path: UnsafePointer<CChar>,
    _ flags: AuthorizationFlags,
    _ arguments: UnsafeMutablePointer<UnsafeMutablePointer<CChar>>,
    _ pipe: UnsafeMutablePointer<UnsafeMutablePointer<FILE>?>
) -> OSStatus

struct Strategy {
    let id: String
    let name: String
}

struct GitHubRelease: Decodable {
    let tagName: String
    let assets: [GitHubReleaseAsset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case assets
    }
}

struct GitHubReleaseAsset: Decodable {
    let name: String
    let downloadURL: URL
    let digest: String?

    enum CodingKeys: String, CodingKey {
        case name
        case downloadURL = "browser_download_url"
        case digest
    }
}

@main
struct Zapret2MacMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let fileManager = FileManager.default
    private let menu = NSMenu()
    private var statusItem: NSStatusItem!
    private var startStopItem = NSMenuItem()
    private var statusLine = NSMenuItem()
    private var versionItem = NSMenuItem()
    private var strategyItems: [NSMenuItem] = []
    private var testItem = NSMenuItem()
    private var testing = false
    private var cancelTest = false
    private var testProgress = ""
    private var ipsetItems: [NSMenuItem] = []
    private var strategies: [Strategy] = []
    private var timer: Timer?
    private var updateTimer: Timer?
    private var busy = false
    private var checkingForUpdate = false
    private var lastUpdateCheck = Date.distantPast
    private var updating = false
    private var availableRelease: GitHubRelease?
    private var authorization: AuthorizationRef?

    // GitHub repo with automatic builds, set at build time in Info.plist (key Zapret2MacRepo, "owner/name")
    private var releaseURL: URL? {
        guard let repo = Bundle.main.object(forInfoDictionaryKey: "Zapret2MacRepo") as? String,
              repo.contains("/") else { return nil }
        return URL(string: "https://api.github.com/repos/\(repo)/releases")
    }
    private let releaseAssetName = "Zapret2Mac-macOS-universal.zip"
    private let serviceRoot = "/Library/Zapret2Mac"

    private var dataRoot: URL {
        fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Zapret2Mac", isDirectory: true)
    }

    private var payloadURL: URL {
        Bundle.main.resourceURL!.appendingPathComponent("Payload", isDirectory: true)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            try initializeUserData()
            strategies = try loadStrategies()
        } catch {
            showError(error.localizedDescription)
            NSApp.terminate(nil)
            return
        }
        buildMenu()
        refreshMenu()
        showPendingUpdateError()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.refreshMenu()
        }
        checkForUpdate()
        updateTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            self?.checkForUpdate()
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        if Date().timeIntervalSince(lastUpdateCheck) > 300 { checkForUpdate() }
        refreshMenu()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let authorization {
            AuthorizationFree(authorization, [.destroyRights])
        }
    }

    private func initializeUserData() throws {
        let lists = dataRoot.appendingPathComponent("lists", isDirectory: true)
        try fileManager.createDirectory(at: lists, withIntermediateDirectories: true)
        let defaults = payloadURL.appendingPathComponent("default-lists", isDirectory: true)
        for name in try fileManager.contentsOfDirectory(atPath: defaults.path) {
            let target = lists.appendingPathComponent(name)
            if !fileManager.fileExists(atPath: target.path) {
                try fileManager.copyItem(at: defaults.appendingPathComponent(name), to: target)
            }
        }
        let strategyFile = dataRoot.appendingPathComponent("selected-strategy")
        if !fileManager.fileExists(atPath: strategyFile.path) {
            try writeState("general", to: strategyFile)
        }
        let ipsetFile = dataRoot.appendingPathComponent("ipset-mode")
        if !fileManager.fileExists(atPath: ipsetFile.path) {
            try writeState("none", to: ipsetFile)
        }
    }

    private func loadStrategies() throws -> [Strategy] {
        let text = try String(contentsOf: payloadURL.appendingPathComponent("strategies.tsv"), encoding: .utf8)
        return text.split(whereSeparator: \.isNewline).compactMap { line in
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            return fields.count >= 2 ? Strategy(id: fields[0], name: fields[1]) : nil
        }
    }

    private func buildMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.menu = menu
        menu.delegate = self
        menu.autoenablesItems = false

        statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        menu.addItem(.separator())
        startStopItem = NSMenuItem(title: L("Запустить", "Start"), action: #selector(toggleService), keyEquivalent: "")
        startStopItem.target = self
        menu.addItem(startStopItem)

        let strategyRoot = NSMenuItem(title: L("Выбор стратегии", "Choose strategy"), action: nil, keyEquivalent: "")
        let strategyMenu = NSMenu()
        for strategy in strategies {
            let item = NSMenuItem(title: strategy.name, action: #selector(selectStrategy(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = strategy.id
            strategyMenu.addItem(item)
            strategyItems.append(item)
        }
        strategyRoot.submenu = strategyMenu
        menu.addItem(strategyRoot)

        let ipsetRoot = NSMenuItem(title: L("Переключить IPSet", "Switch IPSet"), action: nil, keyEquivalent: "")
        let ipsetMenu = NSMenu()
        for mode in ["none", "loaded", "any"] {
            let item = NSMenuItem(title: mode, action: #selector(selectIPSet(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode
            ipsetMenu.addItem(item)
            ipsetItems.append(item)
        }
        ipsetRoot.submenu = ipsetMenu
        menu.addItem(ipsetRoot)

        menu.addItem(.separator())
        testItem = NSMenuItem(title: L("Тест стратегий", "Strategy test"), action: #selector(testStrategies), keyEquivalent: "")
        testItem.target = self
        menu.addItem(testItem)
        let engineItem = NSMenuItem(title: engineTitle, action: nil, keyEquivalent: "")
        engineItem.isEnabled = false
        menu.addItem(engineItem)
        let openLists = NSMenuItem(title: L("Открыть списки", "Open lists"), action: #selector(openLists), keyEquivalent: "")
        openLists.target = self
        menu.addItem(openLists)
        let openLog = NSMenuItem(title: L("Открыть журнал", "Open log"), action: #selector(openLog), keyEquivalent: "")
        openLog.target = self
        menu.addItem(openLog)
        menu.addItem(.separator())
        versionItem = NSMenuItem(title: versionTitle, action: #selector(installUpdate), keyEquivalent: "")
        versionItem.target = self
        menu.addItem(versionItem)
        menu.addItem(.separator())
        let more = NSMenuItem(title: L("Другие программы PROXED SERVICE…", "More apps by PROXED SERVICE…"), action: #selector(openMoreApps), keyEquivalent: "")
        more.target = self
        menu.addItem(more)
        let quit = NSMenuItem(title: L("Выход", "Quit"), action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
    }

    private func refreshMenu() {
        guard statusItem != nil else { return }
        let running = isRunning()
        let paused = !running && serviceState() == "paused"
        startStopItem.title = (running || paused) ? L("Остановить", "Stop") : L("Запустить", "Start")
        statusLine.title = running ? L("● Работает", "● Working") : paused ? L("◐ Пауза: включён VPN, вернётся сама", "◐ Paused: VPN is on, will resume by itself") : L("○ Выключено", "○ Off")
        statusItem.button?.image = statusIcon(running: running)
        statusItem.button?.toolTip = running ? L("Zapret2Mac работает", "Zapret2Mac is working")
            : paused ? L("Zapret2Mac на паузе: включён VPN", "Zapret2Mac is paused: VPN is on") : L("Zapret2Mac выключен", "Zapret2Mac is off")
        let selectedStrategy = readState(from: dataRoot.appendingPathComponent("selected-strategy"))
        for item in strategyItems {
            item.state = item.representedObject as? String == selectedStrategy ? .on : .off
            item.isEnabled = !busy
        }
        let selectedIPSet = readState(from: dataRoot.appendingPathComponent("ipset-mode"))
        for item in ipsetItems {
            item.state = item.representedObject as? String == selectedIPSet ? .on : .off
            item.isEnabled = !busy
        }
        startStopItem.isEnabled = !busy && !testing
        testItem.title = testing ? (cancelTest ? L("Остановка теста…", "Stopping test…") : L("Остановить тест — \(testProgress)", "Stop test — \(testProgress)")) : L("Тест стратегий", "Strategy test")
        testItem.isEnabled = !busy && !(testing && cancelTest)
        for item in strategyItems { item.isEnabled = item.isEnabled && !testing }
        if updating {
            versionItem.title = L("Установка обновления..", "Installing update…")
        } else if let release = availableRelease {
            versionItem.title = L("Версия \(currentVersion) — обновить до \(displayVersion(release.tagName))", "Version \(currentVersion) — update to \(displayVersion(release.tagName))")
        } else {
            versionItem.title = versionTitle
        }
        versionItem.isEnabled = availableRelease != nil && !busy && !updating
    }

    // green Z = working, grey crossed-out Z = off or paused
    private func statusIcon(running: Bool) -> NSImage {
        let color: NSColor = running ? .systemGreen : .systemGray
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            color.setStroke()
            let z = NSBezierPath()
            z.lineWidth = 2.2
            z.lineCapStyle = .round
            z.lineJoinStyle = .round
            z.move(to: NSPoint(x: 4, y: 14))
            z.line(to: NSPoint(x: 14, y: 14))
            z.line(to: NSPoint(x: 4, y: 4))
            z.line(to: NSPoint(x: 14, y: 4))
            z.stroke()
            if !running {
                let slash = NSBezierPath()
                slash.lineWidth = 2.4
                slash.lineCapStyle = .round
                slash.move(to: NSPoint(x: 3, y: 15))
                slash.line(to: NSPoint(x: 15, y: 3))
                slash.stroke()
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    private func serviceState() -> String {
        readState(from: URL(fileURLWithPath: serviceRoot + "/state"))
    }

    private func isRunning() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        process.arguments = ["-x", "nfqws2"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0 && serviceState() == "running"
        } catch {
            return false
        }
    }

    private func readState(from url: URL) -> String {
        guard let value = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func writeState(_ value: String, to url: URL) throws {
        try (value + "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    @objc private func toggleService() {
        if isRunning() || serviceState() == "paused" {
            runPrivileged(script: "stop.sh", arguments: [])
        } else {
            runPrivileged(script: "install.sh", arguments: [dataRoot.path])
        }
    }

    @objc private func selectStrategy(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        do {
            try writeState(id, to: dataRoot.appendingPathComponent("selected-strategy"))
            refreshMenu()
            applyIfRunning()
        } catch {
            showError(error.localizedDescription)
        }
    }

    @objc private func selectIPSet(_ sender: NSMenuItem) {
        guard let mode = sender.representedObject as? String else { return }
        do {
            try writeState(mode, to: dataRoot.appendingPathComponent("ipset-mode"))
            refreshMenu()
            applyIfRunning()
        } catch {
            showError(error.localizedDescription)
        }
    }

    private func applyIfRunning() {
        // the running service notices the new choice by itself within ~2 seconds
    }

    @objc private func openMoreApps() {
        if let url = URL(string: "https://github.com/ProxedService") { NSWorkspace.shared.open(url) }
    }

    @objc private func openLists() {
        NSWorkspace.shared.open(dataRoot.appendingPathComponent("lists", isDirectory: true))
    }

    @objc private func openLog() {
        let log = URL(fileURLWithPath: serviceRoot + "/zapret.log")
        if fileManager.fileExists(atPath: log.path) {
            NSWorkspace.shared.open(log)
        } else {
            showInformation(L("Журнала пока нет: служба ещё не запускалась.", "No log yet: the service has not been started."))
        }
    }

    private var engineTitle: String {
        let file = payloadURL.appendingPathComponent("zapret2-version.txt")
        let version = (try? String(contentsOf: file, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "?"
        return L("Движок zapret2: \(version)", "zapret2 engine: \(version)")
    }

    private var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    private var versionTitle: String {
        L("Версия \(currentVersion)", "Version \(currentVersion)")
    }

    private func displayVersion(_ version: String) -> String {
        version.first == "v" || version.first == "V" ? String(version.dropFirst()) : version
    }

    private func bundledVersion(_ releaseVersion: String) -> String {
        displayVersion(releaseVersion).split(separator: "-", maxSplits: 1).first.map(String.init) ?? displayVersion(releaseVersion)
    }

    private func checkForUpdate() {
        if checkingForUpdate || updating { return }
        guard let releaseURL else { return }
        checkingForUpdate = true
        lastUpdateCheck = Date()
        let url = URL(string: releaseURL.absoluteString + "?t=\(Int(Date().timeIntervalSince1970 * 1000))&per_page=1")!
        var request = URLRequest(url: url, timeoutInterval: 12)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("zapret2-mac", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { [weak self] data, response, _ in
            guard let self else { return }
            var release: GitHubRelease?
            var completed = false
            if let response = response as? HTTPURLResponse,
               response.statusCode == 200,
               let data,
               let decoded = try? JSONDecoder().decode([GitHubRelease].self, from: data),
               let latest = decoded.first {
                completed = true
                if latest.assets.contains(where: { $0.name == self.releaseAssetName }),
                   self.isNewer(latest.tagName, than: self.currentVersion) {
                    release = latest
                }
            }
            DispatchQueue.main.async {
                self.checkingForUpdate = false
                if completed {
                    self.availableRelease = release
                }
                self.refreshMenu()
            }
        }.resume()
    }

    private func isNewer(_ candidate: String, than installed: String) -> Bool {
        bundledVersion(candidate).compare(displayVersion(installed), options: [.numeric, .caseInsensitive]) == .orderedDescending
    }

    @objc private func installUpdate() {
        guard let release = availableRelease,
              let asset = release.assets.first(where: { $0.name == releaseAssetName }),
              !updating else { return }
        let target = Bundle.main.bundleURL.standardizedFileURL
        guard target.pathExtension == "app",
              !target.path.contains("/AppTranslocation/") else {
            showError(L("Переместите Zapret2Mac.app из защищённой папки (например, в папку Applications) и запустите снова", "Move Zapret2Mac.app out of the protected folder (for example, to Applications) and launch it again"))
            return
        }
        updating = true
        refreshMenu()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let source = self.fileManager.temporaryDirectory.appendingPathComponent("Zapret2Mac-\(UUID().uuidString).zip")
            do {
                let arguments = ["-fL", "--connect-timeout", "10", "-A", "zapret2-mac", "-o", source.path, asset.downloadURL.absoluteString]
                do {
                    try self.runProcess("/usr/bin/curl", arguments: ["--max-time", "120"] + arguments)
                }
                try self.prepareAndLaunchUpdate(source: source, release: release, asset: asset, target: target)
                DispatchQueue.main.async {
                    NSApp.terminate(nil)
                }
            } catch {
                try? self.fileManager.removeItem(at: source)
                DispatchQueue.main.async {
                    self.updating = false
                    self.refreshMenu()
                    self.showError(error.localizedDescription)
                }
            }
        }
    }

    private func prepareAndLaunchUpdate(source: URL, release: GitHubRelease, asset: GitHubReleaseAsset, target: URL) throws {
        let workRoot = fileManager.temporaryDirectory.appendingPathComponent("Zapret2Mac-Update-\(UUID().uuidString)", isDirectory: true)
        let archive = workRoot.appendingPathComponent(releaseAssetName)
        let extracted = workRoot.appendingPathComponent("extracted", isDirectory: true)
        do {
            try fileManager.createDirectory(at: extracted, withIntermediateDirectories: true)
            try fileManager.moveItem(at: source, to: archive)
            try verifyDigest(of: archive, expected: asset.digest)
            try runProcess("/usr/bin/ditto", arguments: ["-x", "-k", archive.path, extracted.path])
            let app = extracted.appendingPathComponent("Zapret2Mac.app", isDirectory: true)
            try verifyUpdate(app, version: release.tagName)
            let updater = payloadURL.appendingPathComponent("update-app.sh")
            let updaterCopy = workRoot.appendingPathComponent("update-app.sh")
            try fileManager.copyItem(at: updater, to: updaterCopy)
            let log = dataRoot.appendingPathComponent("update.log")
            let command = ([
                "/usr/bin/nohup", "/bin/sh", updaterCopy.path, app.path, target.path,
                String(ProcessInfo.processInfo.processIdentifier), workRoot.path,
                (isRunning() || serviceState() == "paused") ? "1" : "0", dataRoot.path, String(getuid()), String(getgid())
            ].map(shellQuote).joined(separator: " ")) + " >\(shellQuote(log.path)) 2>&1 </dev/null &"
            let result = try executePrivileged(command: command)
            guard result.status == 0 else {
                throw NSError(domain: "Zapret2Mac.Update", code: 2, userInfo: [NSLocalizedDescriptionKey: result.output.isEmpty ? L("Не удалось запустить установку обновления", "Could not start installing the update") : result.output])
            }
        } catch {
            try? fileManager.removeItem(at: workRoot)
            throw error
        }
    }

    private func verifyDigest(of archive: URL, expected: String?) throws {
        guard let expected, expected.hasPrefix("sha256:") else { return }
        let data = try Data(contentsOf: archive, options: .mappedIfSafe)
        let actual = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard actual.caseInsensitiveCompare(String(expected.dropFirst(7))) == .orderedSame else {
            throw NSError(domain: "Zapret2Mac.Update", code: 3, userInfo: [NSLocalizedDescriptionKey: L("Контрольная сумма обновления не совпала", "Update checksum does not match")])
        }
    }

    private func verifyUpdate(_ app: URL, version: String) throws {
        guard fileManager.fileExists(atPath: app.path),
              let bundle = Bundle(url: app),
              bundle.bundleIdentifier == Bundle.main.bundleIdentifier,
              let bundledVersion = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              displayVersion(bundledVersion) == self.bundledVersion(version) else {
            throw NSError(domain: "Zapret2Mac.Update", code: 4, userInfo: [NSLocalizedDescriptionKey: L("Архив релиза содержит неподходящую версию приложения", "The release archive contains a wrong app version")])
        }
        try runProcess("/usr/bin/codesign", arguments: ["--verify", "--deep", "--strict", app.path])
        // `lipo -verify_arch` is broken on macOS 27, so read the list of CPU types instead
        let executable = app.appendingPathComponent("Contents/MacOS/Zapret2Mac")
        let archs = try processOutput("/usr/bin/lipo", arguments: ["-archs", executable.path]).split(separator: " ").map(String.init)
        guard archs.contains("x86_64"), archs.contains("arm64") else {
            throw NSError(domain: "Zapret2Mac.Update", code: 5, userInfo: [NSLocalizedDescriptionKey: L("Обновление собрано не для всех типов Mac", "The update is not built for all Mac types")])
        }
    }

    private func processOutput(_ path: String, arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (String(data: data, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func runProcess(_ path: String, arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        let errorPipe = Pipe()
        process.standardError = errorPipe
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let data = errorPipe.fileHandleForReading.readDataToEndOfFile()
            let message = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            throw NSError(domain: "Zapret2Mac.Update", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: message?.isEmpty == false ? message! : L("Проверка обновления не пройдена", "Update verification failed")])
        }
    }

    private func showPendingUpdateError() {
        let file = dataRoot.appendingPathComponent("update-error")
        guard let message = try? String(contentsOf: file, encoding: .utf8), !message.isEmpty else { return }
        try? fileManager.removeItem(at: file)
        showError(message)
    }

    // MARK: strategy test
    // The running service picks up a new selected-strategy by itself, so the test needs no password:
    // switch strategy -> wait until the service restarts with it -> open the test sites -> score.

    private struct TestResult { let id: String; let name: String; let ok: Int; let total: Int; let time: Double; let failed: [String] }

    private func loadTargets() -> [(String, String)] {
        guard let text = try? String(contentsOf: payloadURL.appendingPathComponent("targets.txt"), encoding: .utf8) else { return [] }
        return text.split(whereSeparator: \.isNewline).compactMap { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.hasPrefix("#"), let eq = line.firstIndex(of: "=") else { return nil }
            let key = line[..<eq].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            return value.hasPrefix("https://") || value.hasPrefix("http://") ? (key, value) : nil
        }
    }

    private func serviceRestarts() -> Int {
        guard let text = try? String(contentsOf: URL(fileURLWithPath: serviceRoot + "/zapret.log"), encoding: .utf8) else { return 0 }
        return text.components(separatedBy: "\n").filter { $0.contains(" running (") }.count
    }

    /// one HTTPS check with curl: any HTTP answer = the site is reachable
    private func probe(_ url: String) -> (Bool, Double) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
        process.arguments = ["-s", "-o", "/dev/null", "-m", "6", "--connect-timeout", "4", "-w", "%{http_code} %{time_total}", url]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return (false, 6) }
        process.waitUntilExit()
        let out = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let parts = out.split(separator: " ")
        let code = parts.first.map(String.init) ?? "000"
        let time = parts.count > 1 ? Double(parts[1]) ?? 6 : 6
        return (code != "000", time)
    }

    @objc private func testStrategies() {
        if testing {
            cancelTest = true
            refreshMenu()
            return
        }
        guard isRunning() else {
            showInformation(serviceState() == "paused"
                ? L("Сейчас включён VPN, Zapret2Mac на паузе. Выключите VPN и запустите тест снова.", "A VPN is on, so Zapret2Mac is paused. Turn the VPN off and run the test again.")
                : L("Сначала нажмите «Запустить», потом запускайте тест.", "Click “Start” first, then run the test."))
            return
        }
        let targets = loadTargets()
        guard !targets.isEmpty else { showError(L("Не найден список сайтов для теста", "Test site list not found")); return }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = L("Тест стратегий", "Strategy test")
        alert.informativeText = L("Zapret2Mac по очереди включит все \(strategies.count) стратегий и проверит \(targets.count) сайтов (YouTube, Discord и другие). Это займёт 5–8 минут. Пароль не нужен.\n\nВ конце будет выбрана лучшая стратегия. Повторное нажатие на пункт меню остановит тест.", "Zapret2Mac will turn on all \(strategies.count) strategies one by one and check \(targets.count) sites (YouTube, Discord and others). This takes 5–8 minutes. No password needed.\n\nThe best strategy is selected at the end. Click the menu item again to stop the test.")
        alert.addButton(withTitle: L("Запустить", "Start"))
        alert.addButton(withTitle: L("Отмена", "Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let selectedFile = dataRoot.appendingPathComponent("selected-strategy")
        let original = readState(from: selectedFile)
        let list = strategies
        testing = true
        cancelTest = false
        testProgress = "0/\(list.count)"
        refreshMenu()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            var results: [TestResult] = []
            var problem: String?
            for (index, strategy) in list.enumerated() {
                if self.cancelTest { break }
                DispatchQueue.main.async {
                    self.testProgress = "\(index + 1)/\(list.count)"
                    self.refreshMenu()
                }
                let before = self.serviceRestarts()
                let current = self.readState(from: selectedFile)
                if current != strategy.id {
                    try? self.writeState(strategy.id, to: selectedFile)
                    var applied = false
                    for _ in 0..<40 {   // up to 20 s
                        Thread.sleep(forTimeInterval: 0.5)
                        if self.serviceRestarts() > before { applied = true; break }
                    }
                    if !applied {
                        problem = self.serviceState() == "paused" ? L("Включился VPN — тест остановлен.", "A VPN was turned on — test stopped.") : L("Служба не перезапустилась со стратегией \(strategy.name).", "The service did not restart with strategy \(strategy.name).")
                        break
                    }
                    Thread.sleep(forTimeInterval: 1)
                }
                var checks = [(Bool, Double)](repeating: (false, 6), count: targets.count)
                checks.withUnsafeMutableBufferPointer { buffer in
                    DispatchQueue.concurrentPerform(iterations: targets.count) { i in
                        buffer[i] = self.probe(targets[i].1)
                    }
                }
                let failed = zip(targets, checks).filter { !$0.1.0 }.map { $0.0.0 }
                results.append(TestResult(id: strategy.id, name: strategy.name,
                                          ok: checks.filter { $0.0 }.count, total: targets.count,
                                          time: checks.reduce(0) { $0 + $1.1 }, failed: failed))
            }

            let ranked = results.sorted { $0.ok != $1.ok ? $0.ok > $1.ok : $0.time < $1.time }
            let cancelled = self.cancelTest
            let best = (cancelled || problem != nil) ? nil : ranked.first
            try? self.writeState(best?.id ?? (original.isEmpty ? "general" : original), to: selectedFile)

            var report = L("Тест стратегий Zapret2Mac — \(Date())\n", "Zapret2Mac strategy test — \(Date())\n")
            if let best { report += L("Лучшая: \(best.name) — открылось \(best.ok) из \(best.total)\n", "Best: \(best.name) — opened \(best.ok) of \(best.total)\n") }
            if cancelled { report += L("Тест остановлен, возвращена прежняя стратегия.\n", "Test stopped, previous strategy restored.\n") }
            if let problem { report += problem + "\n" }
            report += L("\nМесто  Стратегия                       Открылось  Время   Не открылось\n", "\nRank   Strategy                        Opened     Time    Failed\n")
            for (i, r) in ranked.enumerated() {
                let name = r.name.padding(toLength: 30, withPad: " ", startingAt: 0)
                report += String(format: "%4d.  %@  %2d/%-2d    %5.1fs  ", i + 1, name, r.ok, r.total, r.time) + r.failed.joined(separator: ", ") + "\n"
            }
            let reportURL = self.dataRoot.appendingPathComponent("strategy-test.txt")
            try? report.write(to: reportURL, atomically: true, encoding: .utf8)

            DispatchQueue.main.async {
                self.testing = false
                self.cancelTest = false
                self.refreshMenu()
                if let best {
                    NSWorkspace.shared.open(reportURL)
                    self.showInformation(L("Лучшая стратегия: \(best.name)\nОткрылось \(best.ok) из \(best.total) сайтов. Она уже включена.", "Best strategy: \(best.name)\nOpened \(best.ok) of \(best.total) sites. It is already on."))
                } else if let problem {
                    self.showError(problem)
                } else if cancelled {
                    self.showInformation(L("Тест остановлен. Возвращена прежняя стратегия.", "Test stopped. Previous strategy restored."))
                }
            }
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    private func runPrivileged(script: String, arguments: [String], completion: ((String?) -> Void)? = nil) {
        if busy { return }
        busy = true
        refreshMenu()
        let payload = payloadURL
        let dataArguments = arguments
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            var failure: String?
            let stagingRoot = self.fileManager.temporaryDirectory.appendingPathComponent("Zapret2Mac-\(UUID().uuidString)", isDirectory: true)
            let stagedPayload = stagingRoot.appendingPathComponent("Payload", isDirectory: true)
            do {
                try self.fileManager.createDirectory(at: stagingRoot, withIntermediateDirectories: true)
                try self.fileManager.copyItem(at: payload, to: stagedPayload)
                var commandArguments = [stagedPayload.path]
                if script == "install.sh" {
                    commandArguments = [stagedPayload.path] + dataArguments
                } else {
                    commandArguments = dataArguments
                }
                let command = (["/bin/sh", stagedPayload.appendingPathComponent(script).path] + commandArguments)
                    .map(self.shellQuote)
                    .joined(separator: " ")
                let result = try self.executePrivileged(command: command + " 2>&1")
                if result.status != 0 {
                    failure = result.output.isEmpty ? L("Операция не выполнена", "Operation failed") : result.output
                    let diagnostics = self.serviceDiagnostics()
                    if !diagnostics.isEmpty {
                        failure = (failure ?? L("Операция не выполнена", "Operation failed")) + "\n\n" + diagnostics
                    }
                }
            } catch {
                failure = error.localizedDescription
            }
            try? self.fileManager.removeItem(at: stagingRoot)
            DispatchQueue.main.async {
                self.busy = false
                self.refreshMenu()
                if let failure { self.showError(failure) }
                completion?(failure)
            }
        }
    }

    private func executePrivileged(command: String) throws -> (status: Int32, output: String) {
        var auth = authorization
        if auth == nil {
            let status = kAuthorizationRightExecute.withCString { name in
                var item = AuthorizationItem(name: name, valueLength: 0, value: nil, flags: 0)
                return withUnsafeMutablePointer(to: &item) { item in
                    var rights = AuthorizationRights(count: 1, items: item)
                    return AuthorizationCreate(&rights, nil, [.interactionAllowed, .extendRights], &auth)
                }
            }
            guard status == errAuthorizationSuccess, let auth else {
                throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
            }
            authorization = auth
        }
        guard let auth else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(errAuthorizationInvalidRef)) }
        let arguments = calloc(3, MemoryLayout<UnsafeMutablePointer<CChar>>.stride)!
            .bindMemory(to: UnsafeMutablePointer<CChar>.self, capacity: 3)
        arguments[0] = strdup("-c")!
        let marker = "ZAPRET2_EXIT_STATUS="
        let wrappedCommand = command + "\nresult=$?\nprintf '\\n" + marker + "%d\\n' \"$result\""
        arguments[1] = strdup(wrappedCommand)!
        defer {
            free(arguments[0])
            free(arguments[1])
            free(arguments)
        }
        var pipe: UnsafeMutablePointer<FILE>?
        let executeStatus = "/bin/sh".withCString {
            executeWithPrivileges(auth, $0, [], arguments, &pipe)
        }
        guard executeStatus == errAuthorizationSuccess, let pipe else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(executeStatus))
        }
        var output = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = fread(&buffer, 1, buffer.count, pipe)
            if count == 0 { break }
            output.append(buffer, count: count)
        }
        fclose(pipe)
        var text = String(data: output, encoding: .utf8) ?? ""
        guard let range = text.range(of: marker, options: .backwards) else { return (1, text) }
        let statusText = text[range.upperBound...].prefix { $0.isNumber }
        let exitStatus = Int32(statusText) ?? 1
        text.removeSubrange(range.lowerBound...)
        return (exitStatus, text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private func serviceDiagnostics() -> String {
        let root = URL(fileURLWithPath: serviceRoot, isDirectory: true)
        for name in ["engine.log", "zapret.log"] {
            let url = root.appendingPathComponent(name)
            if let text = try? String(contentsOf: url, encoding: .utf8) {
                let lines = text.split(whereSeparator: \.isNewline).suffix(18)
                if !lines.isEmpty { return lines.joined(separator: "\n") }
            }
        }
        return ""
    }

    private func showError(_ message: String) {
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.alertStyle = .critical
            alert.messageText = "Zapret2Mac"
            alert.informativeText = message
            alert.runModal()
        }
    }

    private func showInformation(_ message: String) {
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.alertStyle = .informational
            alert.messageText = "Zapret2Mac"
            alert.informativeText = message
            alert.runModal()
        }
    }
}
