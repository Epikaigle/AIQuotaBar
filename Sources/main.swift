import AppKit
import Darwin
import Foundation

// MARK: - Localization

private enum L10n {
    static let isFrench: Bool = {
        if let langIdx = CommandLine.arguments.firstIndex(of: "--lang"),
           langIdx + 1 < CommandLine.arguments.count {
            let arg = CommandLine.arguments[langIdx + 1].lowercased()
            if arg.hasPrefix("fr") { return true }
            if arg.hasPrefix("en") { return false }
        }
        return Locale.preferredLanguages.first?.lowercased().hasPrefix("fr") == true
    }()

    static var dayUnit: String { isFrench ? "j" : "d" }
    static var weeklyFallback: String { isFrench ? "7j" : "7d" }
    static var refresh: String { isFrench ? "Actualiser" : "Refresh" }
    static var connectAntigravity: String { isFrench ? "Se connecter" : "Sign in" }
    static var quit: String { isFrench ? "Quitter" : "Quit" }
    static var tooltip: String {
        isFrench
            ? "Clic : actualiser · Clic droit : menu"
            : "Click: refresh · Right-click: menu"
    }
}

// MARK: - Quota Models

private func parseISO8601Date(_ raw: String?) -> Date? {
    guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
          !trimmed.isEmpty else {
        return nil
    }
    let fractionalFormatter = ISO8601DateFormatter()
    fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = fractionalFormatter.date(from: trimmed) {
        return date
    }
    let standardFormatter = ISO8601DateFormatter()
    standardFormatter.formatOptions = [.withInternetDateTime]
    return standardFormatter.date(from: trimmed)
}

private func formatRemainingDuration(until resetsAt: Date?, now: Date, fallback: String) -> String {
    guard let resetsAt else { return fallback }
    let seconds = resetsAt.timeIntervalSince(now)
    guard seconds > 0 else { return fallback }

    let totalMinutes = Int((seconds / 60.0).rounded())
    if totalMinutes < 60 {
        return "\(max(1, totalMinutes))m"
    }

    let days = totalMinutes / (24 * 60)
    let remainingMinutesAfterDays = totalMinutes % (24 * 60)
    let hours = remainingMinutesAfterDays / 60
    let minutes = remainingMinutesAfterDays % 60

    if days > 0 {
        return hours > 0 ? "\(days)\(L10n.dayUnit) \(hours)h" : "\(days)\(L10n.dayUnit)"
    }
    if minutes > 0 {
        return "\(hours)h\(String(format: "%02d", minutes))"
    }
    return "\(hours)h"
}

struct QuotaResult {
    let fiveHourRemaining: Int?
    let weeklyRemaining: Int?
    let fiveHourResetsAt: Date?
    let weeklyResetsAt: Date?
    let needsAuth: Bool
    let source: String?

    init(
        fiveHourRemaining: Int?,
        weeklyRemaining: Int?,
        fiveHourResetsAt: Date? = nil,
        weeklyResetsAt: Date? = nil,
        needsAuth: Bool,
        source: String? = nil
    ) {
        self.fiveHourRemaining = fiveHourRemaining
        self.weeklyRemaining = weeklyRemaining
        self.fiveHourResetsAt = fiveHourResetsAt
        self.weeklyResetsAt = weeklyResetsAt
        self.needsAuth = needsAuth
        self.source = source
    }

    var hasAnyValue: Bool {
        fiveHourRemaining != nil || weeklyRemaining != nil
    }

    func formattedTitle(now: Date = Date()) -> String {
        let fiveLabel = formatRemainingDuration(until: fiveHourResetsAt, now: now, fallback: "5h")
        let weeklyLabel = formatRemainingDuration(until: weeklyResetsAt, now: now, fallback: L10n.weeklyFallback)

        switch (fiveHourRemaining, weeklyRemaining) {
        case let (.some(fiveH), .some(weekly)):
            return " \(fiveLabel) \(fiveH)% · \(weeklyLabel) \(weekly)%"
        case let (.some(fiveH), .none):
            return " \(fiveLabel) \(fiveH)%"
        case let (.none, .some(weekly)):
            return " \(weeklyLabel) \(weekly)%"
        case (.none, .none):
            return " --"
        }
    }
}

// MARK: - Vector SVG Icons

private let antigravitySVGPath = "M85.2843 88.0301C90.1329 91.6664 97.4057 89.2422 90.7389 82.5755C70.7389 63.1816 74.9813 9.84827 50.1329 9.84827C25.2843 9.84827 29.5267 63.1816 9.52673 82.5755C2.25402 89.8483 10.1328 91.6664 14.9813 88.0301C33.7692 75.3028 32.5571 52.8786 50.1329 52.8786C67.7086 52.8786 66.4965 75.3028 85.2843 88.0301Z"

