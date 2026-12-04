import Foundation

/// A liveprog script parameter, declared in the script's header the way RootlessJamesDSP reads them:
/// `name:default<min,max[,step]>Label`, or with choices, `name:default<min,max,step{A,B,C}>Label`.
/// Its current value is the script's first `name = number;` assignment.
public struct LiveprogParam: Equatable, Sendable, Identifiable {
    public let name: String
    public let label: String
    public let defaultValue: Double?
    public let range: ClosedRange<Double>
    public let step: Double?
    /// Names for the values min, min+step, ... when the header lists them; empty otherwise.
    public let choices: [String]
    /// Nil when the script has no `name = number;` to change.
    public var value: Double?
    public var id: String { name }

    /// Written as a whole number when the step is whole, otherwise with two decimals (as Rootless).
    public var decimals: Int { step.map { $0 == $0.rounded() ? 0 : 2 } ?? 2 }
}

public enum LiveprogParams {
    private static let definition = try! NSRegularExpression(
        pattern: #"^\s*(\w+):(-?\d+\.?\d*)?<(-?\d+\.?\d*),(-?\d+\.?\d*),?(-?\d+\.?\d*)?(?:\{([^}]*)\})?>(.*)$"#)

    public static func parse(_ script: String) -> [LiveprogParam] {
        var params: [LiveprogParam] = []
        for line in script.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init) {
            let ns = line as NSString
            guard let m = definition.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { continue }
            func group(_ i: Int) -> String? { m.range(at: i).location == NSNotFound ? nil : ns.substring(with: m.range(at: i)) }
            guard let name = group(1), !params.contains(where: { $0.name == name }),
                  let lo = group(3).flatMap(Double.init), let hi = group(4).flatMap(Double.init), lo < hi else { continue }
            let choices = group(6).map { $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } } ?? []
            let label = (group(7) ?? "").trimmingCharacters(in: .whitespaces)
            params.append(LiveprogParam(name: name, label: label.isEmpty ? name : label, defaultValue: group(2).flatMap(Double.init),
                                        range: lo...hi, step: group(5).flatMap(Double.init).flatMap { $0 > 0 ? $0 : nil }
                                            ?? (choices.isEmpty ? nil : 1),
                                        choices: choices, value: current(name, in: script)))
        }
        return params
    }

    /// The script with `name`'s first assignment set to `value`, or nil if it has none.
    public static func setting(_ param: LiveprogParam, to value: Double, in script: String) -> String? {
        let ns = script as NSString
        guard let m = assignment(param.name).firstMatch(in: script, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return ns.replacingCharacters(in: m.range(at: 1), with: format(value, decimals: param.decimals))
    }

    public static func format(_ value: Double, decimals: Int) -> String {
        String(format: "%.\(decimals)f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    private static func current(_ name: String, in script: String) -> Double? {
        let ns = script as NSString
        guard let m = assignment(name).firstMatch(in: script, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return Double(ns.substring(with: m.range(at: 1)))
    }

    /// `name = number;`, with `name` as a whole word, so `bass` never matches `xbass` or `a.bass`.
    private static func assignment(_ name: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: #"(?<![\w.])"# + NSRegularExpression.escapedPattern(for: name) + #"\s*=\s*(-?\d+\.?\d*)\s*;"#)
    }
}
