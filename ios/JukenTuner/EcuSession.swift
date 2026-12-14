import Foundation
import Combine

struct ConsoleLine: Identifiable {
    enum Kind {
        case sent
        case received
        case info
    }

    let id = UUID()
    let kind: Kind
    let text: String
}

struct MapData: Codable, Equatable {
    let specID: String
    let rows: [[Double]]
    let readAt: Date
}

struct BackupFile: Codable {
    let identity: String
    let createdAt: Date
    let maps: [MapData]
}

final class EcuSession: ObservableObject {
    let bridge = BLEBridge()

    @Published private(set) var console: [ConsoleLine] = []
    @Published private(set) var live: LiveFrame?
    @Published private(set) var isLive = false
    @Published private(set) var identity = ""
    @Published private(set) var maps: [String: MapData] = [:]
    @Published private(set) var readingSpec: MapSpec?
    @Published private(set) var readProgress = 0
    @Published private(set) var lastError: String?
    @Published private(set) var isLogging = false
    @Published private(set) var backupFiles: [URL] = []
    @Published private(set) var logFiles: [URL] = []

    private var pendingRows: [[Double]] = []
    private var pendingRow = 0
    private var readQueue: [MapSpec] = []
    private var saveBackupAfterQueue = false
    private var requestToken = 0
    private var retries = 0
    private var logHandle: FileHandle?
    private var logStart = Date()
    private var cancellables = Set<AnyCancellable>()

    private let rowTimeout: TimeInterval = 2.0
    private let maxRetries = 3

    private static let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private static let backupDirectory = documents.appendingPathComponent("Backups", isDirectory: true)
    private static let logDirectory = documents.appendingPathComponent("Logs", isDirectory: true)

