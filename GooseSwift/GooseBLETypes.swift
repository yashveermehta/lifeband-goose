import CoreBluetooth
import Foundation
import OSLog

enum GooseLogLevel: String {
  case debug
  case info
  case warn
  case error
}

struct GooseDiscoveredDevice: Identifiable, Equatable {
  let id: UUID
  let name: String
  let rssi: Int
}

struct GooseMessage: Identifiable {
  let id = UUID()
  let timestamp: Date
  let level: GooseLogLevel
  let source: String
  let title: String
  let body: String
}

struct GooseNotificationEvent {
  let deviceID: UUID
  let serviceUUID: String
  let characteristicUUID: String
  let value: Data
  let capturedAt: Date

  var rustDeviceType: String {
    characteristicUUID.lowercased().hasPrefix("610800") ? "GEN4" : "GOOSE"
  }
}

struct GooseBLENotificationContext {
  let activeDeviceName: String
  let connectionState: String
}

struct GooseCommandWriteEvent {
  let deviceID: UUID
  let serviceUUID: String
  let characteristicUUID: String
  let commandName: String
  let commandNumber: UInt8?
  let sequence: UInt8?
  let payload: Data
  let frame: Data
  let writeType: String
  let source: String
  let capturedAt: Date
}

enum GooseSyncToastPhase: String {
  case syncing
  case synced
  case failed
}

struct GooseSyncToast: Identifiable, Equatable {
  let id = UUID()
  let phase: GooseSyncToastPhase
  let title: String
  let detail: String
}

struct GooseHistoricalSyncProgress {
  let status: String
  let detail: String
  let packetCount: Int
  let isTerminal: Bool
  let failed: Bool
  let capturedAt: Date
}

struct GooseHistoricalRangeTelemetry {
  let capturedAt: Date
  let status: String
  let commandSequence: UInt8
  let resultCode: UInt8
  let resultName: String
  let payloadHex: String
  let bodyHex: String
  let revisionOrStatus: UInt8?
  let wordsFromOffset1: [UInt32]
  let pageCurrent: UInt32?
  let pageOldest: UInt32?
  let pageEnd: UInt32?
  let pagesBehind: Int64?
  let pendingResponseCount: Int
  let retryCount: Int
  let notes: String
}

struct GooseSyncFailure: Identifiable, Equatable {
  let id = UUID()
  let title: String
  let message: String
  let occurredAt: Date
}

struct GooseDebugCommandDefinition: Identifiable, Equatable {
  let id: String
  let title: String
  let commandNumber: UInt8
  let family: String
  let risk: String
  let detail: String
  let defaultPayloadHex: String?
  let requiresPayloadHex: Bool
  let payloadHint: String

  var canSendFromButton: Bool {
    defaultPayloadHex != nil || !requiresPayloadHex
  }

  var remoteURLExample: String {
    if requiresPayloadHex {
      return "gooseswift://debug-command/\(id)?payload=<hex>"
    }
    return "gooseswift://debug-command/\(id)"
  }
}

struct GooseDebugCommandResponse: Identifiable, Equatable {
  let id: UUID
  let commandID: String
  let title: String
  let commandNumber: UInt8
  let sequence: UInt8
  let requestedAt: Date
  let completedAt: Date?
  let status: String
  let result: String
  let requestPayloadHex: String
  let requestFrameHex: String
  let responsePayloadHex: String
  let responseBodyHex: String
  let source: String

  var summary: String {
    let time = completedAt ?? requestedAt
    let body = responseBodyHex.isEmpty ? "no body" : "body \(responseBodyHex)"
    return "\(status) | \(result) | seq \(sequence) | \(body) | \(time.formatted(date: .omitted, time: .standard))"
  }
}


/// Clean-room implementation of the HealthWear / Yucheng (ycbtsdk) Life Band BLE wire protocol.
enum LifeBandProtocol {
  static let serviceUUID = "be940000-7333-be46-b7ae-689e71722bd5"
  static let commandUUID = "be940001-7333-be46-b7ae-689e71722bd5"
  static let secondaryWriteUUID = "be940002-7333-be46-b7ae-689e71722bd5"
  static let streamUUID = "be940003-7333-be46-b7ae-689e71722bd5"

