import Foundation
import Darwin

struct ScanResult {
    var findings: [String] = []
    var errors: [String] = []
}

protocol MalwareCheck: Sendable {
    func scan(home: URL, applications: URL) -> ScanResult
}

struct LawfulRAT: MalwareCheck {
    private let marker = "com.apple.updateservice"

    func scan(home: URL, applications: URL) -> ScanResult {
        var result = ScanResult()
        let paths = [
            "Library/Application Support/\(marker)",
            "Library/LaunchAgents/\(marker).plist",
            "Library/LaunchAgents/\(marker).repair.plist",
            "Library/Updates/.kls",
            "Library/Updates/.klh.lock"
        ]
        for path in paths {
            let url = home.appendingPathComponent(path)
            if metadata(url, result: &result) != nil {
                result.findings.append("~/\(path)")
            }
        }

        for path in [".zshrc", ".githooks/post-checkout", ".githooks/pre-commit", ".githooks/post-merge"] {
            if let content = read(home.appendingPathComponent(path), result: &result),
               content.range(of: Data(marker.utf8)) != nil {
                result.findings.append(l10n("markerFound", path, marker))
            }
        }

        for directory in [applications, home.appendingPathComponent("Applications")] {
            let helper = directory.appendingPathComponent(
                "SystemInstall.app/Contents/Resources/klh.app/Contents/MacOS/klh"
            )
            if metadata(helper, result: &result) != nil {
                result.findings.append(helper.path)
            }
        }
        return result
    }

    private func metadata(_ url: URL, result: inout ScanResult) -> stat? {
        var info = stat()
        if lstat(url.path, &info) == 0 { return info }
        let error = errno
        if error != ENOENT && error != ENOTDIR {
            result.errors.append(l10n("posixError", url.path, error))
        }
        return nil
    }

    private func read(_ url: URL, result: inout ScanResult) -> Data? {
        guard metadata(url, result: &result) != nil else { return nil }
        let descriptor = open(url.path, O_RDONLY | O_NONBLOCK | O_CLOEXEC)
        guard descriptor >= 0 else {
            let error = errno
            result.errors.append(l10n("posixError", url.path, error))
            return nil
        }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        var info = stat()
        let limit = 1_048_576
        guard fstat(descriptor, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
              info.st_size <= limit else {
            result.errors.append(l10n("invalidFile", url.path))
            return nil
        }
        do {
            let data = try handle.read(upToCount: limit + 1) ?? Data()
            if data.count <= limit { return data }
            result.errors.append(l10n("fileTooLarge", url.path))
        } catch {
            result.errors.append("\(url.path) — \(error.localizedDescription)")
        }
        return nil
    }
}
