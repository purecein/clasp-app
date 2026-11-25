//
//  DeviceModelsTests.swift
//  ClaspDeviceTests
//

import Testing
@testable import ClaspDevice

/// 값은 장치 프로토콜 바이트가 아니라 기호적 정수·문자열이다(사전 확인 데이터 규칙과 무관).
struct DeviceModelsTests {
    private func iface(
        _ handle: UInt, registry: UInt64, usb: UInt64? = nil, location: Int? = nil,
        vid: Int = 1, pid: Int = 2, product: String? = "ProdX", serial: String? = nil,
        page: Int, usage: Int, events: [UInt64] = [], seq: Int
    ) -> HIDInterfaceInfo {
        HIDInterfaceInfo(
            handle: handle, registryID: registry, usbDeviceRegistryID: usb, locationID: location,
            vendorID: vid, productID: pid, manufacturer: "MfrX", product: product, serial: serial,
            usagePage: page, usage: usage, eventServiceIDs: events, sequence: seq)
    }

    // 장치 하나: USB 장치 900 아래 키보드(0x01/6) + 벤더(0xFF00/1)
    private func deviceX(usb: UInt64 = 900, base: UInt64 = 100, seq: Int = 0, serial: String? = nil) -> [HIDInterfaceInfo] {
        [
            iface(UInt(base), registry: base, usb: usb, location: 7, serial: serial, page: 1, usage: 6, events: [base + 10], seq: seq),
            iface(UInt(base + 1), registry: base + 1, usb: usb, location: 7, serial: serial, page: 0xFF00, usage: 1, events: [base + 12], seq: seq + 1),
        ]
    }

    @Test func groupsInterfacesByUSBHostDevice() {
        let mouse = iface(5, registry: 50, usb: 800, vid: 9, pid: 9, product: "Mouse", page: 1, usage: 2, seq: 2)
        let devices = DeviceGrouping.group(deviceX() + [mouse])
        #expect(devices.count == 2)
        #expect(devices[0].key == .usbDevice(900))
        #expect(devices[0].interfaces.count == 2)
        #expect(devices[1].key == .usbDevice(800))
    }

    @Test func fallsBackToLocationThenSingle() {
        let a = iface(1, registry: 10, location: 7, page: 1, usage: 6, seq: 0)
        let b = iface(2, registry: 11, location: 7, page: 0xFF00, usage: 1, seq: 1)
        let c = iface(3, registry: 12, page: 0xFF00, usage: 1, seq: 2)
        let devices = DeviceGrouping.group([a, b, c])
        #expect(devices.count == 2)
        #expect(devices[0].key == .location(vendorID: 1, productID: 2, locationID: 7))
        #expect(devices[0].interfaces.count == 2)
        #expect(devices[1].key == .single(12))
    }

    @Test func sameVIDPIDOnDifferentUSBDevicesAreSeparated() {
        let devices = DeviceGrouping.group(deviceX(usb: 900, base: 100, seq: 0) + deviceX(usb: 901, base: 200, seq: 2))
        #expect(devices.count == 2)
    }

    @Test func defaultFilterNeedsKeyboardAndVendorDefinedInterface() {
        let full = DeviceGrouping.group(deviceX())[0]
        #expect(full.isDefaultCandidate)
        let keyboardOnly = DeviceGrouping.group([iface(1, registry: 1, usb: 1, page: 1, usage: 6, seq: 0)])[0]
        #expect(!keyboardOnly.isDefaultCandidate)
        let vendorOnly = DeviceGrouping.group([iface(1, registry: 1, usb: 1, page: 0xFF11, usage: 2, seq: 0)])[0]
        #expect(!vendorOnly.isDefaultCandidate)
        #expect(vendorOnly.vendorInterface != nil)
        let mouseAndVendor = DeviceGrouping.group([
            iface(1, registry: 1, usb: 1, page: 1, usage: 2, seq: 0),
            iface(2, registry: 2, usb: 1, page: 0xFF00, usage: 1, seq: 1),
        ])[0]
        #expect(!mouseAndVendor.isDefaultCandidate)
    }