  static let settingGroup: UInt8 = 0x01
  static let settingTimeCmd: UInt8 = 0x00
  static let settingAlarmCmd: UInt8 = 0x01
  static let settingGoalCmd: UInt8 = 0x02
  static let settingSedentaryCmd: UInt8 = 0x05
  static let settingAntiLoseCmd: UInt8 = 0x06
  static let settingHeartAlarmCmd: UInt8 = 0x0B
  static let settingHeartMonitorCmd: UInt8 = 0x0C
  static let settingNotDisturbCmd: UInt8 = 0x0F
  static let settingTempAlarmCmd: UInt8 = 0x1F
  static let settingBraceletStatusAlertCmd: UInt8 = 0x25
  static let settingEventReminderSwitchCmd: UInt8 = 0x30
  static let settingSpo2AlarmCmd: UInt8 = 0x39
  static let settingRegularReminderCmd: UInt8 = 0x3D
  static let settingTimeZoneCmd: UInt8 = 0x44

  static let getGroup: UInt8 = 0x02
  static let getDeviceInfoCmd: UInt8 = 0x00
  static let getSupportFunctionCmd: UInt8 = 0x01
  static let getNowStepCmd: UInt8 = 0x0C

  static let appControlGroup: UInt8 = 0x03
  static let appControlFindDeviceCmd: UInt8 = 0x00
  static let appControlRealtimeCmd: UInt8 = 0x09
  static let appControlMeasurementCmd: UInt8 = 0x2F

  static let historyGroup: UInt8 = 0x05
  static let historyBlockSyncCmd: UInt8 = 0x80

  static let uploadGroup: UInt8 = 0x06
  static let uploadActivityCmd: UInt8 = 0x00
  static let uploadHeartRateCmd: UInt8 = 0x01
  static let uploadSpo2Cmd: UInt8 = 0x02
  static let uploadBloodPressureCmd: UInt8 = 0x03
  static let uploadRespirationCmd: UInt8 = 0x07
  static let uploadComprehensiveCmd: UInt8 = 0x0A
  static let uploadBodyDataCmd: UInt8 = 0x10
  static let uploadBatteryCmd: UInt8 = 0x15
  static let uploadPpiCmd: UInt8 = 0x16

  enum MeasurementType: UInt8, CaseIterable {
    case heartRate = 0
    case bloodPressure = 1
    case spo2 = 2
    case respiration = 3
    case temperature = 4
    case bloodSugar = 5
    case stress = 12

    var label: String {
      switch self {
      case .heartRate: "Heart Rate"
      case .bloodPressure: "Blood Pressure"
      case .spo2: "SpO2"
      case .respiration: "Respiration"
      case .temperature: "Temperature"
      case .bloodSugar: "Blood Sugar"
      case .stress: "Stress / HRV"
      }
    }
  }

  struct DeviceInfo {
    let deviceId: Int
    let firmwareVersion: String
    let batteryState: Int
    let batteryPct: Int
    let bindState: Int
    let syncState: Int
    let hardwareType: Int
  }

  struct StepHistoryRecord {
    let startTs: Int64
    let endTs: Int64
    let steps: Int
    let distanceMeters: Int
    let caloriesKcal: Int
  }

  struct SleepStageRecord {
    let stage: String
    let startTs: Int64
    let endTs: Int64
  }

  struct SleepHistoryRecord {
    let startTs: Int64
    let endTs: Int64
    let deepSec: Int
    let lightSec: Int
    let remSec: Int
    let wakeSec: Int
    let stages: [SleepStageRecord]
  }

  struct HealthSnapshot {
    let timestampSec: Int64
    var steps: Int? = nil
    var heartRate: Int? = nil
    var systolicBp: Int? = nil
    var diastolicBp: Int? = nil
    var spo2Pct: Int? = nil
    var respirationBpm: Int? = nil
    var hrvMs: Int? = nil
    var temperatureC: Double? = nil
    var bloodSugarMmol: Double? = nil
    var stressScore: Double? = nil
    var batteryPct: Int? = nil
    var wearing: Bool? = nil
  }

  struct BodyHealthRecord {
    let timestampSec: Int64
    let loadIndex: Double
    let hrvIndex: Double
    let pressureIndex: Double
    let bodyIndex: Double
    let sympatheticIndex: Double
    let sdnnRaw: Int
    let vo2MaxRaw: Int
    let pnn50: Int
    let rmssd: Int
    let lf: Int
    let hf: Int
    let lfHfRatio: Double
  }

  struct ActivitySnapshot {
    let steps: Int
    let distanceMeters: Int
    let caloriesKcal: Int
  }

  // MARK: - Outgoing Commands

