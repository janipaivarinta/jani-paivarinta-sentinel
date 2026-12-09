import Foundation

func l10n(_ key: String, _ arguments: CVarArg...) -> String {
    let template = Bundle.main.localizedString(forKey: key, value: nil, table: nil)
    guard !arguments.isEmpty else { return template }
    return String(format: template, locale: .current, arguments: arguments)
}