    @Test func identityTakesSerialFromAnyReportingInterface() {
        let infos = [
            iface(1, registry: 1, usb: 1, serial: nil, page: 1, usage: 6, seq: 0),
            iface(2, registry: 2, usb: 1, serial: "S1", page: 0xFF00, usage: 1, seq: 1),
        ]
        #expect(DeviceGrouping.group(infos)[0].identity.serial == "S1")
        let none = [iface(1, registry: 1, usb: 1, serial: "", page: 1, usage: 6, seq: 0)]
        #expect(DeviceGrouping.group(none)[0].identity.serial == nil)
    }

    @Test func matchUsesSerialWhenStored() {
        let stored = DeviceIdentity(vendorID: 1, productID: 2, product: "ProdX", serial: "S1")
        #expect(stored.matches(DeviceIdentity(vendorID: 1, productID: 2, product: "Other", serial: "S1")))
        #expect(!stored.matches(DeviceIdentity(vendorID: 1, productID: 2, product: "ProdX", serial: "S2")))
        #expect(!stored.matches(DeviceIdentity(vendorID: 1, productID: 2, product: "ProdX", serial: nil)))
        #expect(!stored.matches(DeviceIdentity(vendorID: 9, productID: 2, product: "ProdX", serial: "S1")))
        #expect(!stored.matches(DeviceIdentity(vendorID: 1, productID: 9, product: "ProdX", serial: "S1")))
    }

    @Test func matchUsesProductNameWhenNoSerialStored() {
        let stored = DeviceIdentity(vendorID: 1, productID: 2, product: "ProdX", serial: nil)
        #expect(stored.matches(DeviceIdentity(vendorID: 1, productID: 2, product: "ProdX", serial: "AnySerial")))
        #expect(!stored.matches(DeviceIdentity(vendorID: 1, productID: 2, product: "ProdY", serial: nil)))
    }

    @Test func resolveReturnsNilWhenNotConnectedOrNoMatchStored() {
        let devices = DeviceGrouping.group(deviceX())
        let stored = DeviceIdentity(vendorID: 1, productID: 2, product: "Nope")
        #expect(DeviceMatching.resolve(match: stored, among: devices) == DeviceResolution(selected: nil, matchCount: 0))
        #expect(DeviceMatching.resolve(match: nil, among: devices).selected == nil)
        #expect(DeviceMatching.resolve(match: stored, among: []).selected == nil)
    }

    @Test func twoIdenticalDevicesSelectFirstRecognizedAndWarn() {
        let devices = DeviceGrouping.group(deviceX(usb: 901, base: 200, seq: 5) + deviceX(usb: 900, base: 100, seq: 0))
        let stored = DeviceIdentity(vendorID: 1, productID: 2, product: "ProdX")
        let r = DeviceMatching.resolve(match: stored, among: devices)
        #expect(r.matchCount == 2)
        #expect(r.hasDuplicates)
        #expect(r.selected?.key == .usbDevice(900))  // sequence가 작은(먼저 인식된) 장치
    }

    @Test func serialDistinguishesOtherwiseIdenticalDevices() {
        let devices = DeviceGrouping.group(
            deviceX(usb: 900, base: 100, seq: 0, serial: "A") + deviceX(usb: 901, base: 200, seq: 2, serial: "B"))
        let stored = DeviceIdentity(vendorID: 1, productID: 2, product: "ProdX", serial: "B")
        let r = DeviceMatching.resolve(match: stored, among: devices)
        #expect(r.matchCount == 1)
        #expect(r.selected?.key == .usbDevice(901))
    }

    @Test func registryIDsMapKeyboardToAAndVendorToB() {
        let device = DeviceGrouping.group(deviceX())[0]
        let ids = DeviceMatching.registryIDs(for: device)
        #expect(ids.a == InterfaceIDs(device: 100, eventServices: [110]))
        #expect(ids.b == InterfaceIDs(device: 101, eventServices: [112]))
        #expect(DeviceMatching.registryIDs(for: nil).isEmpty)
    }

    @Test func registryIDsOfOtherDeviceAreNotIncluded() {
        // 선택 장치의 ID만 EventSuppressor에 간다(D11): 다른 장치(200번대)의 이벤트 서비스는 들어가지 않는다.
        let devices = DeviceGrouping.group(deviceX(usb: 900, base: 100, seq: 0) + deviceX(usb: 901, base: 200, seq: 2))
        let ids = DeviceMatching.registryIDs(for: devices[0])
        #expect(!ids.a.eventServices.contains(210))
        #expect(!ids.b.eventServices.contains(212))
    }
}
