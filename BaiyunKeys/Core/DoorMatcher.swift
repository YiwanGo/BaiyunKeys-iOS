import Foundation

/// 判断一条蓝牙广播是否匹配某套门禁。纯函数，不依赖 CoreBluetooth，
/// 供开锁流程（UnlockService）和「附近设备」页（BluetoothScanSheet）共用，避免两处逻辑漂移。
enum DoorMatcher {
    /// - Parameters:
    ///   - name: 广播名（peripheral.name 或 localName），大小写不敏感。
    ///   - manufacturerHex: 广播里 manufacturer data 的十六进制串，没有则传 nil。
    ///   - door: 门禁配置。
    /// - Returns: 这条广播是否属于该门禁。
    static func matches(name: String, manufacturerHex: String?, door: DoorConfig) -> Bool {
        let wanted = door.bluetoothName.uppercased()
        if !wanted.isEmpty, name.uppercased() == wanted { return true }

        guard let adv = manufacturerHex.map({ Hex.normalize($0) }), !adv.isEmpty else { return false }
        let macHex = door.mac.uppercased().filter { $0.isHexDigit }
        if !macHex.isEmpty,
           adv.contains(macHex) || adv.contains(Hex.reversedPairs(macHex)) {
            return true
        }
        if !wanted.isEmpty, adv.contains(Hex.ascii(wanted)) { return true }
        return false
    }
}
