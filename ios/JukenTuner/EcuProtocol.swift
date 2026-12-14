import Foundation

struct MapSpec: Identifiable, Hashable {
    let id: String
    let label: String
    let readOpcode: String
    let rows: Int
    let cols: Int
    let isDecimal: Bool

    var responsePrefix: String {
        "9" + String(readOpcode.dropFirst()) + ";"
    }

    func readRowCommand(_ row: Int) -> String {
        "\(readOpcode);\(EcuProtocol.mapCoreParam);\(row)"
    }

    func format(_ value: Double) -> String {
        isDecimal ? String(format: "%.2f", value) : String(Int(value.rounded()))
    }
}

struct LiveFrame: Equatable {
    var rpm: Int
    var tpsPercent: Int
    var batteryVolt: Double
    var engineOilTemp: Double
    var intakeTemp: Double
    var afr: Double
    var baseMap: Double
    var injectorTiming: Double
    var ignitionTiming: Double
    var fuelCorrection: Double
    var mapPercent: Int
    var core: String
    var timestamp: Date

    static let csvHeader = "time_s,rpm,tps,battery,eot,iat,afr,base,inj_timing,ign_timing,fuel,map_pct,core"

    func csvRow(since start: Date) -> String {
        let elapsed = String(format: "%.3f", timestamp.timeIntervalSince(start))
        return [
            elapsed,
            String(rpm),
            String(tpsPercent),
            String(batteryVolt),
            String(engineOilTemp),
            String(intakeTemp),
            String(afr),
            String(baseMap),
            String(injectorTiming),
            String(ignitionTiming),
            String(fuelCorrection),
            String(mapPercent),
            core
        ].joined(separator: ",")
    }
}

enum EcuProtocol {
    static let liveStartCommand = "160A"
    static let liveStopCommand = "160B"
    static let identityCommand = "1617"
    static let identityPrefix = "9616;"
    static let liveSyncToken = "A603"
    static let mapCoreParam = "2"

    static let tpsBreakpoints = [0, 2, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 80, 85, 90, 100]

    static let baseMap = MapSpec(id: "base", label: "Base Map", readOpcode: "1601", rows: 21, cols: 61, isDecimal: true)
    static let fuelMap = MapSpec(id: "fuel", label: "Fuel Map", readOpcode: "1602", rows: 21, cols: 61, isDecimal: false)
    static let injectorMap = MapSpec(id: "injector", label: "Injector Map", readOpcode: "1603", rows: 21, cols: 61, isDecimal: false)
    static let ignitionMap = MapSpec(id: "ignition", label: "Ignition Map", readOpcode: "1605", rows: 21, cols: 31, isDecimal: false)

    static let allMaps = [baseMap, fuelMap, injectorMap, ignitionMap]

    static func spec(id: String) -> MapSpec? {
        allMaps.first { $0.id == id }
    }

    static func tpsLabel(row: Int) -> String {
        row < tpsBreakpoints.count ? String(tpsBreakpoints[row]) : String(row)
    }

    static func isReadOnlyCommand(_ command: String) -> Bool {
        let opcode = command.split(separator: ";").first.map { String($0) } ?? ""
        return opcode.count == 4 && opcode.hasPrefix("16")
    }

    static func parseLive(_ line: String) -> LiveFrame? {
        let upper = line.uppercased()
        guard let range = upper.range(of: liveSyncToken + ";") else { return nil }
        let parts = upper[range.lowerBound...]
            .split(separator: ";", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count >= 13 else { return nil }

        func number(_ index: Int) -> Double { Double(parts[index]) ?? 0 }
        func integer(_ index: Int) -> Int { Int(parts[index]) ?? Int(number(index)) }

        let tpsRaw = integer(1)
        let tps: Int
        switch tpsRaw {
        case ..<1: tps = 0
        case 1: tps = 5
        case 2...19: tps = tpsRaw * 5 - 5
        default: tps = 100
        }

        let mapVolt = number(11) * 5.0 / 1023.0
        let mapPercent = min(100, max(0, Int(mapVoltToPercent(mapVolt))))

        return LiveFrame(
            rpm: integer(4),
            tpsPercent: tps,
            batteryVolt: number(2),
            engineOilTemp: number(5) / 10,
            intakeTemp: number(12) / 10,
            afr: number(7),
            baseMap: number(8),
            injectorTiming: number(9),
            ignitionTiming: number(10) / 10,
            fuelCorrection: number(6),
            mapPercent: mapPercent,
            core: parts[3],
            timestamp: Date()
        )
    }

    static func parseMapRow(_ line: String, spec: MapSpec) -> [Double]? {
        guard line.hasPrefix(spec.responsePrefix) else { return nil }
        return line.dropFirst(spec.responsePrefix.count)
            .split(separator: ";", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { Double($0) ?? 0 }
    }

    private static func mapVoltToPercent(_ volt: Double) -> Double {
        switch volt {
        case ..<0.3: return 100 * volt / 3
        case ..<0.6: return 100 * (volt - 0.3) / 3 + 10
        case ..<1.1: return 100 * (volt - 0.6) / 5 + 20
        case ..<1.7: return 100 * (volt - 1.1) / 6 + 30
        case ..<2.2: return 100 * (volt - 1.7) / 5 + 40
        case ..<2.7: return 100 * (volt - 2.2) / 5 + 50
        case ..<3.3: return 100 * (volt - 2.7) / 6 + 60
        case ..<3.8: return 100 * (volt - 3.3) / 5 + 70
        case ..<4.4: return 100 * (volt - 3.8) / 6 + 80
        case ..<4.9: return 100 * (volt - 4.4) / 5 + 90
        default: return 100
        }
    }
}
