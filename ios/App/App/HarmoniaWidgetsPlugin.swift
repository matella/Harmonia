import Capacitor
import Foundation
import WidgetKit

/// Native side of src/app/core/platform/widget-bridge.ts.
///
/// Stores the versioned widget snapshot in the shared App Group (read by the WidgetKit
/// extension), asks WidgetKit to reload timelines, and forwards the snapshot to the
/// Apple Watch with WatchConnectivity. The SQLite database stays the source of truth.
@objc(HarmoniaWidgetsPlugin)
public class HarmoniaWidgetsPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "HarmoniaWidgetsPlugin"
    public let jsName = "HarmoniaWidgets"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "writeSnapshot", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "reloadAll", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "canPinWidgets", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "pinWidget", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "buildInfo", returnType: CAPPluginReturnPromise),
    ]

    static let appGroup = "group.com.matella.harmonia"
    static let snapshotKey = "snapshot"
    static let supportedSchemaVersion = 1

    @objc func writeSnapshot(_ call: CAPPluginCall) {
        guard let json = call.getString("json"), Self.isSupported(json) else {
            call.reject("Invalid or unsupported widget snapshot")
            return
        }
        guard let defaults = UserDefaults(suiteName: Self.appGroup) else {
            call.reject("App Group \(Self.appGroup) is not configured")
            return
        }
        let unchanged = Self.contentFingerprint(defaults.string(forKey: Self.snapshotKey)) == Self.contentFingerprint(json)
        defaults.set(json, forKey: Self.snapshotKey)
        if !unchanged {
            WidgetCenter.shared.reloadAllTimelines()
            WatchBridge.shared.send(snapshot: json)
        }
        call.resolve()
    }

    @objc func reloadAll(_ call: CAPPluginCall) {
        WidgetCenter.shared.reloadAllTimelines()
        call.resolve()
    }

    /// iOS does not expose programmatic Home Screen widget pinning.
    @objc func canPinWidgets(_ call: CAPPluginCall) {
        call.resolve(["supported": false])
    }

    @objc func pinWidget(_ call: CAPPluginCall) {
        call.resolve(["pinned": false])
    }

    /// Whether this is a debug build, so usage events from test builds are flagged.
    @objc func buildInfo(_ call: CAPPluginCall) {
        #if DEBUG
        call.resolve(["debuggable": true])
        #else
        call.resolve(["debuggable": false])
        #endif
    }

    /// Minimal validation; the full contract is parsed by HarmoniaCore in the extensions.
    static func isSupported(_ json: String) -> Bool {
        guard let data = json.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let version = object["schemaVersion"] as? Int else { return false }
        return version == supportedSchemaVersion
    }

    /// Canonicalized JSON excluding `generatedAt` and `appearance` so cold starts with
    /// unchanged data do not burn WidgetKit reload budgets.
    static func contentFingerprint(_ json: String?) -> Data? {
        guard let data = json?.data(using: .utf8),
              var object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        object.removeValue(forKey: "generatedAt")
        object.removeValue(forKey: "appearance")
        return try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }
}
