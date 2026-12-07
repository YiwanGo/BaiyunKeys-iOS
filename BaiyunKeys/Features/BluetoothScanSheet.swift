import SwiftUI

/// 顶栏蓝牙按钮点开的弹窗：现场扫描周围广播，按 RSSI 从强到弱列出来，
/// 方便调试／对号入座「哪台设备信号最好」。不发起连接、也不干扰开锁流程。
struct BluetoothScanSheet: View {
    /// 蓝牙未初始化时的兜底状态文案（用 `UnlockService.bluetoothStatus` 传进来）。
    let fallbackStatus: String

    @Environment(\.dismiss) private var dismiss
    @Environment(AppStore.self) private var store
    @State private var scanner = BluetoothScanner()

    private var sorted: [BluetoothScanner.Discovery] {
        scanner.discoveries.sorted { $0.rssi > $1.rssi }
    }

    /// 返回这条广播能匹配到的门禁名称（可能多套，比如同名的不同门）。
    private func matchingDoorNames(for discovery: BluetoothScanner.Discovery) -> [String] {
        store.doors.filter { door in
            DoorMatcher.matches(name: discovery.name, manufacturerHex: discovery.manufacturerHex, door: door)
        }.map(\.displayName)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                statusRow

                if let issue = scanner.issue {
                    Text(issue)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.danger)
                        .padding(.vertical, 4)
                } else if sorted.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(sorted) { d in
                                row(d)
                            }
                        }
                    }
                    // 列表撑满剩余高度，说明文字贴在列表下方、不被底部留白隔开
                    .frame(maxHeight: .infinity)
                    VStack(spacing: 2) {
                        Text("RSSI 越接近 0 越近；小于 -80 dBm 就比较远。")
                        Text("带勾的是能匹配你已配置门禁的设备。")
                    }
                    .frame(maxWidth: .infinity)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                }

            }
            // VStack 撑满 sheet 高度，内部 ScrollView 的 maxHeight:.infinity 才有参照，
            // 才能把说明文字压到底部；否则 VStack 按内容高度，底部留白。
            .frame(maxHeight: .infinity)
            .padding(20)
            .navigationTitle("蓝牙扫描")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .onAppear { scanner.start() }
        .onDisappear { scanner.stop() }
    }

    @ViewBuilder
    private var statusRow: some View {
        HStack(spacing: 8) {
            Image(systemName: scanner.isScanning ? "dot.radiowaves.left.and.right" : "wave.3.right")
                .foregroundStyle(scanner.isScanning ? Theme.brand : Theme.textSecondary)
            Text(scanner.isScanning ? "扫描中…共 \(scanner.discoveries.count) 台" : fallbackStatus)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            ProgressView()
            Text("尚未扫描到设备，靠近门锁再看看。")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
    }

    private func row(_ d: BluetoothScanner.Discovery) -> some View {
        let matches = matchingDoorNames(for: d)
        return HStack(spacing: 12) {
            signalIcon(rssi: d.rssi)
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(d.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    if !matches.isEmpty {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.brand)
                    }
                }
                Text(d.id.uuidString)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Theme.textTertiary)
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !matches.isEmpty {
                    Text("可匹配：\(matches.joined(separator: "、"))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.brand)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 8)

            Text("\(d.rssi) dBm")
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(rssiColor(d.rssi))
        }
        .padding(12)
        .background(Theme.surfaceAlt, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    /// 4 格信号：>= -55 → 4 格；-70..-55 → 3 格；-85..-70 → 2 格；否则 1 格。
    private func signalIcon(rssi: Int) -> some View {
        let level: Int
        if rssi >= -55 {
            level = 4
        } else if rssi >= -70 {
            level = 3
        } else if rssi >= -85 {
            level = 2
        } else {
            level = 1
        }
        return HStack(alignment: .bottom, spacing: 2) {
            ForEach(1...4, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(i <= level ? rssiColor(rssi) : Theme.textTertiary.opacity(0.3))
                    .frame(width: 4, height: CGFloat(4 + i * 3))
            }
        }
    }

    private func rssiColor(_ rssi: Int) -> Color {
        if rssi >= -55 { return Theme.brand }
        if rssi >= -75 { return Theme.info }
        if rssi >= -90 { return Theme.warn }
        return Theme.danger
    }
}