private let codexSVGPath = "M83.7733 42.8087C84.6678 40.1149 84.9771 37.2613 84.6807 34.4385C84.3843 31.6156 83.489 28.8885 82.0544 26.4394C77.6908 18.8436 68.9203 14.9365 60.3548 16.7725C57.9831 14.1344 54.9591 12.1668 51.5864 11.0673C48.2137 9.96772 44.611 9.77498 41.1402 10.5084C37.6694 11.2418 34.4527 12.8755 31.8132 15.2455C29.1736 17.6155 27.204 20.6383 26.1024 24.0103C23.3212 24.5806 20.6938 25.738 18.3958 27.405C16.0977 29.0721 14.1819 31.2104 12.7765 33.6772C8.36538 41.2609 9.3669 50.8267 15.2527 57.3327C14.3549 60.0251 14.0424 62.8782 14.3361 65.7012C14.6298 68.5241 15.523 71.2518 16.9558 73.7017C21.325 81.3002 30.1011 85.207 38.6712 83.3686C40.5554 85.4904 42.8707 87.1858 45.4623 88.3416C48.0539 89.4975 50.8622 90.0871 53.6999 90.0713C62.4793 90.079 70.2575 84.4114 72.9393 76.0515C75.7201 75.4802 78.347 74.3225 80.6449 72.6555C82.9427 70.9886 84.8587 68.8507 86.2649 66.3846C90.6227 58.8145 89.6172 49.3005 83.7733 42.8087ZM53.6999 84.8356C50.1955 84.8411 46.801 83.6129 44.1116 81.3661L44.5848 81.098L60.5123 71.9043C60.9087 71.6718 61.2379 71.3402 61.4674 70.942C61.6969 70.5439 61.8189 70.0929 61.8215 69.6333V47.1769L68.5553 51.072C68.6225 51.1063 68.6694 51.1707 68.6814 51.2456V69.854C68.6641 78.1208 61.9667 84.8183 53.6999 84.8356ZM21.4977 71.0843C19.7402 68.0497 19.1092 64.4925 19.7156 61.0386L20.1885 61.3225L36.1321 70.5165C36.5266 70.748 36.9757 70.87 37.4331 70.87C37.8905 70.87 38.3396 70.748 38.7341 70.5165L58.21 59.2883V67.0628C58.2081 67.1031 58.1973 67.1424 58.1782 67.1779C58.1591 67.2134 58.1322 67.2441 58.0996 67.2678L41.9671 76.5722C34.798 80.7022 25.6388 78.2463 21.4977 71.0843ZM17.3026 36.3898C19.0723 33.3357 21.8655 31.0062 25.1878 29.8138V48.7376C25.1818 49.1949 25.2986 49.6453 25.5261 50.042C25.7535 50.4387 26.0833 50.7671 26.4809 50.9928L45.8622 62.1739L39.1283 66.069C39.0919 66.0883 39.0513 66.0984 39.0101 66.0984C38.9689 66.0984 38.9283 66.0883 38.8919 66.069L22.7908 56.7809C15.6359 52.6337 13.1822 43.4816 17.3026 36.3112V36.3898ZM72.624 49.2426L53.1792 37.9512L59.8976 34.0718C59.9341 34.0524 59.9747 34.0423 60.016 34.0423C60.0573 34.0423 60.0979 34.0524 60.1344 34.0718L76.2355 43.3761C78.6973 44.7966 80.7043 46.8882 82.0221 49.4065C83.3398 51.9249 83.914 54.7661 83.6775 57.5985C83.4411 60.431 82.4038 63.1377 80.6867 65.4027C78.9696 67.6677 76.6436 69.3975 73.9803 70.3901V51.466C73.9663 51.0096 73.834 50.5647 73.5962 50.1749C73.3584 49.7851 73.0234 49.4638 72.624 49.2426ZM79.3261 39.1657L78.8529 38.8815L62.9411 29.6089C62.5442 29.376 62.0924 29.2532 61.6322 29.2532C61.172 29.2532 60.7202 29.376 60.3233 29.6089L40.8629 40.8374V33.0628C40.8587 33.0233 40.8654 32.9834 40.882 32.9473C40.8987 32.9113 40.9248 32.8803 40.9575 32.8579L57.0586 23.5692C59.5263 22.1476 62.3478 21.458 65.193 21.5811C68.0382 21.7042 70.7896 22.6348 73.1253 24.2642C75.461 25.8936 77.2845 28.1543 78.3825 30.782C79.4806 33.4097 79.8077 36.2957 79.3257 39.1025V39.1657H79.3261ZM37.1888 52.9484L30.455 49.069C30.4213 49.0487 30.3925 49.0212 30.3707 48.9884C30.3488 48.9557 30.3345 48.9186 30.3286 48.8797V30.3188C30.3323 27.4714 31.1466 24.6839 32.6761 22.2822C34.2057 19.8805 36.3874 17.9639 38.9661 16.7564C41.5448 15.549 44.4139 15.1005 47.2381 15.4636C50.0622 15.8267 52.7247 16.9862 54.9141 18.8067L54.4409 19.0748L38.5134 28.2686C38.117 28.5011 37.7879 28.8327 37.5584 29.2308C37.329 29.629 37.207 30.0799 37.2045 30.5395L37.1888 52.9487V52.9484ZM40.8472 45.0632L49.5209 40.0643L58.21 45.0635V55.0615L49.5523 60.0608L40.8632 55.0615L40.8472 45.0632Z"

private enum SVGToken {
    case command(Character)
    case number(CGFloat)
}

private func tokenizeSVGPath(_ d: String) -> [SVGToken] {
    var tokens: [SVGToken] = []
    let chars = Array(d)
    var i = 0
    let count = chars.count

    while i < count {
        let ch = chars[i]
        if ch.isWhitespace || ch == "," {
            i += 1
            continue
        }
        if ch.isLetter {
            tokens.append(.command(ch))
            i += 1
            continue
        }
        if ch == "-" || ch == "+" || ch == "." || ch.isNumber {
            let start = i
            if ch == "-" || ch == "+" {
                i += 1
            }
            var seenDot = (ch == ".")
            while i < count {
                let c = chars[i]
                if c.isNumber {
                    i += 1
                } else if c == "." && !seenDot {
                    seenDot = true
                    i += 1
                } else if (c == "e" || c == "E") && i + 1 < count {
                    i += 1
                    if chars[i] == "-" || chars[i] == "+" {
                        i += 1
                    }
                } else {
                    break
                }
            }
            let numStr = String(chars[start..<i])
            if let val = Double(numStr) {
                tokens.append(.number(CGFloat(val)))
            }
            continue
        }
        i += 1
    }
    return tokens
}

