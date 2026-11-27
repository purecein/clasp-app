//
//  DeviceListingTests.swift
//  ClaspDeviceTests
//

import Testing
@testable import ClaspDevice

/// 값은 기호적 정수·문자열이다. 드라이버 제안의 VID/PID는 사전 확인 F1(0x8089/0x0008)의 값.
@MainActor
struct DeviceListingTests {
    private func iface(_ handle: UInt, usb: UInt64, vid: Int = 1, pid: Int = 2, product: String? = "ProdX", serial: String? = nil,
                       page: Int, usage: Int, seq: Int) -> HIDInterfaceInfo {
        HIDInterfaceInfo(handle: handle, registryID: UInt64(handle), usbDeviceRegistryID: usb, vendorID: vid, productID: pid,
                         manufacturer: "MfrX", product: product, serial: serial, usagePage: page, usage: usage, sequence: seq)
    }

    private func keypad(usb: UInt64, seq: Int, vid: Int = 1, pid: Int = 2, serial: String? = nil) -> [HIDInterfaceInfo] {
        [iface(UInt(usb), usb: usb, vid: vid, pid: pid, serial: serial, page: 1, usage: 6, seq: seq),
         iface(UInt(usb) + 1, usb: usb, vid: vid, pid: pid, serial: serial, page: 0xFF00, usage: 1, seq: seq + 1)]
    }

    private var mouse: [HIDInterfaceInfo] { [iface(70, usb: 700, vid: 9, pid: 9, product: "Mouse", page: 1, usage: 2, seq: 9)] }

    @Test func defaultFilterKeepsKeyboardPlusVendorOnly() {
        let devices = DeviceGrouping.group(keypad(usb: 100, seq: 0) + mouse)
        #expect(DeviceListing.list(devices, showAll: false).count == 1)
        #expect(DeviceListing.list(devices, showAll: true).count == 2)
    }

    @Test func filterDropsKeyboardOnlyDevice() {
        let keyboardOnly = [iface(50, usb: 500, page: 1, usage: 6, seq: 3)]
        #expect(DeviceListing.list(DeviceGrouping.group(keyboardOnly), showAll: false).isEmpty)
    }

    @Test func suggestsSayoDriverOnlyForItsVIDPID() {
        let sayo = DeviceIdentity(vendorID: 0x8089, productID: 0x0008)
        #expect(DriverCatalog.suggested(for: sayo)?.id == SayoDevice6x4F.driverID)
        #expect(DriverCatalog.suggested(for: DeviceIdentity(vendorID: 0x8089, productID: 0x0009)) == nil)
        #expect(DriverCatalog.suggested(for: DeviceIdentity(vendorID: 1, productID: 0x0008)) == nil)
        #expect(DriverCatalog.option(id: SayoDevice6x4F.driverID) == DriverCatalog.sayo6x4F)
        #expect(DriverCatalog.option(id: "unknown") == nil)
    }

    @Test func labelsInterfaces() {
        let devices = DeviceGrouping.group(keypad(usb: 100, seq: 0) + mouse)
        #expect(DeviceListing.interfacesText(for: devices[0]) == "키보드 0x01/0x06 · 벤더 0xFF00/0x01")
        #expect(DeviceListing.label(for: mouse[0]) == "기타 0x01/0x02")
    }

    @Test func countsSameIdentityDevices() {
        let withSerial = DeviceGrouping.group(keypad(usb: 100, seq: 0, serial: "A") + keypad(usb: 200, seq: 2, serial: "B"))
        #expect(DeviceListing.sameIdentityCount(as: withSerial[0], in: withSerial) == 1)  // 시리얼이 달라 구분됨
        let noSerial = DeviceGrouping.group(keypad(usb: 100, seq: 0) + keypad(usb: 200, seq: 2))
        #expect(DeviceListing.sameIdentityCount(as: noSerial[0], in: noSerial) == 2)  // 구분할 수 없음(7장)
    }
}
