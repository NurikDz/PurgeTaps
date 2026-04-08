import Foundation

/// Resolves `Localizable.strings` explicitly. SwiftUI `Text("key")` does not use the table name and was
/// showing raw keys when the strings file was missing from the app bundle.
enum L10n {
    private static let table = "Localizable"

    static func tr(_ key: String) -> String {
        NSLocalizedString(key, tableName: table, bundle: .main, value: key, comment: "")
    }
}