private func parseSVGPath(_ d: String) -> CGPath {
    let path = CGMutablePath()
    let tokens = tokenizeSVGPath(d)
    var idx = 0
    var currentCmd: Character = "M"
    var currentPoint = CGPoint.zero

    func nextNumber() -> CGFloat? {
        guard idx < tokens.count, case let .number(val) = tokens[idx] else { return nil }
        idx += 1
        return val
    }

    while idx < tokens.count {
        if case let .command(cmd) = tokens[idx] {
            currentCmd = cmd
            idx += 1
            if cmd == "Z" || cmd == "z" {
                path.closeSubpath()
                currentPoint = path.currentPoint
                continue
            }
        }

        switch currentCmd {
        case "M":
            guard let x = nextNumber(), let y = nextNumber() else { break }
            currentPoint = CGPoint(x: x, y: y)
            path.move(to: currentPoint)
            currentCmd = "L"
        case "L":
            guard let x = nextNumber(), let y = nextNumber() else { break }
            currentPoint = CGPoint(x: x, y: y)
            path.addLine(to: currentPoint)
        case "H":
            guard let x = nextNumber() else { break }
            currentPoint = CGPoint(x: x, y: currentPoint.y)
            path.addLine(to: currentPoint)
        case "V":
            guard let y = nextNumber() else { break }
            currentPoint = CGPoint(x: currentPoint.x, y: y)
            path.addLine(to: currentPoint)
        case "C":
            guard let x1 = nextNumber(), let y1 = nextNumber(),
                  let x2 = nextNumber(), let y2 = nextNumber(),
                  let x = nextNumber(), let y = nextNumber() else { break }
            currentPoint = CGPoint(x: x, y: y)
            path.addCurve(
                to: currentPoint,
                control1: CGPoint(x: x1, y: y1),
                control2: CGPoint(x: x2, y: y2)
            )
        default:
            idx += 1
        }
    }
    return path
}

private func renderVectorTemplateIcon(svgPath: String, size: NSSize = NSSize(width: 16, height: 16)) -> NSImage {
    let cgPath = parseSVGPath(svgPath)
    let image = NSImage(size: size, flipped: true) { rect in
        guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
        ctx.saveGState()
        ctx.scaleBy(x: rect.width / 100.0, y: rect.height / 100.0)
        ctx.addPath(cgPath)
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillPath(using: .winding)
        ctx.restoreGState()
        return true
    }
    image.isTemplate = true
    return image
}

private func dumpIconPreview(svgPath: String, to outputURL: URL) throws {
    let pixelSize = 64
    let cgPath = parseSVGPath(svgPath)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        return
    }

    NSGraphicsContext.saveGraphicsState()
    if let nsCtx = NSGraphicsContext(bitmapImageRep: rep) {
        NSGraphicsContext.current = nsCtx
        let ctx = nsCtx.cgContext
        ctx.setFillColor(NSColor(calibratedRed: 0.11, green: 0.11, blue: 0.12, alpha: 1.0).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize))

        ctx.translateBy(x: 0, y: CGFloat(pixelSize))
        ctx.scaleBy(x: CGFloat(pixelSize) / 100.0, y: -CGFloat(pixelSize) / 100.0)
        ctx.addPath(cgPath)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillPath(using: .winding)
    }
    NSGraphicsContext.restoreGraphicsState()

    if let pngData = rep.representation(using: .png, properties: [:]) {
        try pngData.write(to: outputURL)
    }
}

// MARK: - Codable Payloads

private struct CodexBarEntry: Decodable {
    let provider: String?
    let source: String?
    let usage: CodexBarUsage?
    let error: CodexBarError?
}

private struct CodexBarError: Decodable {
    let message: String?
}

private struct CodexBarUsage: Decodable {
    let primary: CodexBarWindow?
    let secondary: CodexBarWindow?
    let extraRateWindows: [CodexBarExtraWindow]?
}

private struct CodexBarExtraWindow: Decodable {
    let id: String?
    let title: String?
    let window: CodexBarWindow?
}

private struct CodexBarWindow: Decodable {
    let usedPercent: Double?
    let windowMinutes: Int?
    let resetsAt: String?
}

private struct AgyUsageResponse: Decodable {
    let status: String?
    let command: AgyCommand?
}

private struct AgyCommand: Decodable {
    let name: String?
    let data: AgyCommandData?
}

private struct AgyCommandData: Decodable {
    let groups: [AgyGroup]?
}

private struct AgyGroup: Decodable {
    let name: String?
    let buckets: [AgyBucket]?
}

private struct AgyBucket: Decodable {
    let id: String?
    let window: String?
    let remaining_fraction: Double?
    let reset_time: String?
}

private struct CodexAuthFile: Decodable {
    let tokens: CodexAuthTokens?
}

private struct CodexAuthTokens: Decodable {
    let access_token: String?
    let account_id: String?
}

private struct CodexWhamUsageResponse: Decodable {
    let rate_limit: CodexWhamRateLimit?
}

private struct CodexWhamRateLimit: Decodable {
    let primary_window: CodexWhamWindow?
    let secondary_window: CodexWhamWindow?
}

private struct CodexWhamWindow: Decodable {
    let used_percent: Double?
    let limit_window_seconds: Int?
    let reset_after_seconds: Int?
    let reset_at: Double?
}

// MARK: - Subprocess & Fetchers

private let sharedURLSession: URLSession = {
    let config = URLSessionConfiguration.ephemeral
    config.requestCachePolicy = .reloadIgnoringLocalCacheData
    config.urlCache = nil
    config.httpCookieStorage = nil
    config.httpShouldSetCookies = false
    config.timeoutIntervalForRequest = 10
    config.timeoutIntervalForResource = 12
    config.waitsForConnectivity = false
    config.httpMaximumConnectionsPerHost = 2
    return URLSession(configuration: config)
}()

