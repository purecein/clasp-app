import Foundation
import IOKit.hid

// 사용법: ./hidprobe2 keys [초] | write | seize | dump | poke | led | ledsave
let mode = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ""
guard ["keys", "write", "seize", "dump", "poke", "led", "ledsave"].contains(mode) else {
    print("사용법: ./hidprobe2 keys [초] | write | seize | dump | poke | led | ledsave")
    exit(1)
}

var devA: IOHIDDevice?   // page 0x0001 / usage 6 (키보드)
var devB: IOHIDDevice?   // page 0xff00 / usage 1 (벤더, reportID 33)
var inbox: [[UInt8]] = []  // reportID 33 입력 (reportID 바이트 제외, 63바이트)
var listenAll = false
var buffers: [UnsafeMutablePointer<UInt8>] = []

func prop(_ d: IOHIDDevice, _ k: String) -> Int {
    (IOHIDDeviceGetProperty(d, k as CFString) as? Int) ?? -1
}
func hex(_ b: [UInt8], _ n: Int = 24) -> String {
    b.prefix(n).map { String(format: "%02x", $0) }.joined(separator: " ")
}
func wait(_ sec: Double) {
    CFRunLoopRunInMode(CFRunLoopMode.defaultMode, sec, false)
}
// 캡처로 확인한 체크섬 규칙: 인덱스 1·2를 채움 (프레임 길이 63)
func seal(_ f: inout [UInt8]) {
    var lo = 0x21, hi = 0x12
    for i in 3..<63 { if i % 2 == 1 { lo += Int(f[i]) } else { hi += Int(f[i]) } }
    hi += lo >> 8
    f[1] = UInt8(lo & 0xff)
    f[2] = UInt8(hi & 0xff)
}
func send(_ f: [UInt8]) -> IOReturn {
    let out = [UInt8(0x21)] + f
    return IOHIDDeviceSetReport(devB!, kIOHIDReportTypeOutput, 0x21, out, out.count)
}
func readKey(_ k: UInt8) -> [UInt8]? {
    inbox.removeAll()
    var f = [UInt8](repeating: 0, count: 63)
    f[0] = 0x12; f[3] = 0x04; f[5] = 0x10; f[6] = k
    seal(&f)
    _ = send(f)
    wait(0.5)
    return inbox.first { $0[0] == 0x12 && $0[3] == 0x3c && $0[5] == 0x10 && $0[6] == k }
}

func readSec(_ sec: UInt8, _ k: UInt8) -> [UInt8]? {
    inbox.removeAll()
    var f = [UInt8](repeating: 0, count: 63)
    f[0] = 0x12; f[3] = 0x04; f[5] = sec; f[6] = k
    seal(&f)
    _ = send(f)
    wait(0.5)
    return inbox.first { $0[0] == 0x12 && $0[3] == 0x3c && $0[5] == sec && $0[6] == k }
}

let cb: IOHIDReportCallback = { ctx, _, _, _, reportID, report, length in
    let label = Unmanaged<NSString>.fromOpaque(ctx!).takeUnretainedValue() as String
    let bytes = Array(UnsafeBufferPointer(start: report, count: Int(length)))
    if reportID == 33 && bytes.count == 64 {
        let p = Array(bytes.dropFirst())
        inbox.append(p)
        // 주기적으로 오는 카운터(`00 xx NN 0b`)와 `00 28 01 06`은 표시하지 않음
        let noise = p[3] == 0x0b || (p[1] == 0x28 && p[2] == 0x01)
        if listenAll && !noise { print("[\(label)] id=33: \(hex(p, 16))") }
    } else if listenAll {
        print("[\(label)] id=\(reportID): \(hex(bytes, 12))")
    }
}

let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
IOHIDManagerSetDeviceMatching(mgr, [kIOHIDVendorIDKey: 0x8089, kIOHIDProductIDKey: 0x0008] as CFDictionary)
let openOpt = IOOptionBits(mode == "seize" ? kIOHIDOptionsTypeSeizeDevice : kIOHIDOptionsTypeNone)
let openRet = IOHIDManagerOpen(mgr, openOpt)
print("mode=\(mode) manager open: " + String(format: "0x%08x", openRet))
IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)

let devices = (IOHIDManagerCopyDevices(mgr) as? Set<IOHIDDevice>) ?? []
for d in devices {
    let page = prop(d, kIOHIDPrimaryUsagePageKey)
    let usage = prop(d, kIOHIDPrimaryUsageKey)
    let name = String(format: "page=0x%04x usage=%d", page, usage)
    let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: 256)
    buffers.append(buf)
    let ctx = Unmanaged.passRetained(name as NSString).toOpaque()
    IOHIDDeviceRegisterInputReportCallback(d, buf, 256, cb, ctx)
    if page == 0xff00 { devB = d }
    if page == 0x0001 { devA = d }
}
print("devices: \(devices.count)  A(키보드)=\(devA != nil)  B(벤더)=\(devB != nil)")

