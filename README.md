# YModem

一個以 Swift 實作的 YModem 傳輸協定抽象層，提供 OTA（Over-The-Air）流程中需要的封包建構、CRC 驗證與狀態機管理，可直接在 iOS、macOS 或任何支援 Swift Package Manager 的平台上使用。

## 功能特色
- 封裝 YModem 協定的 SOH/STX/CRC 細節，專注於資料來源與傳輸介面。
- 內建 OTA 狀態機（`OTAStatus`、`OrderStatus`）協助管理韌體升級流程。
- 同時支援 128 bytes (`.soh`) 與 1K bytes (`.stx`) 封包模式。
- 以純 Swift 撰寫，沒有額外第三方依賴，方便整合至既有專案。

## 安裝 – Swift Package Manager
在 `Package.swift` 的 dependencies 中加入：

```swift
.package(url: "https://github.com/ChargeON-Corp/YModem.git", from: "1.0.0")
```

並在目標模組加入依賴：

```swift
.target(
    name: "YourApp",
    dependencies: [
        .product(name: "YModem", package: "YModem")
    ]
)
```

> 若尚未公開到 GitHub，請先將程式碼推送至遠端儲存庫，並建立 `1.0.0` 的 Git tag 供 SwiftPM 解析。

## 快速使用示例
```swift
import YModem

let modem = YModem(type: .stx)
let firmwareData = try Data(contentsOf: firmwareURL)

modem.performUpdate(
    status: .c,
    fileName: "firmware.bin",
    fileData: firmwareData
) { current, total, packet, message in
    if let packet {
        // 將 packet 傳送到您的硬體設備，例如透過藍牙/UART
        transport.write(packet)
    }
    logger.info("Progress: \(current)/\(total) - \(message)")
}
```

## 整合整體流程
1. **準備韌體資料**：取得要傳輸的檔案 `Data` 與檔名字串，通常來自本地檔案或後端下載暫存。
2. **建立並配置 `YModem`**：依據裝置支援的封包大小選擇 `.soh` (128 bytes) 或 `.stx` (1K) 作為 `YModem(type:)` 參數。
3. **驅動狀態機**：根據硬體傳回的指令（例如 C、ACK、NAK），呼叫 `performUpdate(status:fileName:fileData:complete:)`。`OrderStatus` 與硬體的通訊協定一一對應，可在接收到指定 byte 後轉換成 enum。
4. **送出封包**：在 `complete` closure 中取得 `packet` 後，透過你的傳輸層（BLE、UART、Wi-Fi 等）寫出資料。`current` 與 `total` 為目前封包索引與總數，可用於進度條或記錄。
5. **處理結束與錯誤**：當 `tips` 回傳 `Finish` 時代表流程完成；若收到 `.nak` 且 `packet == nil` 則可視為失敗。可搭配 `resetState()` 重新啟動流程。

> 若需要更精細的控制，例如更換 CRC、或是與裝置端同步 metadata，可修改 `YModem` 類別內的 `autoFirstPacket`、`autoPackets` 邏輯。

## 版本規劃
- 採用 [Semantic Versioning](https://semver.org/lang/zh-TW/)，標記為 `MAJOR.MINOR.PATCH`。
- 自 `1.0.0` 起發布，後續破壞性修改會提升主版號。

## 版本記錄
### 1.0.0 · 2026-04-09
- 初始公開版本，提供基本的 YModem 128/1K 封包處理與 OTA 狀態管理。