private func emptyWorkingDirectoryURL() -> URL {
    let cachesDir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Caches/AIQuotaBar/empty", isDirectory: true)
    if !FileManager.default.fileExists(atPath: cachesDir.path) {
        try? FileManager.default.createDirectory(at: cachesDir, withIntermediateDirectories: true)
    }
    if FileManager.default.fileExists(atPath: cachesDir.path) {
        return cachesDir
    }
    return FileManager.default.temporaryDirectory
}

private func noBrowserBinDirectoryURL() -> URL {
    let dirURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Caches/AIQuotaBar/nobrowser", isDirectory: true)
    try? FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)

    let openShimURL = dirURL.appendingPathComponent("open")
    let shimContent = "#!/bin/sh\nexit 1\n"
    let existing = try? String(contentsOf: openShimURL, encoding: .utf8)
    if existing != shimContent {
        try? shimContent.write(to: openShimURL, atomically: true, encoding: .utf8)
    }
    try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: openShimURL.path)
    return dirURL
}

private struct ProcessOutput {
    let exitCode: Int32
    let stdout: String
    let stderr: String
    let timedOut: Bool
}

private func runSubprocess(executable: String, arguments: [String], timeoutSeconds: TimeInterval = 35) -> ProcessOutput {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    process.currentDirectoryURL = emptyWorkingDirectoryURL()
    process.standardInput = FileHandle.nullDevice

    var env = ProcessInfo.processInfo.environment
    let homePath = FileManager.default.homeDirectoryForCurrentUser.path
    let noBrowserDir = noBrowserBinDirectoryURL().path
    env["PATH"] = "\(noBrowserDir):\(homePath)/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    env["CI"] = "true"
    env["NO_BROWSER"] = "1"
    env["BROWSER"] = "false"
    env["AGY_CLI_DISABLE_AUTO_UPDATE"] = "true"
    env["NO_COLOR"] = "1"
    process.environment = env

    let stdoutPipe = Pipe()
    let stderrPipe = Pipe()
    process.standardOutput = stdoutPipe
    process.standardError = stderrPipe

    var stdoutData = Data()
    var stderrData = Data()
    let ioGroup = DispatchGroup()

    ioGroup.enter()
    DispatchQueue.global(qos: .utility).async {
        stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        ioGroup.leave()
    }

    ioGroup.enter()
    DispatchQueue.global(qos: .utility).async {
        stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
        ioGroup.leave()
    }

    let exitSemaphore = DispatchSemaphore(value: 0)
    process.terminationHandler = { _ in
        exitSemaphore.signal()
    }

    do {
        try process.run()
    } catch {
        return ProcessOutput(exitCode: -1, stdout: "", stderr: error.localizedDescription, timedOut: false)
    }

    let waitResult = exitSemaphore.wait(timeout: .now() + timeoutSeconds)
    var timedOut = false
    if waitResult == .timedOut {
        timedOut = true
        if process.isRunning {
            process.terminate()
            let termWait = exitSemaphore.wait(timeout: .now() + 2)
            if termWait == .timedOut && process.isRunning {
                Darwin.kill(process.processIdentifier, SIGKILL)
                _ = exitSemaphore.wait(timeout: .now() + 2)
            }
        }
    }

    let ioWait = ioGroup.wait(timeout: .now() + 2)
    let outStr = (ioWait == .success) ? (String(data: stdoutData, encoding: .utf8) ?? "") : ""
    let errStr = (ioWait == .success) ? (String(data: stderrData, encoding: .utf8) ?? "") : ""
    let exitCode: Int32 = process.isRunning ? -1 : process.terminationStatus
    return ProcessOutput(exitCode: exitCode, stdout: outStr, stderr: errStr, timedOut: timedOut)
}

private func codexBarCLIPath() -> String? {
    let siblingPath = URL(fileURLWithPath: CommandLine.arguments[0])
        .deletingLastPathComponent()
        .appendingPathComponent("CodexBarCLI").path
    let appSupportPath = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/AIQuotaBar/CodexBarCLI").path
    let candidates = [
        siblingPath,
        appSupportPath,
        "/opt/homebrew/bin/codexbar",
        "/usr/local/bin/codexbar",
        "/Applications/CodexBar.app/Contents/Helpers/CodexBarCLI"
    ]
    return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
}

private func agyCLIPath() -> String? {
    let homeAgyPath = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".local/bin/agy").path
    let candidates = [
        "/opt/homebrew/bin/agy",
        "/usr/local/bin/agy",
        homeAgyPath
    ]
    return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
}

private func extractJSONData(from raw: String) -> Data? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if let direct = trimmed.data(using: .utf8),
       (try? JSONSerialization.jsonObject(with: direct)) != nil {
        return direct
    }
    if let startIdx = trimmed.firstIndex(where: { $0 == "[" || $0 == "{" }) {
        let slice = String(trimmed[startIdx...])
        if let data = slice.data(using: .utf8) {
            return data
        }
    }
    return nil
}

private func clampRemainingPercent(fromUsed used: Double) -> Int {
    let remaining = (100.0 - used).rounded()
    return max(0, min(100, Int(remaining)))
}

private func clampRemainingPercent(fromFraction fraction: Double) -> Int {
    let pct = fraction <= 1.0 ? (fraction * 100.0) : fraction
    return max(0, min(100, Int(pct.rounded())))
}

private func parseWhamWindow(_ window: CodexWhamWindow?, now: Date) -> (remaining: Int?, resetsAt: Date?) {
    guard let window else { return (nil, nil) }
    let remaining = window.used_percent.map { clampRemainingPercent(fromUsed: $0) }
    let resetsAt = window.reset_at.map { Date(timeIntervalSince1970: $0) }
        ?? window.reset_after_seconds.map { now.addingTimeInterval(TimeInterval($0)) }
    return (remaining, resetsAt)
}