    private static let fileStamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        return formatter
    }()

    init() {
        try? FileManager.default.createDirectory(at: Self.backupDirectory, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: Self.logDirectory, withIntermediateDirectories: true)

        bridge.onLine = { [weak self] line in
            self?.handle(line)
        }

        bridge.$ecuLinked
            .removeDuplicates()
            .sink { [weak self] linked in
                self?.ecuLinkChanged(linked)
            }
            .store(in: &cancellables)

        bridge.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        refreshFiles()
    }

    var canTalkToEcu: Bool {
        bridge.isReady && bridge.ecuLinked
    }

    var isBusy: Bool {
        readingSpec != nil
    }

    func requestIdentity() {
        send(EcuProtocol.identityCommand)
    }

    func startLive() {
        guard canTalkToEcu, !isBusy else { return }
        send(EcuProtocol.liveStartCommand)
        isLive = true
    }

    func stopLive() {
        if canTalkToEcu {
            send(EcuProtocol.liveStopCommand)
        }
        isLive = false
    }

    func readMaps(_ specs: [MapSpec], saveBackup: Bool) {
        guard canTalkToEcu, !isBusy, !specs.isEmpty else { return }
        lastError = nil
        readQueue = specs
        saveBackupAfterQueue = saveBackup
        if isLive {
            stopLive()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.startNextMap()
            }
        } else {
            startNextMap()
        }
    }

    func sendConsoleCommand(_ text: String) {
        let command = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !command.isEmpty else { return }
        guard EcuProtocol.isReadOnlyCommand(command) else {
            appendConsole(.info, "Diblokir: versi ini hanya mengizinkan perintah baca (16xx).")
            return
        }
        guard canTalkToEcu else {
            appendConsole(.info, "ECU belum terhubung.")
            return
        }
        send(command)
    }

    func clearConsole() {
        console.removeAll()
    }

    func startLogging() {
        guard !isLogging else { return }
        let url = Self.logDirectory.appendingPathComponent("live_\(Self.fileStamp.string(from: Date())).csv")
        guard FileManager.default.createFile(atPath: url.path, contents: Data((LiveFrame.csvHeader + "\n").utf8)),
              let handle = try? FileHandle(forWritingTo: url) else {
            lastError = "Gagal membuat file log."
            return
        }
        _ = try? handle.seekToEnd()
        logHandle = handle
        logStart = Date()
        isLogging = true
        refreshFiles()
    }

    func stopLogging() {
        try? logHandle?.close()
        logHandle = nil
        isLogging = false
        refreshFiles()
    }

    func saveCurrentMapsAsBackup() {
        let collected = EcuProtocol.allMaps.compactMap { maps[$0.id] }
        guard !collected.isEmpty else {
            lastError = "Belum ada map yang dibaca."
            return
        }
        let backup = BackupFile(identity: identity, createdAt: Date(), maps: collected)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let url = Self.backupDirectory.appendingPathComponent("backup_\(Self.fileStamp.string(from: Date())).json")
        do {
            try encoder.encode(backup).write(to: url, options: .atomic)
            appendConsole(.info, "Backup tersimpan: \(url.lastPathComponent)")
        } catch {
            lastError = "Gagal menyimpan backup: \(error.localizedDescription)"
        }
        refreshFiles()
    }

    func loadBackup(_ url: URL) {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: url),
              let backup = try? decoder.decode(BackupFile.self, from: data) else {
            lastError = "File backup tidak bisa dibaca."
            return
        }
        for map in backup.maps {
            maps[map.specID] = map
        }
        appendConsole(.info, "Backup dimuat untuk dilihat: \(url.lastPathComponent)")
    }

    func refreshFiles() {
        backupFiles = Self.listFiles(in: Self.backupDirectory)
        logFiles = Self.listFiles(in: Self.logDirectory)
    }

    func deleteFiles(_ urls: [URL]) {
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
        refreshFiles()
    }

    func csv(for spec: MapSpec, data: MapData) -> String {
        var lines = ["TPS%," + (0..<spec.cols).map { "C\($0)" }.joined(separator: ",")]
        for (index, row) in data.rows.enumerated() {
            lines.append(EcuProtocol.tpsLabel(row: index) + "," + row.map { spec.format($0) }.joined(separator: ","))
        }
        return lines.joined(separator: "\n")
    }

    private static func listFiles(in directory: URL) -> [URL] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return urls.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    private func send(_ command: String) {
        appendConsole(.sent, command)
        bridge.send(command)
    }

    private func appendConsole(_ kind: ConsoleLine.Kind, _ text: String) {
        console.append(ConsoleLine(kind: kind, text: text))
        if console.count > 400 {
            console.removeFirst(console.count - 300)
        }
    }

    private func ecuLinkChanged(_ linked: Bool) {
        if linked {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                guard let self, self.canTalkToEcu, !self.isBusy else { return }
                self.requestIdentity()
            }
        } else {
            isLive = false
            if readingSpec != nil {
                failRead("Koneksi ke ECU terputus saat membaca map.")
            }
        }
    }

    private func handle(_ line: String) {
        if let frame = EcuProtocol.parseLive(line) {
            live = frame
            writeLog(frame)
            return
        }

        appendConsole(.received, line)

        if line.hasPrefix(EcuProtocol.identityPrefix) {
            identity = String(line.dropFirst(EcuProtocol.identityPrefix.count)).trimmingCharacters(in: .whitespaces)
            return
        }

        if let spec = readingSpec, let values = EcuProtocol.parseMapRow(line, spec: spec) {
            receiveRow(values, spec: spec)
        }
    }

    private func startNextMap() {
        guard !readQueue.isEmpty else {
            readingSpec = nil
            if saveBackupAfterQueue {
                saveBackupAfterQueue = false
                saveCurrentMapsAsBackup()
            }
            return
        }
        let spec = readQueue.removeFirst()
        readingSpec = spec
        pendingRows = Array(repeating: [], count: spec.rows)
        pendingRow = 0
        readProgress = 0
        retries = 0
        requestCurrentRow()
    }

    private func requestCurrentRow() {
        guard let spec = readingSpec else { return }
        requestToken += 1
        let token = requestToken
        send(spec.readRowCommand(pendingRow))
        DispatchQueue.main.asyncAfter(deadline: .now() + rowTimeout) { [weak self] in
            self?.rowTimedOut(token)
        }
    }

    private func rowTimedOut(_ token: Int) {
        guard token == requestToken, readingSpec != nil else { return }
        if retries < maxRetries {
            retries += 1
            requestCurrentRow()
        } else {
            failRead("ECU tidak membalas baris \(pendingRow) setelah \(maxRetries) kali coba.")
        }
    }

    private func receiveRow(_ values: [Double], spec: MapSpec) {
        if values.count != spec.cols {
            appendConsole(.info, "Peringatan: baris \(pendingRow) berisi \(values.count) nilai, seharusnya \(spec.cols).")
        }
        pendingRows[pendingRow] = values
        pendingRow += 1
        readProgress = pendingRow
        retries = 0
        if pendingRow < spec.rows {
            requestCurrentRow()
        } else {
            requestToken += 1
            maps[spec.id] = MapData(specID: spec.id, rows: pendingRows, readAt: Date())
            startNextMap()
        }
    }

    private func failRead(_ message: String) {
        requestToken += 1
        readQueue.removeAll()
        saveBackupAfterQueue = false
        readingSpec = nil
        lastError = message
        appendConsole(.info, message)
    }

    private func writeLog(_ frame: LiveFrame) {
        guard isLogging, let handle = logHandle else { return }
        try? handle.write(contentsOf: Data((frame.csvRow(since: logStart) + "\n").utf8))
    }
}
