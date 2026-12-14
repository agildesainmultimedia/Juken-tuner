import Foundation
import CoreBluetooth

enum BridgeState: Equatable {
    case unavailable(String)
    case idle
    case scanning
    case connecting
    case connected
}

struct DiscoveredBridge: Identifiable, Equatable {
    let id: UUID
    let name: String
    var rssi: Int
}

final class BLEBridge: NSObject, ObservableObject {
    static let serviceUUID = CBUUID(string: "6E400001-B5A3-F393-E0A9-E50E24DCCA9E")
    static let rxUUID = CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E")
    static let txUUID = CBUUID(string: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E")
    static let statusUUID = CBUUID(string: "6E400004-B5A3-F393-E0A9-E50E24DCCA9E")

    @Published private(set) var state: BridgeState = .idle
    @Published private(set) var discovered: [DiscoveredBridge] = []
    @Published private(set) var ecuLinked = false
    @Published private(set) var connectedName = ""

    var onLine: ((String) -> Void)?

    private var central: CBCentralManager!
    private var known: [UUID: CBPeripheral] = [:]
    private var peripheral: CBPeripheral?
    private var rxCharacteristic: CBCharacteristic?
    private var incoming = Data()
    private var outgoing: [Data] = []
    private var writeInFlight = false
    private var userDisconnected = false
    private let lastBridgeKey = "juken.lastBridge"

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    var isReady: Bool {
        state == .connected && rxCharacteristic != nil
    }

    func startScan() {
        guard central.state == .poweredOn else { return }
        discovered = []
        state = .scanning
        central.scanForPeripherals(withServices: [Self.serviceUUID], options: nil)
    }

    func stopScan() {
        central.stopScan()
        if state == .scanning {
            state = .idle
        }
    }

    func connect(_ id: UUID) {
        guard let target = known[id] ?? central.retrievePeripherals(withIdentifiers: [id]).first else { return }
        central.stopScan()
        known[id] = target
        userDisconnected = false
        peripheral = target
        target.delegate = self
        state = .connecting
        central.connect(target, options: nil)
    }

    func disconnect() {
        userDisconnected = true
        UserDefaults.standard.removeObject(forKey: lastBridgeKey)
        if let current = peripheral {
            central.cancelPeripheralConnection(current)
        } else {
            state = .idle
        }
    }

    func send(_ command: String) {
        guard let current = peripheral, rxCharacteristic != nil else { return }
        let payload = Data((command + "\r\n").utf8)
        let size = max(20, current.maximumWriteValueLength(for: .withoutResponse))
        var offset = 0
        while offset < payload.count {
            let end = min(offset + size, payload.count)
            outgoing.append(payload.subdata(in: offset..<end))
            offset = end
        }
        pumpWrites()
    }

    private func pumpWrites() {
        guard !writeInFlight, !outgoing.isEmpty, let current = peripheral, let rx = rxCharacteristic else { return }
        writeInFlight = true
        current.writeValue(outgoing.removeFirst(), for: rx, type: .withResponse)
    }

    private func reconnectLast() {
        guard let stored = UserDefaults.standard.string(forKey: lastBridgeKey),
              let id = UUID(uuidString: stored) else { return }
        connect(id)
    }

    private func resetLink() {
        peripheral = nil
        rxCharacteristic = nil
        incoming.removeAll()
        outgoing.removeAll()
        writeInFlight = false
        ecuLinked = false
        connectedName = ""
    }

    private func consume(_ data: Data) {
        incoming.append(data)
        while let newline = incoming.firstIndex(of: 0x0A) {
            let lineData = incoming.subdata(in: incoming.startIndex..<newline)
            incoming.removeSubrange(incoming.startIndex...newline)
            let line = String(decoding: lineData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            if !line.isEmpty {
                onLine?(line)
            }
        }
        if incoming.count > 8192 {
            incoming.removeAll()
        }
    }
}

extension BLEBridge: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            state = .idle
            reconnectLast()
        case .poweredOff:
            resetLink()
            state = .unavailable("Bluetooth iPhone mati")
        case .unauthorized:
            resetLink()
            state = .unavailable("Izin Bluetooth belum diberikan")
        case .unsupported:
            state = .unavailable("Bluetooth LE tidak didukung")
        default:
            state = .unavailable("Bluetooth belum siap")
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        known[peripheral.identifier] = peripheral
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? "Bridge"
        if let index = discovered.firstIndex(where: { $0.id == peripheral.identifier }) {
            discovered[index].rssi = RSSI.intValue
        } else {
            discovered.append(DiscoveredBridge(id: peripheral.identifier, name: name, rssi: RSSI.intValue))
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connectedName = peripheral.name ?? "Bridge"
        UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: lastBridgeKey)
        peripheral.discoverServices([Self.serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        resetLink()
        state = .idle
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        resetLink()
        state = .idle
        if !userDisconnected {
            connect(peripheral.identifier)
        }
    }
}

extension BLEBridge: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = peripheral.services?.first(where: { $0.uuid == Self.serviceUUID }) else {
            central.cancelPeripheralConnection(peripheral)
            return
        }
        peripheral.discoverCharacteristics([Self.rxUUID, Self.txUUID, Self.statusUUID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == Self.rxUUID {
                rxCharacteristic = characteristic
            } else if characteristic.uuid == Self.txUUID {
                peripheral.setNotifyValue(true, for: characteristic)
            } else if characteristic.uuid == Self.statusUUID {
                peripheral.setNotifyValue(true, for: characteristic)
                peripheral.readValue(for: characteristic)
            }
        }
        state = .connected
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let value = characteristic.value else { return }
        if characteristic.uuid == Self.txUUID {
            consume(value)
        } else if characteristic.uuid == Self.statusUUID {
            ecuLinked = value.first == UInt8(ascii: "1")
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        writeInFlight = false
        if error != nil {
            outgoing.removeAll()
        }
        pumpWrites()
    }
}