private func fetchCodexViaDirectAPI() -> QuotaResult? {
    let authURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".codex/auth.json")
    guard let authData = try? Data(contentsOf: authURL),
          let auth = try? JSONDecoder().decode(CodexAuthFile.self, from: authData),
          let accessToken = auth.tokens?.access_token?.trimmingCharacters(in: .whitespacesAndNewlines),
          !accessToken.isEmpty,
          let endpointURL = URL(string: "https://chatgpt.com/backend-api/wham/usage") else {
        return nil
    }

    var request = URLRequest(url: endpointURL)
    request.httpMethod = "GET"
    request.timeoutInterval = 10
    request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
    if let accountId = auth.tokens?.account_id?.trimmingCharacters(in: .whitespacesAndNewlines),
       !accountId.isEmpty {
        request.setValue(accountId, forHTTPHeaderField: "ChatGPT-Account-Id")
    }
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    request.setValue("AIQuotaBar/1.0", forHTTPHeaderField: "User-Agent")

    let semaphore = DispatchSemaphore(value: 0)
    var responseData: Data?
    var statusCode: Int?

    let task = sharedURLSession.dataTask(with: request) { data, response, error in
        if error == nil, let http = response as? HTTPURLResponse {
            statusCode = http.statusCode
            responseData = data
        }
        semaphore.signal()
    }
    task.resume()

    if semaphore.wait(timeout: .now() + 12) == .timedOut {
        task.cancel()
        return nil
    }

    guard statusCode == 200,
          let data = responseData,
          let payload = try? JSONDecoder().decode(CodexWhamUsageResponse.self, from: data),
          let rateLimit = payload.rate_limit else {
        return nil
    }

    let now = Date()
    let primaryWindow = rateLimit.primary_window
    let secondaryWindow = rateLimit.secondary_window

    let fiveHourParsed: (remaining: Int?, resetsAt: Date?)
    let weeklyParsed: (remaining: Int?, resetsAt: Date?)

    if secondaryWindow == nil,
       let primary = primaryWindow,
       (primary.limit_window_seconds ?? 0) > 86_400 {
        fiveHourParsed = (nil, nil)
        weeklyParsed = parseWhamWindow(primary, now: now)
    } else {
        fiveHourParsed = parseWhamWindow(primaryWindow, now: now)
        weeklyParsed = parseWhamWindow(secondaryWindow, now: now)
    }

    let result = QuotaResult(
        fiveHourRemaining: fiveHourParsed.remaining,
        weeklyRemaining: weeklyParsed.remaining,
        fiveHourResetsAt: fiveHourParsed.resetsAt,
        weeklyResetsAt: weeklyParsed.resetsAt,
        needsAuth: false,
        source: "direct-oauth"
    )
    return result.hasAnyValue ? result : nil
}

private func fetchCodexViaCodexBar() -> QuotaResult {
    guard let cliPath = codexBarCLIPath() else {
        return QuotaResult(fiveHourRemaining: nil, weeklyRemaining: nil, needsAuth: false)
    }

    let result = runSubprocess(
        executable: cliPath,
        arguments: ["usage", "--provider", "codex", "--source", "oauth", "--no-credits", "--json"],
        timeoutSeconds: 35
    )
    guard !result.timedOut, let jsonData = extractJSONData(from: result.stdout) else {
        return QuotaResult(fiveHourRemaining: nil, weeklyRemaining: nil, needsAuth: false)
    }

    guard let entries = try? JSONDecoder().decode([CodexBarEntry].self, from: jsonData),
          let codex = entries.first(where: { $0.provider == "codex" }) ?? entries.first,
          let usage = codex.usage else {
        return QuotaResult(fiveHourRemaining: nil, weeklyRemaining: nil, needsAuth: false)
    }

    let fiveHour = usage.primary?.usedPercent.map { clampRemainingPercent(fromUsed: $0) }
    let weekly = usage.secondary?.usedPercent.map { clampRemainingPercent(fromUsed: $0) }
    let fiveHourResetsAt = parseISO8601Date(usage.primary?.resetsAt)
    let weeklyResetsAt = parseISO8601Date(usage.secondary?.resetsAt)
    return QuotaResult(
        fiveHourRemaining: fiveHour,
        weeklyRemaining: weekly,
        fiveHourResetsAt: fiveHourResetsAt,
        weeklyResetsAt: weeklyResetsAt,
        needsAuth: false,
        source: "codexbar"
    )
}

private func fetchCodexQuota() -> QuotaResult {
    if let direct = fetchCodexViaDirectAPI() {
        return direct
    }
    return fetchCodexViaCodexBar()
}

private func containsAuthPrompt(_ text: String) -> Bool {
    let lower = text.lowercased()
    return lower.contains("authentication required")
        || lower.contains("not logged in")
        || lower.contains("interactive oauth")
        || lower.contains("sign in")
        || lower.contains("signed out")
        || lower.contains("login")
        || lower.contains("authenticate")
        || lower.contains("oauth")
        || lower.contains("unauthenticated")
}

