import os

/// Loggers shared by Core and the App, one category per area.
public enum Log {
    public static let subsystem = "local.devcenter"

    static let system = Logger(subsystem: subsystem, category: "System")
    static let process = Logger(subsystem: subsystem, category: "Process")
    static let containers = Logger(subsystem: subsystem, category: "Containers")
    static let diskCleanup = Logger(subsystem: subsystem, category: "DiskCleanup")
}
