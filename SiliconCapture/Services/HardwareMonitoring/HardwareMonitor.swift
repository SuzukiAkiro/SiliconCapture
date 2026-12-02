// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation
import Metal
import RealityKit
import Darwin

struct HardwareSnapshot: Codable, Sendable {
    var cpu: String
    var cores: Int
    var gpu: String
    var memoryBytes: UInt64
    var residentBytes: UInt64
    var freeDiskBytes: Int64?
    var thermal: String
    var objectCaptureSupported: Bool
    var maximumImages: Int
    var maximumImageDimension: Int
    var system: String

    var report: String {
        """
        Silicon Capture — diagnostics
        System: \(system)
        CPU: \(cpu), \(cores) cores
        Metal: \(gpu)
        Unified memory: \(ByteCountFormatter.string(fromByteCount: Int64(memoryBytes), countStyle: .memory))
        App resident memory: \(ByteCountFormatter.string(fromByteCount: Int64(residentBytes), countStyle: .memory))
        Free disk: \(freeDiskBytes.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? "Unknown")
        Thermal: \(thermal)
        Object Capture: \(objectCaptureSupported ? "Supported" : "Unsupported")
        Object Capture input limits: \(maximumImages) images, \(maximumImageDimension) pixels
        """
    }
}

actor HardwareMonitor {
    func snapshot(at url: URL) -> HardwareSnapshot {
        let info = ProcessInfo.processInfo
        var size = 0
        sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0)
        var bytes = [CChar](repeating: 0, count: max(size, 1))
        _ = sysctlbyname("machdep.cpu.brand_string", &bytes, &size, nil, 0)
        var taskInfo = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let status = withUnsafeMutablePointer(to: &taskInfo) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        let thermal: String
        switch info.thermalState {
        case .nominal: thermal = "Nominal"
        case .fair: thermal = "Fair"
        case .serious: thermal = "Serious"
        case .critical: thermal = "Critical"
        @unknown default: thermal = "Unknown"
        }
        let resources = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        let supported = PhotogrammetrySession.isSupported
        return HardwareSnapshot(cpu: String(decoding: bytes.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self), cores: info.processorCount,
            gpu: MTLCreateSystemDefaultDevice()?.name ?? "Unavailable",
            memoryBytes: info.physicalMemory, residentBytes: status == KERN_SUCCESS ? taskInfo.resident_size : 0,
            freeDiskBytes: resources?.volumeAvailableCapacityForImportantUsage,
            thermal: thermal, objectCaptureSupported: supported,
            maximumImages: supported ? PhotogrammetrySession.limits.maximumNumberOfInputImages : 0,
            maximumImageDimension: supported ? PhotogrammetrySession.limits.maximumInputImageDimension : 0,
            system: info.operatingSystemVersionString)
    }
}