private func fetchAntigravityViaAgy() -> QuotaResult? {
    guard let agyPath = agyCLIPath() else {
        return nil
    }

    let result = runSubprocess(
        executable: agyPath,
        arguments: ["-p", "/usage", "--output-format", "json"],
        timeoutSeconds: 35
    )
    if result.timedOut {
        return nil
    }

    if let jsonData = extractJSONData(from: result.stdout),
       let payload = try? JSONDecoder().decode(AgyUsageResponse.self, from: jsonData),
       let groups = payload.command?.data?.groups,
       !groups.isEmpty {
        let geminiGroup = groups.first(where: { ($0.name ?? "").localizedCaseInsensitiveContains("gemini") }) ?? groups[0]
        let buckets = geminiGroup.buckets ?? []

        let fiveHourBucket = buckets.first(where: {
            $0.id == "gemini-5h" || $0.window == "5h"
        })
        let weeklyBucket = buckets.first(where: {
            $0.id == "gemini-weekly" || $0.window == "weekly"
        })

        let fiveHour = fiveHourBucket?.remaining_fraction.map { clampRemainingPercent(fromFraction: $0) }
        let weekly = weeklyBucket?.remaining_fraction.map { clampRemainingPercent(fromFraction: $0) }
        let fiveHourResetsAt = parseISO8601Date(fiveHourBucket?.reset_time)
        let weeklyResetsAt = parseISO8601Date(weeklyBucket?.reset_time)

        if fiveHour != nil || weekly != nil {
            return QuotaResult(
                fiveHourRemaining: fiveHour,
                weeklyRemaining: weekly,
                fiveHourResetsAt: fiveHourResetsAt,
                weeklyResetsAt: weeklyResetsAt,
                needsAuth: false,
                source: "agy"
            )
        }
    }

    let combined = result.stdout + "\n" + result.stderr
    if containsAuthPrompt(combined) {
        return QuotaResult(fiveHourRemaining: nil, weeklyRemaining: nil, needsAuth: true, source: "agy")
    }
    return nil
}

private func fetchAntigravityViaCodexBar() -> QuotaResult? {
    guard let cliPath = codexBarCLIPath() else {
        return nil
    }

    let result = runSubprocess(
        executable: cliPath,
        arguments: ["usage", "--provider", "antigravity", "--source", "auto", "--json"],
        timeoutSeconds: 35
    )
    guard !result.timedOut, let jsonData = extractJSONData(from: result.stdout) else {
        return nil
    }

    guard let entries = try? JSONDecoder().decode([CodexBarEntry].self, from: jsonData),
          let entry = entries.first(where: { $0.provider == "antigravity" }) ?? entries.first else {
        return nil
    }

    if entry.source == "offline" || entry.error != nil {
        let msg = entry.error?.message ?? ""
        return QuotaResult(fiveHourRemaining: nil, weeklyRemaining: nil, needsAuth: containsAuthPrompt(msg), source: "codexbar")
    }

    guard let extras = entry.usage?.extraRateWindows else {
        return nil
    }

    let fiveHourWin = extras.first(where: { $0.id == "antigravity-quota-summary-gemini-5h" })?.window
    let weeklyWin = extras.first(where: { $0.id == "antigravity-quota-summary-gemini-weekly" })?.window

    let fiveHour = fiveHourWin?.usedPercent.map { clampRemainingPercent(fromUsed: $0) }
    let weekly = weeklyWin?.usedPercent.map { clampRemainingPercent(fromUsed: $0) }
    let fiveHourResetsAt = parseISO8601Date(fiveHourWin?.resetsAt)
    let weeklyResetsAt = parseISO8601Date(weeklyWin?.resetsAt)

    if fiveHour != nil || weekly != nil {
        return QuotaResult(
            fiveHourRemaining: fiveHour,
            weeklyRemaining: weekly,
            fiveHourResetsAt: fiveHourResetsAt,
            weeklyResetsAt: weeklyResetsAt,
            needsAuth: false,
            source: "codexbar"
        )
    }
    return nil
}

private func fetchAntigravityQuota() -> QuotaResult {
    if let agyResult = fetchAntigravityViaAgy() {
        if agyResult.hasAnyValue || agyResult.needsAuth {
            return agyResult
        }
        if let fallback = fetchAntigravityViaCodexBar(), fallback.hasAnyValue {
            return fallback
        }
        return agyResult
    }
    return fetchAntigravityViaCodexBar()
        ?? QuotaResult(fiveHourRemaining: nil, weeklyRemaining: nil, needsAuth: false)
}