switch mode {
case "keys":
    listenAll = true
    let secs = CommandLine.arguments.count > 2 ? (Double(CommandLine.arguments[2]) ?? 25) : 25
    print("\(Int(secs))초 동안 표시합니다. 키를 하나씩 천천히 누르고, 누른 순서(Key ID)를 따로 적어 두세요.")
    wait(secs)

case "seize":
    listenAll = true
    print("15초 동안 Key ID 20(K)을 3번 누르세요. 터미널에 k가 입력되는지 확인합니다.")
    wait(15)

case "dump":
    // 장치 구성 기록용: 두 장치의 속성, 리포트 디스크립터(원본 바이트), 요소 목록을 출력
    let sorted = devices.sorted { prop($0, kIOHIDPrimaryUsagePageKey) < prop($1, kIOHIDPrimaryUsagePageKey) }
    for d in sorted {
        print("=== page=0x" + String(prop(d, kIOHIDPrimaryUsagePageKey), radix: 16)
              + " usage=\(prop(d, kIOHIDPrimaryUsageKey))"
              + " maxIn=\(prop(d, kIOHIDMaxInputReportSizeKey))"
              + " maxOut=\(prop(d, kIOHIDMaxOutputReportSizeKey))"
              + " maxFeature=\(prop(d, kIOHIDMaxFeatureReportSizeKey))")
        if let desc = IOHIDDeviceGetProperty(d, "ReportDescriptor" as CFString) as? Data {
            print("descriptor(\(desc.count) bytes): " + hex([UInt8](desc), desc.count))
        } else {
            print("descriptor: 읽지 못함")
        }
        let els = (IOHIDDeviceCopyMatchingElements(d, nil, IOOptionBits(kIOHIDOptionsTypeNone)) as? [IOHIDElement]) ?? []
        for e in els {
            print("  element type=\(IOHIDElementGetType(e).rawValue)"
                  + " page=0x" + String(IOHIDElementGetUsagePage(e), radix: 16)
                  + " usage=0x" + String(IOHIDElementGetUsage(e), radix: 16)
                  + " reportID=\(IOHIDElementGetReportID(e))"
                  + " size=\(IOHIDElementGetReportSize(e))"
                  + " count=\(IOHIDElementGetReportCount(e))")
        }
    }

case "poke":
    // 사용법: ./hidprobe2 poke <KeyID 10진수> <인덱스 7~62 10진수> <값 hex> [초]
    // 읽은 프레임의 한 바이트만 바꿔 쓰고, 키를 눌러 본 뒤 원래 프레임으로 되돌림. Save는 보내지 않음.
    let a = CommandLine.arguments
    guard a.count >= 5, let kid = UInt8(a[2]), let idx = Int(a[3]), let val = UInt8(a[4], radix: 16),
          (7..<63).contains(idx), devB != nil else {
        print("사용법: ./hidprobe2 poke <KeyID> <인덱스 7~62> <값 hex> [초]"); exit(1)
    }
    let secs = a.count > 5 ? (Double(a[5]) ?? 8) : 8
    guard let orig = readKey(kid) else { print("Key ID \(kid) 읽기 실패"); exit(1) }
    print("원본 Key ID \(kid): 인덱스 \(idx)=0x" + String(orig[idx], radix: 16)
          + ", 인덱스 23=0x" + String(orig[23], radix: 16)
          + ", 인덱스 27=0x" + String(orig[27], radix: 16)
          + ", 인덱스 28=0x" + String(orig[28], radix: 16)
          + ", 인덱스 36=0x" + String(orig[36], radix: 16))
    var f = orig
    f[idx] = val
    seal(&f)
    inbox.removeAll()
    let r = send(f)
    wait(0.5)
    print("쓰기 인덱스 \(idx)=0x" + String(val, radix: 16) + ": SetReport=" + String(format: "0x%08x", r)
          + ", 체크섬 \(hex([f[1], f[2]])), 에코 \(inbox.contains(f))")
    if let now = readKey(kid) {
        print("  읽기 확인: 인덱스 \(idx)=0x" + String(now[idx], radix: 16) + ", 전체 \(hex(now, 40))")
    }
    listenAll = true
    print("\(Int(secs))초 동안 Key ID \(kid)를 눌러 보세요.")
    wait(secs)
    listenAll = false
    inbox.removeAll()
    let rr = send(orig)
    wait(0.5)
    print("복원: SetReport=" + String(format: "0x%08x", rr) + ", 에코 \(inbox.contains(orig))")
    if let now = readKey(kid) { print("  복원 확인: 원본과 전체 일치 \(now == orig)") }

case "led":
    // 사용법: ./hidprobe2 led <KeyID 10진수> <RRGGBB hex> [초]
    // LED 프레임(섹션 0x11)을 읽어 인덱스 27~29(R,G,B)만 바꿔 쓰고, 색을 보게 한 뒤 원래 프레임으로 되돌림. Save는 보내지 않음.
    let a = CommandLine.arguments
    guard a.count >= 4, let kid = UInt8(a[2]), a[3].count == 6, let rgb = UInt32(a[3], radix: 16), devB != nil else {
        print("사용법: ./hidprobe2 led <KeyID> <RRGGBB hex> [초]"); exit(1)
    }
    let secs = a.count > 4 ? (Double(a[4]) ?? 6) : 6
    guard let orig = readSec(0x11, kid) else { print("Key ID \(kid) LED 읽기 실패"); exit(1) }
    print("원본 LED Key ID \(kid): 인덱스 27~29 = \(hex(Array(orig[27...29]), 3)), 전체 \(hex(orig, 40))")
    var f = orig
    f[27] = UInt8((rgb >> 16) & 0xff)
    f[28] = UInt8((rgb >> 8) & 0xff)
    f[29] = UInt8(rgb & 0xff)
    seal(&f)
    inbox.removeAll()
    let r = send(f)
    wait(0.5)
    print("쓰기 \(a[3]): SetReport=" + String(format: "0x%08x", r)
          + ", 체크섬 \(hex([f[1], f[2]])), 에코 \(inbox.contains(f))")
    if let now = readSec(0x11, kid) {
        print("  읽기 확인: 인덱스 27~29 = \(hex(Array(now[27...29]), 3)), 쓴 프레임과 일치 \(now == f)")
    }
    print("\(Int(secs))초 동안 Key ID \(kid)의 LED 색을 눈으로 확인하세요.")
    wait(secs)
    inbox.removeAll()
    let rr = send(orig)
    wait(0.5)
    print("복원: SetReport=" + String(format: "0x%08x", rr) + ", 에코 \(inbox.contains(orig))")
    if let now = readSec(0x11, kid) { print("  복원 확인: 원본과 전체 일치 \(now == orig)") }

case "ledsave":
    // 사용법: ./hidprobe2 ledsave <KeyID 10진수> <RRGGBB hex>
    // LED 색을 쓰고 Save까지 보냄. 복원하지 않음(재연결 후 유지 여부를 보기 위한 시험).
    let a = CommandLine.arguments
    guard a.count >= 4, let kid = UInt8(a[2]), a[3].count == 6, let rgb = UInt32(a[3], radix: 16), devB != nil else {
        print("사용법: ./hidprobe2 ledsave <KeyID> <RRGGBB hex>"); exit(1)
    }
    guard let orig = readSec(0x11, kid) else { print("Key ID \(kid) LED 읽기 실패"); exit(1) }
    print("원본 LED Key ID \(kid): 인덱스 27~29 = \(hex(Array(orig[27...29]), 3))")
    var f = orig
    f[27] = UInt8((rgb >> 16) & 0xff)
    f[28] = UInt8((rgb >> 8) & 0xff)
    f[29] = UInt8(rgb & 0xff)
    seal(&f)
    inbox.removeAll()
    let r = send(f)
    wait(0.5)
    print("쓰기 \(a[3]): SetReport=" + String(format: "0x%08x", r)
          + ", 체크섬 \(hex([f[1], f[2]])), 에코 \(inbox.contains(f))")
    if let now = readSec(0x11, kid) {
        print("  읽기 확인: 인덱스 27~29 = \(hex(Array(now[27...29]), 3)), 쓴 프레임과 일치 \(now == f)")
    }
    var save = [UInt8](repeating: 0, count: 63)
    save.replaceSubrange(0..<9, with: [0x12, 0xca, 0x84, 0x06, 0x00, 0x0d, 0x00, 0x96, 0x72])
    inbox.removeAll()
    let sr = send(save)
    wait(0.5)
    print("Save: SetReport=" + String(format: "0x%08x", sr)
          + ", 응답 \(inbox.filter { $0[0] == 0x12 }.map { hex($0, 8) })")

case "write":
    guard devB != nil else { print("벤더 장치(0xff00)를 찾지 못함"); exit(1) }
    guard let orig = readKey(20) else { print("Key ID 20 읽기 실패"); exit(1) }
    let original = orig[28]
    print("원본 Key ID 20: 인덱스 28=0x\(String(orig[28], radix: 16)), 인덱스 36=0x\(String(orig[36], radix: 16))")

    func put(_ usage: UInt8) {
        var f = orig
        f[28] = usage
        seal(&f)
        inbox.removeAll()
        let r = send(f)
        wait(0.5)
        print("쓰기 0x\(String(usage, radix: 16)): SetReport=" + String(format: "0x%08x", r)
              + ", 체크섬 \(hex([f[1], f[2]])), 에코 \(inbox.contains(f))")
        if let now = readKey(20) { print("  읽기 확인: 인덱스 28=0x\(String(now[28], radix: 16))") }
    }

    put(0x13)  // P
    listenAll = true
    print("6초 동안 Key ID 20을 눌러 보세요. 키보드 리포트의 인덱스 2가 13이면 P입니다.")
    wait(6)
    listenAll = false
    put(original)  // 원래 값(K)으로 복원

    var save = [UInt8](repeating: 0, count: 63)
    save.replaceSubrange(0..<9, with: [0x12, 0xca, 0x84, 0x06, 0x00, 0x0d, 0x00, 0x96, 0x72])
    inbox.removeAll()
    let sr = send(save)
    wait(0.5)
    print("Save: SetReport=" + String(format: "0x%08x", sr)
          + ", 응답 \(inbox.filter { $0[0] == 0x12 }.map { hex($0, 8) })")

default:
    break
}
print("끝")