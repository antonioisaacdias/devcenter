import Foundation

/// Reads CPU die temperature through the private `IOHIDEventSystemClient` API (Apple Silicon).
///
/// This is the only file allowed to use private API. Every symbol is resolved with `dlsym`,
/// and any failure returns `nil` so the UI shows "—" instead of crashing. Intel Macs and
/// future macOS versions that change the API also end up as `nil`.
final class ThermalSampler {
    private typealias CreateClient = @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
    private typealias SetMatching = @convention(c) (AnyObject, CFDictionary) -> Int32
    private typealias CopyServices = @convention(c) (AnyObject) -> Unmanaged<CFArray>?
    private typealias CopyProperty = @convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?
    private typealias CopyEvent = @convention(c) (AnyObject, Int64, Int32, Int64) -> Unmanaged<AnyObject>?
    private typealias GetFloatValue = @convention(c) (AnyObject, Int32) -> Double

    private struct Functions {
        let copyProperty: CopyProperty
        let copyEvent: CopyEvent
        let getFloatValue: GetFloatValue
    }

    /// Vendor-defined usage page and usage of temperature sensors.
    private static let sensorUsagePage = 0xff00
    private static let sensorUsage = 5
    private static let temperatureEventType: Int64 = 15
    private static let temperatureField = Int32(15 << 16)
    /// Readings outside this range are sensor noise (one sensor reports -9201 °C).
    private static let plausibleCelsius = 1.0...150.0

    private let functions: Functions?
    /// Services stop answering once their client is released, so the client is kept alive.
    private let client: AnyObject?
    private let services: [AnyObject]

    init() {
        guard let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW),
              let createClient: CreateClient = Self.symbol("IOHIDEventSystemClientCreate", in: handle),
              let setMatching: SetMatching = Self.symbol("IOHIDEventSystemClientSetMatching", in: handle),
              let copyServices: CopyServices = Self.symbol("IOHIDEventSystemClientCopyServices", in: handle),
              let copyProperty: CopyProperty = Self.symbol("IOHIDServiceClientCopyProperty", in: handle),
              let copyEvent: CopyEvent = Self.symbol("IOHIDServiceClientCopyEvent", in: handle),
              let getFloatValue: GetFloatValue = Self.symbol("IOHIDEventGetFloatValue", in: handle),
              let client = createClient(kCFAllocatorDefault)?.takeRetainedValue()
        else {
            functions = nil
            self.client = nil
            services = []
            return
        }
        let matching = ["PrimaryUsagePage": Self.sensorUsagePage, "PrimaryUsage": Self.sensorUsage] as CFDictionary
        _ = setMatching(client, matching)
        let allServices = (copyServices(client)?.takeRetainedValue() as? [AnyObject]) ?? []
        let resolved = Functions(copyProperty: copyProperty, copyEvent: copyEvent, getFloatValue: getFloatValue)
        functions = resolved
        self.client = client
        services = allServices.filter { Self.isCPUDieSensor($0, functions: resolved) }
    }

    /// Average temperature of the CPU die sensors, in °C.
    func sample() -> Double? {
        guard let functions, !services.isEmpty else {
            return nil
        }
        let readings = services.compactMap { service -> Double? in
            guard let event = functions.copyEvent(service, Self.temperatureEventType, 0, 0)?.takeRetainedValue() else {
                return nil
            }
            let value = functions.getFloatValue(event, Self.temperatureField)
            guard Self.plausibleCelsius.contains(value) else {
                return nil
            }
            return value
        }
        guard !readings.isEmpty else {
            return nil
        }
        return readings.reduce(0, +) / Double(readings.count)
    }

    /// CPU die sensors are named "PMU tdie…" on Apple Silicon.
    private static func isCPUDieSensor(_ service: AnyObject, functions: Functions) -> Bool {
        guard let product = functions.copyProperty(service, "Product" as CFString)?.takeRetainedValue() as? String else {
            return false
        }
        return product.contains("tdie")
    }

    private static func symbol<T>(_ name: String, in handle: UnsafeMutableRawPointer) -> T? {
        guard let pointer = dlsym(handle, name) else {
            return nil
        }
        return unsafeBitCast(pointer, to: T.self)
    }
}