// MARK: - Menu Bar App Delegate

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private enum Provider {
        case codex
        case antigravity
    }

    private var codexItem: NSStatusItem!
    private var antigravityItem: NSStatusItem!
    private var statusMenu: NSMenu!
    private var loginAntigravityMenuItem: NSMenuItem?
    private var refreshTimer: Timer?
    private var countdownTimer: Timer?
    private var wakeRefreshTimer: Timer?

    private let codexQueue = DispatchQueue(label: "com.epikaigle.aiquotabar.codex", qos: .utility)
    private let antigravityQueue = DispatchQueue(label: "com.epikaigle.aiquotabar.antigravity", qos: .utility)
    private var isRefreshingCodex = false
    private var isRefreshingAntigravity = false
    private var codexRetryTimer: Timer?
    private var antigravityRetryTimer: Timer?
    private var codexFastRetriesRemaining = 6
    private var antigravityFastRetriesRemaining = 6
    private var activeMenuProvider: Provider?
    private var antigravityNeedsAuth = false

    private var lastValidCodex: QuotaResult?
    private var lastValidAntigravity: QuotaResult?
    private var displayedCodex: QuotaResult?
    private var displayedAntigravity: QuotaResult?
    private var codexFailures = 0
    private var antigravityFailures = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItems()
        refreshAll(resetFastRetries: true)

        refreshTimer = Timer.scheduledTimer(withTimeInterval: 180, repeats: true) { [weak self] _ in
            self?.refreshAll(resetFastRetries: true)
        }

        countdownTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.updateDisplayedCountdownTitles()
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self

        let refreshItem = NSMenuItem(title: L10n.refresh, action: #selector(handleRefreshClick), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        let loginItem = NSMenuItem(
            title: L10n.connectAntigravity,
            action: #selector(handleConnectAntigravity),
            keyEquivalent: ""
        )
        loginItem.target = self
        loginItem.isHidden = true
        loginAntigravityMenuItem = loginItem
        menu.addItem(loginItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: L10n.quit, action: #selector(handleQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        return menu
    }

    private func setupStatusItems() {
        statusMenu = makeMenu()
        antigravityItem = makeStatusItem(svgPath: antigravitySVGPath, initialTitle: " …")
        codexItem = makeStatusItem(svgPath: codexSVGPath, initialTitle: " …")
    }

    private func makeStatusItem(svgPath: String, initialTitle: String) -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = item.button {
            button.image = renderVectorTemplateIcon(svgPath: svgPath)
            button.imagePosition = .imageLeading
            button.target = self
            button.action = #selector(handleStatusItemClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = L10n.tooltip
            applyTitle(initialTitle, to: button)
        }
        return item
    }

    private func applyTitle(_ text: String, to button: NSStatusBarButton?) {
        guard let button else { return }
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        ]
        button.attributedTitle = NSAttributedString(string: text, attributes: attrs)
    }

    private func updateDisplayedCountdownTitles() {
        let now = Date()
        if let codex = displayedCodex {
            applyTitle(codex.formattedTitle(now: now), to: codexItem.button)
        }
        if let agy = displayedAntigravity {
            applyTitle(agy.formattedTitle(now: now), to: antigravityItem.button)
        }
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        let provider: Provider = (sender === codexItem.button) ? .codex : .antigravity
        let event = NSApp.currentEvent
        let isRightClick = event?.type == .rightMouseUp
            || (event?.type == .leftMouseUp && event?.modifierFlags.contains(.control) == true)

        if isRightClick {
            activeMenuProvider = provider
            loginAntigravityMenuItem?.isHidden = !(provider == .antigravity && antigravityNeedsAuth)
            let targetItem = (provider == .codex) ? codexItem : antigravityItem
            targetItem?.menu = statusMenu
            targetItem?.button?.performClick(nil)
            targetItem?.menu = nil
        } else {
            refresh(provider: provider, resetFastRetries: true, showVisualFeedback: true)
        }
    }

    func menuDidClose(_ menu: NSMenu) {
        codexItem?.menu = nil
        antigravityItem?.menu = nil
    }

    @objc private func handleRefreshClick() {
        if let provider = activeMenuProvider {
            activeMenuProvider = nil
            refresh(provider: provider, resetFastRetries: true, showVisualFeedback: true)
        } else {
            refreshAll(resetFastRetries: true, showVisualFeedback: true)
        }
    }

    @objc private func handleWake() {
        wakeRefreshTimer?.invalidate()
        wakeRefreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: false) { [weak self] _ in
            self?.refreshAll(resetFastRetries: true)
        }
    }

    @objc private func handleConnectAntigravity() {
        let agyCmd = agyCLIPath() ?? "agy"
        let escapedCmd = agyCmd
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        tell application "Terminal"
            activate
            do script "\(escapedCmd)"
        end tell
        """
        if let appleScript = NSAppleScript(source: script) {
            var err: NSDictionary?
            appleScript.executeAndReturnError(&err)
        }
    }

    @objc private func handleQuit() {
        NSApp.terminate(nil)
    }

    private func runOnMain(_ block: @escaping () -> Void) {
        if Thread.isMainThread {
            block()
        } else {
            DispatchQueue.main.async(execute: block)
        }
    }

    private func refreshAll(resetFastRetries: Bool, showVisualFeedback: Bool = false) {
        refreshCodex(resetFastRetries: resetFastRetries, showVisualFeedback: showVisualFeedback)
        refreshAntigravity(resetFastRetries: resetFastRetries, showVisualFeedback: showVisualFeedback)
    }

    private func refresh(provider: Provider, resetFastRetries: Bool, showVisualFeedback: Bool = false) {
        switch provider {
        case .codex:
            refreshCodex(resetFastRetries: resetFastRetries, showVisualFeedback: showVisualFeedback)
        case .antigravity:
            refreshAntigravity(resetFastRetries: resetFastRetries, showVisualFeedback: showVisualFeedback)
        }
    }

    private func scheduleCodexRetryIfNeeded(hasData: Bool) {
        codexRetryTimer?.invalidate()
        codexRetryTimer = nil

        guard !hasData, codexFastRetriesRemaining > 0 else { return }
        codexFastRetriesRemaining -= 1
        codexRetryTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: false) { [weak self] _ in
            self?.refreshCodex(resetFastRetries: false)
        }
    }

    private func scheduleAntigravityRetryIfNeeded(hasData: Bool) {
        antigravityRetryTimer?.invalidate()
        antigravityRetryTimer = nil

        guard !hasData, antigravityFastRetriesRemaining > 0 else { return }
        antigravityFastRetriesRemaining -= 1
        antigravityRetryTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: false) { [weak self] _ in
            self?.refreshAntigravity(resetFastRetries: false)
        }
    }

    private func refreshCodex(resetFastRetries: Bool, showVisualFeedback: Bool = false) {
        runOnMain { [weak self] in
            guard let self else { return }
            if showVisualFeedback {
                self.codexItem.button?.appearsDisabled = true
            }
            guard !self.isRefreshingCodex else { return }
            self.isRefreshingCodex = true
            if resetFastRetries {
                self.codexFastRetriesRemaining = 6
            }

            self.codexQueue.async { [weak self] in
                guard let self else { return }
                let codexResult = fetchCodexQuota()

                DispatchQueue.main.async {
                    let now = Date()
                    self.isRefreshingCodex = false
                    self.codexItem.button?.appearsDisabled = false

                    if codexResult.hasAnyValue {
                        self.lastValidCodex = codexResult
                        self.codexFailures = 0
                        self.displayedCodex = codexResult
                        self.applyTitle(codexResult.formattedTitle(now: now), to: self.codexItem.button)
                    } else {
                        self.codexFailures += 1
                        if let cached = self.lastValidCodex, self.codexFailures < 3 {
                            self.displayedCodex = cached
                            self.applyTitle(cached.formattedTitle(now: now), to: self.codexItem.button)
                        } else {
                            self.displayedCodex = nil
                            self.applyTitle(codexResult.formattedTitle(now: now), to: self.codexItem.button)
                        }
                    }

                    self.scheduleCodexRetryIfNeeded(hasData: codexResult.hasAnyValue)
                }
            }
        }
    }

    private func refreshAntigravity(resetFastRetries: Bool, showVisualFeedback: Bool = false) {
        runOnMain { [weak self] in
            guard let self else { return }
            if showVisualFeedback {
                self.antigravityItem.button?.appearsDisabled = true
            }
            guard !self.isRefreshingAntigravity else { return }
            self.isRefreshingAntigravity = true
            if resetFastRetries {
                self.antigravityFastRetriesRemaining = 6
            }

            self.antigravityQueue.async { [weak self] in
                guard let self else { return }
                let agyResult = fetchAntigravityQuota()

                DispatchQueue.main.async {
                    let now = Date()
                    self.isRefreshingAntigravity = false
                    self.antigravityItem.button?.appearsDisabled = false

                    if agyResult.hasAnyValue {
                        self.lastValidAntigravity = agyResult
                        self.antigravityFailures = 0
                        self.antigravityNeedsAuth = false
                        self.displayedAntigravity = agyResult
                        self.applyTitle(agyResult.formattedTitle(now: now), to: self.antigravityItem.button)
                    } else {
                        self.antigravityFailures += 1
                        self.antigravityNeedsAuth = agyResult.needsAuth
                        if let cached = self.lastValidAntigravity,
                           self.antigravityFailures < (agyResult.needsAuth ? 2 : 3) {
                            self.displayedAntigravity = cached
                            self.applyTitle(cached.formattedTitle(now: now), to: self.antigravityItem.button)
                        } else {
                            self.displayedAntigravity = nil
                            self.applyTitle(agyResult.formattedTitle(now: now), to: self.antigravityItem.button)
                        }
                    }

                    self.loginAntigravityMenuItem?.isHidden = !self.antigravityNeedsAuth
                    self.scheduleAntigravityRetryIfNeeded(hasData: agyResult.hasAnyValue)
                }
            }
        }
    }
}

// MARK: - Entry Point

if let dumpIdx = CommandLine.arguments.firstIndex(of: "--dump-icons"),
   dumpIdx + 1 < CommandLine.arguments.count {
    let dirURL = URL(fileURLWithPath: CommandLine.arguments[dumpIdx + 1], isDirectory: true)
    try? FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
    try? dumpIconPreview(svgPath: codexSVGPath, to: dirURL.appendingPathComponent("codex_preview.png"))
    try? dumpIconPreview(svgPath: antigravitySVGPath, to: dirURL.appendingPathComponent("antigravity_preview.png"))
    print("Dumped icon previews to \(dirURL.path)")
    exit(0)
}

if CommandLine.arguments.contains("--test-fetch") {
    let group = DispatchGroup()
    var codexResult = QuotaResult(fiveHourRemaining: nil, weeklyRemaining: nil, needsAuth: false)
    var agyResult = QuotaResult(fiveHourRemaining: nil, weeklyRemaining: nil, needsAuth: false)
    var codexDuration: CFAbsoluteTime = 0
    var agyDuration: CFAbsoluteTime = 0

    group.enter()
    DispatchQueue.global(qos: .userInitiated).async {
        let start = CFAbsoluteTimeGetCurrent()
        codexResult = fetchCodexQuota()
        codexDuration = CFAbsoluteTimeGetCurrent() - start
        group.leave()
    }
    group.enter()
    DispatchQueue.global(qos: .userInitiated).async {
        let start = CFAbsoluteTimeGetCurrent()
        agyResult = fetchAntigravityQuota()
        agyDuration = CFAbsoluteTimeGetCurrent() - start
        group.leave()
    }
    group.wait()

    let now = Date()
    let iso = ISO8601DateFormatter()
    let codexSrc = codexResult.source ?? "none"
    let agySrc = agyResult.source ?? "none"
    print(String(format: "Codex [%@, %.2fs]: 5h=%@%% (reset=%@) 7d=%@%% (reset=%@) title=\"%@\"",
                 codexSrc,
                 codexDuration,
                 codexResult.fiveHourRemaining.map(String.init) ?? "nil",
                 codexResult.fiveHourResetsAt.map { iso.string(from: $0) } ?? "nil",
                 codexResult.weeklyRemaining.map(String.init) ?? "nil",
                 codexResult.weeklyResetsAt.map { iso.string(from: $0) } ?? "nil",
                 codexResult.formattedTitle(now: now)))
    print(String(format: "Antigravity (Gemini) [%@, %.2fs]: 5h=%@%% (reset=%@) 7d=%@%% (reset=%@) needsAuth=%@ title=\"%@\"",
                 agySrc,
                 agyDuration,
                 agyResult.fiveHourRemaining.map(String.init) ?? "nil",
                 agyResult.fiveHourResetsAt.map { iso.string(from: $0) } ?? "nil",
                 agyResult.weeklyRemaining.map(String.init) ?? "nil",
                 agyResult.weeklyResetsAt.map { iso.string(from: $0) } ?? "nil",
                 agyResult.needsAuth ? "true" : "false",
                 agyResult.formattedTitle(now: now)))
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