  static func settingTime(now: Date = Date()) -> Data {
    let cal = Calendar.current
    let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second, .weekday], from: now)
    let year = comps.year ?? 2026
    let month = comps.month ?? 1
    let day = comps.day ?? 1
    let dow = comps.weekday ?? 1
    let ycDow = (dow == 1) ? 6 : (dow - 2)
    return frame(group: settingGroup, command: settingTimeCmd, payload: [
      UInt8(year & 0xff),
      UInt8((year >> 8) & 0xff),
      UInt8(month & 0xff),
      UInt8(day & 0xff),
      UInt8((comps.hour ?? 0) & 0xff),
      UInt8((comps.minute ?? 0) & 0xff),
      UInt8((comps.second ?? 0) & 0xff),
      UInt8(ycDow & 0xff),
    ])
  }

  static func settingSedentaryOff() -> Data {
    frame(group: settingGroup, command: settingSedentaryCmd, payload: [UInt8](repeating: 0, count: 10))
  }
  static func settingAntiLoseOff() -> Data {
    frame(group: settingGroup, command: settingAntiLoseCmd, payload: [0x00])
  }
  static func settingHeartAlarmOff() -> Data {
    frame(group: settingGroup, command: settingHeartAlarmCmd, payload: [0x00, 0x00, 0x00])
  }
  static func settingTemperatureAlarmOff() -> Data {
    frame(group: settingGroup, command: settingTempAlarmCmd, payload: [0x00, 0x00, 0x00])
  }
  static func settingBraceletStatusAlertOff() -> Data {
    frame(group: settingGroup, command: settingBraceletStatusAlertCmd, payload: [0x00, 0x00])
  }
  static func settingEventReminderOff() -> Data {
    frame(group: settingGroup, command: settingEventReminderSwitchCmd, payload: [0x00])
  }
  static func settingSpo2AlarmOff() -> Data {
    frame(group: settingGroup, command: settingSpo2AlarmCmd, payload: [0x00, 0x00, 0x00])
  }
  static func settingRegularReminderOff() -> Data {
    frame(group: settingGroup, command: settingRegularReminderCmd, payload: [UInt8](repeating: 0, count: 7))
  }

  static func findDevice(enable: Bool = true, count: Int = 5, intervalSec: Int = 1) -> Data {
    frame(group: appControlGroup, command: appControlFindDeviceCmd, payload: [
      enable ? 0x01 : 0x00,
      UInt8(min(max(count, 1), 20)),
      UInt8(min(max(intervalSec, 1), 10)),
    ])
  }

  static func settingAddAlarm(hour: Int, minVal: Int, repeatMask: Int = 0xFF, snoozeMin: Int = 5) -> Data {
    frame(group: settingGroup, command: settingAlarmCmd, payload: [
      0x01, 0x00,
      UInt8(min(max(hour, 0), 23)),
      UInt8(min(max(minVal, 0), 59)),
      UInt8(repeatMask & 0xff),
      UInt8(min(max(snoozeMin, 0), 30)),
    ])
  }

  static func settingHeartMonitor(enable: Bool = true, intervalMin: Int = 15) -> Data {
    frame(group: settingGroup, command: settingHeartMonitorCmd, payload: [
      enable ? 0x01 : 0x00,
      UInt8(min(max(intervalMin, 1), 60)),
    ])
  }

  static func settingTimeZone(now: Date = Date()) -> Data {
    let utcSec = UInt64(now.timeIntervalSince1970)
    let offsetHours = Int64(TimeZone.current.secondsFromGMT(for: now) / 3600)
    var payload = [UInt8](repeating: 0, count: 9)
    for i in 0..<8 {
      payload[i] = UInt8((utcSec >> (8 * i)) & 0xff)
    }
    payload[8] = UInt8(truncatingIfNeeded: offsetHours)
    return frame(group: settingGroup, command: settingTimeZoneCmd, payload: payload)
  }

  static func getDeviceInfo() -> Data {
    frame(group: getGroup, command: getDeviceInfoCmd, payload: [0x47, 0x43])
  }

  static func getSupportFunctions() -> Data {
    frame(group: getGroup, command: getSupportFunctionCmd, payload: [])
  }

  static func getNowStep() -> Data {
    frame(group: getGroup, command: getNowStepCmd, payload: [])
  }

  static func realtimeControl(start: Bool, type: UInt8 = 0, intervalSec: UInt8 = 2) -> Data {
    frame(group: appControlGroup, command: appControlRealtimeCmd, payload: [
      start ? 0x01 : 0x00,
      type,
      intervalSec,
    ])
  }

  static func measurementControl(type: MeasurementType, start: Bool) -> Data {
    frame(group: appControlGroup, command: appControlMeasurementCmd, payload: [
      start ? 0x01 : 0x00,
      type.rawValue,
    ])
  }

  // MARK: - Frame Validation & Decoders

  static func isValidFrame(_ frame: Data) -> Bool {
    guard frame.count >= 6 else { return false }
    let declaredSize = u16le(frame, offset: 2)
    guard declaredSize == frame.count else { return false }
    let payloadEnd = frame.count - 2
    let expectedCrc = crc16CcittFalse(frame, offset: 0, length: payloadEnd)
    let actualCrc = u16le(frame, offset: payloadEnd)
    return expectedCrc == actualCrc
  }

  static func payloadOf(_ frame: Data) -> Data? {
    guard isValidFrame(frame), frame.count >= 6 else { return nil }
    return frame.subdata(in: 4..<(frame.count - 2))
  }

  static func deviceInfo(_ frame: Data) -> DeviceInfo? {
    guard isValidFrame(frame), frame.count >= 12 else { return nil }
    guard frame[0] == getGroup, frame[1] == getDeviceInfoCmd else { return nil }
    guard let p = payloadOf(frame), p.count >= 6 else { return nil }
    let devId = u16le(p, offset: 0)
    let sub = Int(p[2])
    let main = Int(p[3])
    let fw = sub < 10 ? "\(main).0\(sub)" : "\(main).\(sub)"
    return DeviceInfo(
      deviceId: devId,
      firmwareVersion: fw,
      batteryState: Int(p[4]),
      batteryPct: min(max(Int(p[5]), 0), 100),
      bindState: p.count > 6 ? Int(p[6]) : 0,
      syncState: p.count > 7 ? Int(p[7]) : 0,
      hardwareType: p.count >= 19 ? Int(p[18]) : 0
    )
  }

  static func realBattery(_ frame: Data) -> Int? {
    guard isValidFrame(frame), frame.count >= 7 else { return nil }
    guard frame[0] == uploadGroup, frame[1] == uploadBatteryCmd else { return nil }
    let pct = Int(frame[4])
    return (0...100).contains(pct) ? pct : nil
  }

  static func heartRate(_ frame: Data) -> Int? {
    guard frame.count == 7, isValidFrame(frame) else { return nil }
    guard frame[0] == uploadGroup, frame[1] == uploadHeartRateCmd else { return nil }
    return Int(frame[4])
  }

  static func realSpo2(_ frame: Data) -> Int? {
    guard frame.count >= 7, isValidFrame(frame) else { return nil }
    guard frame[0] == uploadGroup, frame[1] == uploadSpo2Cmd else { return nil }
    let val = Int(frame[4])
    return (70...100).contains(val) ? val : nil
  }

  static func realRespiration(_ frame: Data) -> Int? {
    guard frame.count >= 7, isValidFrame(frame) else { return nil }
    guard frame[0] == uploadGroup, frame[1] == uploadRespirationCmd else { return nil }
    let val = Int(frame[4])
    return (4...60).contains(val) ? val : nil
  }

  static func realBloodPressure(_ frame: Data) -> HealthSnapshot? {
    guard isValidFrame(frame) else { return nil }
    guard frame[0] == uploadGroup, frame[1] == uploadBloodPressureCmd else { return nil }
    guard let p = payloadOf(frame), p.count >= 3 else { return nil }
    let sbp = Int(p[0])
    let dbp = Int(p[1])
    let hr = Int(p[2])
    let hrv = p.count > 3 ? Int(p[3]) : nil
    let spo2 = p.count > 4 ? Int(p[4]) : nil
    var temp: Double?
    if p.count > 6 {
      let whole = Int(p[5])
      let dec = Int(p[6])
      if (30...45).contains(whole), dec <= 9 {
        temp = Double(whole) + Double(dec) / 10.0
      }
    }
    return HealthSnapshot(
      timestampSec: Int64(Date().timeIntervalSince1970),
      heartRate: (30...220).contains(hr) ? hr : nil,
      systolicBp: (50...250).contains(sbp) ? sbp : nil,
      diastolicBp: (30...160).contains(dbp) ? dbp : nil,
      spo2Pct: spo2.flatMap { (70...100).contains($0) ? $0 : nil },
      hrvMs: hrv.flatMap { (5...500).contains($0) ? $0 : nil },
      temperatureC: temp
    )
  }

  static func realComprehensive(_ frame: Data) -> HealthSnapshot? {
    guard isValidFrame(frame) else { return nil }
    guard frame[0] == uploadGroup, frame[1] == uploadComprehensiveCmd else { return nil }
    guard let p = payloadOf(frame), p.count >= 20 else { return nil }
    let steps = Int(p[0]) | (Int(p[1]) << 8) | (Int(p[2]) << 16)
    let hr = Int(p[7])
    let sbp = Int(p[8])
    let dbp = Int(p[9])
    let spo2 = Int(p[10])
    let resp = Int(p[11])
    let tempWhole = Int(p[12])
    let tempDec = Int(p[13])
    let wear = Int(p[14])
    let batt = Int(p[15])
    let sugar = p.count > 20 ? Double(p[20]) / 10.0 : nil
    return HealthSnapshot(
      timestampSec: Int64(Date().timeIntervalSince1970),
      steps: (0...100_000).contains(steps) ? steps : nil,
      heartRate: (30...220).contains(hr) ? hr : nil,
      systolicBp: (50...250).contains(sbp) ? sbp : nil,
      diastolicBp: (30...160).contains(dbp) ? dbp : nil,
      spo2Pct: (70...100).contains(spo2) ? spo2 : nil,
      respirationBpm: (4...60).contains(resp) ? resp : nil,
      temperatureC: ((30...45).contains(tempWhole) && tempDec <= 9) ? Double(tempWhole) + Double(tempDec) / 10.0 : nil,
      bloodSugarMmol: sugar.flatMap { (1.5...30.0).contains($0) ? $0 : nil },
      batteryPct: (0...100).contains(batt) ? batt : nil,
      wearing: wear == 1
    )
  }

  static func realBodyData(_ frame: Data) -> BodyHealthRecord? {
    guard isValidFrame(frame) else { return nil }
    guard frame[0] == uploadGroup, frame[1] == uploadBodyDataCmd else { return nil }
    guard let p = payloadOf(frame) else { return nil }
    return decodeBodyPayload(p, offset: 0, ts: Int64(Date().timeIntervalSince1970))
  }

  static func realPpi(_ frame: Data) -> Int? {
    guard isValidFrame(frame), frame.count >= 10 else { return nil }
    guard frame[0] == uploadGroup, frame[1] == uploadPpiCmd else { return nil }
    let ppi = Int(u32le(frame, offset: 4))
    return (250...2500).contains(ppi) ? ppi : nil
  }

  static func activitySnapshot(_ frame: Data) -> ActivitySnapshot? {
    guard isValidFrame(frame) else { return nil }
    let group = frame[0]
    let cmd = frame[1]
    if group == getGroup, cmd == getNowStepCmd {
      guard let p = payloadOf(frame), p.count >= 7 else { return nil }
      let steps = Int(p[0]) | (Int(p[1]) << 8) | (Int(p[2]) << 16)
      let kcal = u16le(p, offset: 3)
      let dist = u16le(p, offset: 5)
      guard steps <= 100_000, dist <= 200_000, kcal <= 20_000 else { return nil }
      return ActivitySnapshot(steps: steps, distanceMeters: dist, caloriesKcal: kcal)
    }
    if group == uploadGroup, cmd == uploadActivityCmd, frame.count == 12 {
      let steps = u16le(frame, offset: 4)
      let dist = u16le(frame, offset: 6)
      let kcal = u16le(frame, offset: 8)
      guard steps <= 100_000, dist <= 200_000, kcal <= 20_000 else { return nil }
      return ActivitySnapshot(steps: steps, distanceMeters: dist, caloriesKcal: kcal)
    }
    if group == uploadGroup, cmd == uploadComprehensiveCmd, frame.count >= 26 {
      guard let p = payloadOf(frame) else { return nil }
      let steps = Int(p[0]) | (Int(p[1]) << 8) | (Int(p[2]) << 16)
      let dist = u16le(p, offset: 3)
      let kcal = u16le(p, offset: 5)
      guard steps <= 100_000, dist <= 200_000, kcal <= 20_000 else { return nil }
      return ActivitySnapshot(steps: steps, distanceMeters: dist, caloriesKcal: kcal)
    }
    return nil
  }

  // MARK: - History Queries & Block Assembly

  static let historyQueries: [(request: UInt8, reply: UInt8)] = [
    (0x02, 0x11), // activity/steps
    (0x04, 0x13), // sleep
    (0x06, 0x15), // heart rate
    (0x08, 0x17), // blood pressure
    (0x09, 0x18), // combined health readings
    (0x1A, 0x22), // blood oxygen (SpO2)
    (0x1E, 0x26), // temperature
    (0x33, 0x34), // body/stress/HRV/VO2Max data
  ]

  static func historyQuery(command: UInt8) -> Data? {
    guard historyQueries.contains(where: { $0.request == command }) else { return nil }
    return frame(group: historyGroup, command: command, payload: [])
  }

  static func historyBlockAcknowledge(ok: Bool = true) -> Data {
    frame(group: historyGroup, command: historyBlockSyncCmd, payload: [ok ? 0x00 : 0x04])
  }

  static func historyRecordCount(_ frame: Data, command: UInt8) -> Int? {
    guard isValidFrame(frame), frame.count == 8 || frame.count == 16 else { return nil }
    guard frame[0] == historyGroup, frame[1] == command else { return nil }
    if frame.count == 8 { return 0 }
    let count = u32le(frame, offset: 10)
    return count <= maxHistoryRecords ? Int(count) : nil
  }

  static func historyBlockSummary(_ frame: Data) -> (packetCount: Int, byteCount: Int, crc16: Int)? {
    guard isValidFrame(frame), frame.count == 12 else { return nil }
    guard frame[0] == historyGroup, frame[1] == historyBlockSyncCmd else { return nil }
    return (u16le(frame, offset: 4), u16le(frame, offset: 6), u16le(frame, offset: 8))
  }

  static func verifyBlockCrc(_ blockBytes: Data, expectedCrc: Int) -> Bool {
    crc16CcittFalse(blockBytes, offset: 0, length: blockBytes.count) == expectedCrc
  }

  static func decodeStepBlock(_ data: Data) -> [StepHistoryRecord] {
    var out: [StepHistoryRecord] = []
    var i = 0
    while i + 14 <= data.count {
      if let start = historyTimestamp(u32le(data, offset: i)),
         let end = historyTimestamp(u32le(data, offset: i + 4)),
         end >= start {
        let steps = u16le(data, offset: i + 8)
        let dist = u16le(data, offset: i + 10)
        let kcal = u16le(data, offset: i + 12)
        if steps <= 100_000, dist <= 200_000, kcal <= 20_000 {
          out.append(StepHistoryRecord(startTs: start, endTs: end, steps: steps, distanceMeters: dist, caloriesKcal: kcal))
        }
      }
      i += 14
    }
    return out
  }

  static func decodeSleepBlock(_ data: Data) -> [SleepHistoryRecord] {
    var out: [SleepHistoryRecord] = []
    var i = 0
    while i + 20 <= data.count {
      let totalLen = u16le(data, offset: i + 2)
      if totalLen < 20 || i + totalLen > data.count { break }
      let start = historyTimestamp(u32le(data, offset: i + 4))
      let end = historyTimestamp(u32le(data, offset: i + 8))
      let deepCount = u16le(data, offset: i + 12)
      var remSec = 0
      var deepSec: Int
      var lightSec: Int
      if deepCount == 0xFFFF {
        remSec = u16le(data, offset: i + 14)
        deepSec = u16le(data, offset: i + 16)
        lightSec = u16le(data, offset: i + 18)
      } else {
        deepSec = u16le(data, offset: i + 16) * 60
        lightSec = u16le(data, offset: i + 18) * 60
      }
      var stages: [SleepStageRecord] = []
      var wakeSec = 0
      var stageRemSec = 0
      var stageDeepSec = 0
      var stageLightSec = 0
      var j = i + 20
      let blockEnd = i + totalLen
      var seenStart = Set<Int64>()
      while j + 8 <= blockEnd {
        let type = data[j]
        let rawSegStart = historyTimestamp(u32le(data, offset: j + 1))
        let segDur = Int(data[j + 5]) | (Int(data[j + 6]) << 8) | (Int(data[j + 7]) << 16)
        if let rawSegStart, segDur > 0, seenStart.insert(rawSegStart).inserted {
          let segStart = start.map { max($0, rawSegStart) } ?? rawSegStart
          let rawSegEnd = rawSegStart + Int64(segDur)
          let segEnd = end.map { min($0, rawSegEnd) } ?? rawSegEnd
          let clampedDur = Int(segEnd - segStart)
          if clampedDur > 0 {
            let stageName: String
            switch type {
            case 0xF1:
              stageDeepSec += clampedDur
              stageName = "deep"
            case 0xF2:
              stageLightSec += clampedDur
              stageName = "light"
            case 0xF3:
              stageRemSec += clampedDur
              stageName = "rem"
            case 0xF4:
              wakeSec += clampedDur
              stageName = "wake"
            default:
              stageLightSec += clampedDur
              stageName = "light"
            }
            stages.append(SleepStageRecord(stage: stageName, startTs: segStart, endTs: segEnd))
          }
        }
        j += 8
      }
      if let start, let end, end > start {
        let spanSec = Int(end - start)
        if deepCount != 0xFFFF && remSec == 0 && stageRemSec > 0 {
          remSec = stageRemSec
        }
        let headerTotal = deepSec + lightSec + remSec
        let stageTotal = stageDeepSec + stageLightSec + stageRemSec
        if (headerTotal == 0 || headerTotal > spanSec) && (1...spanSec).contains(stageTotal) {
          deepSec = stageDeepSec
          lightSec = stageLightSec
          remSec = stageRemSec
        } else if headerTotal > spanSec {
          let scale = Double(spanSec) / Double(headerTotal)
          deepSec = Int(Double(deepSec) * scale)
          lightSec = Int(Double(lightSec) * scale)
          remSec = Int(Double(remSec) * scale)
        }
        out.append(SleepHistoryRecord(
          startTs: start,
          endTs: end,
          deepSec: deepSec,
          lightSec: lightSec,
          remSec: remSec,
          wakeSec: min(wakeSec, spanSec),
          stages: stages.sorted { $0.startTs < $1.startTs }
        ))
      }
      i += totalLen
    }
    return out
  }

  static func decodeHeartRateBlock(_ data: Data) -> [HealthSnapshot] {
    var out: [HealthSnapshot] = []
    var i = 0
    while i + 6 <= data.count {
      if let ts = historyTimestamp(u32le(data, offset: i)) {
        let bpm = Int(data[i + 5])
        if (30...220).contains(bpm) {
          out.append(HealthSnapshot(timestampSec: ts, heartRate: bpm))
        }
      }
      i += 6
    }
    return out
  }

  static func decodeBloodPressureBlock(_ data: Data) -> [HealthSnapshot] {
    var out: [HealthSnapshot] = []
    var i = 0
    while i + 8 <= data.count {
      if let ts = historyTimestamp(u32le(data, offset: i)) {
        let sbp = Int(data[i + 5])
        let dbp = Int(data[i + 6])
        let bpm = Int(data[i + 7])
        out.append(HealthSnapshot(
          timestampSec: ts,
          heartRate: (30...220).contains(bpm) ? bpm : nil,
          systolicBp: (50...250).contains(sbp) ? sbp : nil,
          diastolicBp: (30...160).contains(dbp) ? dbp : nil
        ))
      }
      i += 8
    }
    return out
  }

  static func decodeCombinedHealthBlock(_ data: Data) -> [HealthSnapshot] {
    var out: [HealthSnapshot] = []
    var i = 0
    while i + 20 <= data.count {
      if let ts = historyTimestamp(u32le(data, offset: i)) {
        let steps = u16le(data, offset: i + 4)
        let bpm = Int(data[i + 6])
        let sbp = Int(data[i + 7])
        let dbp = Int(data[i + 8])
        let spo2 = Int(data[i + 9])
        let resp = Int(data[i + 10])
        let hrv = Int(data[i + 11])
        let tempWhole = Int(data[i + 13])
        let tempDec = Int(data[i + 14])
        let sugarRaw = Int(data[i + 17])
        let sugar = Double(sugarRaw) / 10.0
        out.append(HealthSnapshot(
          timestampSec: ts,
          steps: (0...100_000).contains(steps) ? steps : nil,
          heartRate: (30...220).contains(bpm) ? bpm : nil,
          systolicBp: (50...250).contains(sbp) ? sbp : nil,
          diastolicBp: (30...160).contains(dbp) ? dbp : nil,
          spo2Pct: (70...100).contains(spo2) ? spo2 : nil,
          respirationBpm: (4...60).contains(resp) ? resp : nil,
          hrvMs: (5...500).contains(hrv) ? hrv : nil,
          temperatureC: ((30...45).contains(tempWhole) && tempDec <= 9) ? Double(tempWhole) + Double(tempDec) / 10.0 : nil,
          bloodSugarMmol: (sugarRaw > 0 && (1.5...30.0).contains(sugar)) ? sugar : nil
        ))
      }
      i += 20
    }
    return out
  }

  static func decodeSpo2Block(_ data: Data) -> [HealthSnapshot] {
    var out: [HealthSnapshot] = []
    var i = 0
    while i + 6 <= data.count {
      if let ts = historyTimestamp(u32le(data, offset: i)) {
        let spo2 = Int(data[i + 5])
        if (70...100).contains(spo2) {
          out.append(HealthSnapshot(timestampSec: ts, spo2Pct: spo2))
        }
      }
      i += 6
    }
    return out
  }

  static func decodeTemperatureBlock(_ data: Data) -> [HealthSnapshot] {
    var out: [HealthSnapshot] = []
    var i = 0
    while i + 7 <= data.count {
      if let ts = historyTimestamp(u32le(data, offset: i)) {
        let whole = Int(data[i + 5])
        let dec = Int(data[i + 6])
        if (30...45).contains(whole), dec <= 9 {
          out.append(HealthSnapshot(timestampSec: ts, temperatureC: Double(whole) + Double(dec) / 10.0))
        }
      }
      i += 7
    }
    return out
  }

  static func decodeBodyHealthBlock(_ data: Data) -> [BodyHealthRecord] {
    var out: [BodyHealthRecord] = []
    var i = 0
    while i + 28 <= data.count {
      if let ts = historyTimestamp(u32le(data, offset: i)),
         let rec = decodeBodyPayload(data, offset: i + 4, ts: ts) {
        out.append(rec)
      }
      i += 28
    }
    return out
  }

  private static func decodeBodyPayload(_ data: Data, offset: Int, ts: Int64) -> BodyHealthRecord? {
    guard offset + 12 <= data.count else { return nil }
    func pairVal(_ idx: Int) -> Double {
      Double(data[idx]) + Double(data[idx + 1]) / 10.0
    }
    let load = pairVal(offset)
    let hrv = pairVal(offset + 2)
    let pressure = pairVal(offset + 4)
    let body = pairVal(offset + 6)
    let sympathetic = pairVal(offset + 8)
    let sdnn = u16le(data, offset: offset + 10)
    let hasExtended = offset + 21 <= data.count
    let vo2 = hasExtended ? Int(data[offset + 12]) : 0
    let pnn50 = hasExtended ? Int(data[offset + 13]) : 0
    let rmssd = hasExtended ? u16le(data, offset: offset + 14) : 0
    let lf = hasExtended ? u16le(data, offset: offset + 16) : 0
    let hf = hasExtended ? u16le(data, offset: offset + 18) : 0
    let lfHf = hasExtended ? Double(data[offset + 20]) / 10.0 : 0.0
    return BodyHealthRecord(
      timestampSec: ts,
      loadIndex: load,
      hrvIndex: hrv,
      pressureIndex: pressure,
      bodyIndex: body,
      sympatheticIndex: sympathetic,
      sdnnRaw: sdnn,
      vo2MaxRaw: vo2,
      pnn50: pnn50,
      rmssd: rmssd,
      lf: lf,
      hf: hf,
      lfHfRatio: lfHf
    )
  }

  // MARK: - Helpers

  private static func frame(group: UInt8, command: UInt8, payload: [UInt8]) -> Data {
    let size = 4 + payload.count + 2
    var bytes = [UInt8](repeating: 0, count: size)
    bytes[0] = group
    bytes[1] = command
    bytes[2] = UInt8(size & 0xff)
    bytes[3] = UInt8((size >> 8) & 0xff)
    for (idx, b) in payload.enumerated() {
      bytes[4 + idx] = b
    }
    let crc = crc16CcittFalse(Data(bytes[0..<(size - 2)]), offset: 0, length: size - 2)
    bytes[size - 2] = UInt8(crc & 0xff)
    bytes[size - 1] = UInt8((crc >> 8) & 0xff)
    return Data(bytes)
  }

  private static func u16le(_ data: Data, offset: Int) -> Int {
    Int(data[offset]) | (Int(data[offset + 1]) << 8)
  }

  private static func u32le(_ data: Data, offset: Int) -> UInt32 {
    UInt32(data[offset])
      | (UInt32(data[offset + 1]) << 8)
      | (UInt32(data[offset + 2]) << 16)
      | (UInt32(data[offset + 3]) << 24)
  }

  private static func historyTimestamp(_ raw: UInt32) -> Int64? {
    let offsetSec = Int64(TimeZone.current.secondsFromGMT())
    let ts = (Int64(raw) + vendorEpochSeconds) - offsetSec
    let maxTs = Int64(Date().timeIntervalSince1970) + 86_400
    return (earliestHistoryTs...maxTs).contains(ts) ? ts : nil
  }

  static func crc16CcittFalse(_ data: Data, offset: Int, length: Int) -> Int {
    var crc = 0xFFFF
    for index in offset..<(offset + length) {
      crc ^= Int(data[index]) << 8
      for _ in 0..<8 {
        if (crc & 0x8000) != 0 {
          crc = (crc << 1) ^ 0x1021
        } else {
          crc = crc << 1
        }
        crc &= 0xFFFF
      }
    }
    return crc
  }

  private static let maxHistoryRecords: UInt32 = 100_000
  private static let vendorEpochSeconds: Int64 = 946_684_800
  private static let earliestHistoryTs: Int64 = 1_704_067_200
}
