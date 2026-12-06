import Foundation

public struct UnitConversion: Equatable, Sendable {
    public let value: Double
    public let text: String
    public let detail: String
    public let copyText: String
    public let family: String
    public let baseValue: Double
    public let fromUnit: String
    public let toUnit: String
}

/// Offline unit converter across 8 families (length, mass, data, duration, speed, volume, area, temperature).
public enum UnitsEngine {
    private struct LinearFamily {
        let name: String
        let units: [String: Double]
    }

    private static let linearFamilies: [LinearFamily] = [
        LinearFamily(name: "length", units: [
            "m": 1, "meter": 1, "meters": 1, "metre": 1, "metres": 1, "metro": 1, "metri": 1,
            "km": 1000, "kilometer": 1000, "kilometers": 1000, "kilometre": 1000, "kilometres": 1000, "chilometro": 1000, "chilometri": 1000,
            "dm": 0.1, "cm": 0.01, "centimeter": 0.01, "centimeters": 0.01, "centimetro": 0.01, "centimetri": 0.01,
            "mm": 0.001, "millimeter": 0.001, "millimeters": 0.001, "millimetro": 0.001, "millimetri": 0.001,
            "um": 1e-6, "micron": 1e-6, "nm": 1e-9,
            "mi": 1609.344, "mile": 1609.344, "miles": 1609.344, "miglio": 1609.344, "miglia": 1609.344,
            "yd": 0.9144, "yard": 0.9144, "yards": 0.9144, "iarda": 0.9144, "iarde": 0.9144,
            "ft": 0.3048, "foot": 0.3048, "feet": 0.3048, "piede": 0.3048, "piedi": 0.3048,
            "in": 0.0254, "inch": 0.0254, "inches": 0.0254, "pollice": 0.0254, "pollici": 0.0254,
            "nmi": 1852, "ly": 9.4607304725808e15, "au": 1.495978707e11
        ]),
        LinearFamily(name: "mass", units: [
            "kg": 1, "kilo": 1, "kilos": 1, "kilogram": 1, "kilograms": 1, "chilo": 1, "chili": 1, "chilogrammo": 1, "chilogrammi": 1,
            "g": 0.001, "gram": 0.001, "grams": 0.001, "grammo": 0.001, "grammi": 0.001,
            "mg": 1e-6, "ug": 1e-9,
            "t": 1000, "tonne": 1000, "tonnes": 1000, "ton": 1000, "tonnellata": 1000, "tonnellate": 1000,
            "lb": 0.45359237, "lbs": 0.45359237, "pound": 0.45359237, "pounds": 0.45359237, "libbra": 0.45359237, "libbre": 0.45359237,
            "oz": 0.028349523125, "ounce": 0.028349523125, "ounces": 0.028349523125, "oncia": 0.028349523125, "once": 0.028349523125,
            "st": 6.35029318, "stone": 6.35029318
        ]),
        LinearFamily(name: "data", units: [
            "b": 1, "byte": 1, "bytes": 1,
            "bit": 0.125, "bits": 0.125,
            "kb": 1e3, "mb": 1e6, "gb": 1e9, "tb": 1e12, "pb": 1e15,
            "kib": 1024, "mib": 1048576, "gib": 1073741824, "tib": 1099511627776, "pib": 1125899906842624,
            "kbit": 125, "mbit": 125000, "gbit": 125000000
        ]),
        LinearFamily(name: "duration", units: [
            "ms": 0.001, "s": 1, "sec": 1, "secs": 1, "second": 1, "seconds": 1, "secondo": 1, "secondi": 1,
            "min": 60, "mins": 60, "minute": 60, "minutes": 60, "minuto": 60, "minuti": 60,
            "h": 3600, "hr": 3600, "hrs": 3600, "hour": 3600, "hours": 3600, "ora": 3600, "ore": 3600,
            "d": 86400, "day": 86400, "days": 86400, "giorno": 86400, "giorni": 86400,
            "week": 604800, "weeks": 604800, "settimana": 604800, "settimane": 604800,
            "month": 2629800, "months": 2629800, "mese": 2629800, "mesi": 2629800,
            "year": 31557600, "years": 31557600, "anno": 31557600, "anni": 31557600
        ]),
        LinearFamily(name: "speed", units: [
            "m/s": 1, "mps": 1,
            "km/h": 0.2777777777777778, "kmh": 0.2777777777777778, "kph": 0.2777777777777778,
            "mph": 0.44704, "mi/h": 0.44704,
            "kn": 0.5144444444444445, "knot": 0.5144444444444445, "knots": 0.5144444444444445, "nodo": 0.5144444444444445, "nodi": 0.5144444444444445,
            "ft/s": 0.3048
        ]),
        LinearFamily(name: "volume", units: [
            "l": 1, "liter": 1, "liters": 1, "litre": 1, "litres": 1, "litro": 1, "litri": 1,
            "ml": 0.001, "cl": 0.01, "dl": 0.1,
            "m3": 1000, "cm3": 0.001,
            "gal": 3.785411784, "gallon": 3.785411784, "gallons": 3.785411784, "gallone": 3.785411784, "galloni": 3.785411784,
            "qt": 0.946352946, "quart": 0.946352946, "quarts": 0.946352946,
            "pt": 0.473176473, "pint": 0.473176473, "pints": 0.473176473, "pinta": 0.473176473, "pinte": 0.473176473,
            "cup": 0.2365882365, "cups": 0.2365882365, "tazza": 0.2365882365, "tazze": 0.2365882365,
            "floz": 0.0295735295625, "fl-oz": 0.0295735295625
        ]),
        LinearFamily(name: "area", units: [
            "m2": 1, "sqm": 1, "mq": 1, "km2": 1e6, "sqkm": 1e6, "cm2": 1e-4,
            "ha": 10000, "hectare": 10000, "hectares": 10000, "ettaro": 10000, "ettari": 10000,
            "acre": 4046.8564224, "acres": 4046.8564224, "acro": 4046.8564224, "acri": 4046.8564224,
            "sqft": 0.09290304, "ft2": 0.09290304,
            "sqmi": 2589988.110336, "mi2": 2589988.110336
        ])
    ]

    private static let tempUnits: Set<String> = ["c", "celsius", "f", "fahrenheit", "k", "kelvin"]

    private static let displayNames: [String: String] = [
        "meter": "m", "meters": "m", "metre": "m", "metres": "m", "metro": "m", "metri": "m",
        "kilometer": "km", "kilometers": "km", "kilometre": "km", "kilometres": "km", "chilometro": "km", "chilometri": "km",
        "centimeter": "cm", "centimeters": "cm", "centimetro": "cm", "centimetri": "cm",
        "millimeter": "mm", "millimeters": "mm", "millimetro": "mm", "millimetri": "mm",
        "mile": "mi", "miles": "mi", "miglio": "mi", "miglia": "mi",
        "yard": "yd", "yards": "yd", "iarda": "yd", "iarde": "yd",
        "foot": "ft", "feet": "ft", "piede": "ft", "piedi": "ft",
        "inch": "in", "inches": "in", "pollice": "in", "pollici": "in",
        "kilo": "kg", "kilos": "kg", "kilogram": "kg", "kilograms": "kg", "chilo": "kg", "chili": "kg", "chilogrammo": "kg", "chilogrammi": "kg",
        "gram": "g", "grams": "g", "grammo": "g", "grammi": "g",
        "tonne": "t", "tonnes": "t", "ton": "t", "tonnellata": "t", "tonnellate": "t",
        "lbs": "lb", "pound": "lb", "pounds": "lb", "libbra": "lb", "libbre": "lb",
        "ounce": "oz", "ounces": "oz", "oncia": "oz", "once": "oz",
        "stone": "st", "byte": "B", "bytes": "B", "b": "B",
        "bit": "bit", "bits": "bit",
        "kb": "kB", "mb": "MB", "gb": "GB", "tb": "TB", "pb": "PB",
        "kib": "KiB", "mib": "MiB", "gib": "GiB", "tib": "TiB", "pib": "PiB",
        "sec": "s", "secs": "s", "second": "s", "seconds": "s", "secondo": "s", "secondi": "s",
        "mins": "min", "minute": "min", "minutes": "min", "minuto": "min", "minuti": "min",
        "hr": "h", "hrs": "h", "hour": "h", "hours": "h", "ora": "h", "ore": "h",
        "day": "d", "days": "d", "giorno": "d", "giorni": "d",
        "weeks": "sett.", "week": "sett.", "settimana": "sett.", "settimane": "sett.",
        "months": "mesi", "month": "mese", "mesi": "mesi",
        "years": "anni", "year": "anno", "anni": "anni",
        "mps": "m/s", "kmh": "km/h", "kph": "km/h", "knot": "kn", "knots": "kn", "nodo": "kn", "nodi": "kn",
        "liter": "l", "liters": "l", "litre": "l", "litres": "l", "litro": "l", "litri": "l",
        "gallon": "gal", "gallons": "gal", "gallone": "gal", "galloni": "gal",
        "quart": "qt", "quarts": "qt",
        "pint": "pt", "pints": "pt", "pinta": "pt", "pinte": "pt",
        "cups": "cup", "tazza": "cup", "tazze": "cup", "fl-oz": "fl oz", "floz": "fl oz",
        "celsius": "°C", "c": "°C", "fahrenheit": "°F", "f": "°F", "kelvin": "K", "k": "K",
        "hectare": "ha", "hectares": "ha", "ettaro": "ha", "ettari": "ha",
        "acres": "acre", "acro": "acre", "acri": "acre",
        "sqm": "m²", "m2": "m²", "mq": "m²", "km2": "km²", "sqkm": "km²", "cm2": "cm²",
        "sqft": "ft²", "ft2": "ft²", "sqmi": "mi²", "mi2": "mi²", "m3": "m³", "cm3": "cm³"
    ]

    private static let relatedKeys: [String: [String]] = [
        "length": ["m", "km", "cm", "mm", "mi", "yd", "ft", "in"],
        "mass": ["kg", "g", "lb", "oz", "st", "t"],
        "data": ["b", "kb", "mb", "gb", "tb", "kib", "mib", "gib", "bit"],
        "duration": ["s", "min", "h", "d", "week", "ms"],
        "speed": ["km/h", "m/s", "mph", "kn", "ft/s"],
        "volume": ["l", "ml", "gal", "qt", "pt", "cup", "floz"],
        "area": ["m2", "km2", "ha", "acre", "sqft", "sqmi"],
        "temperature": ["c", "f", "k"]
    ]

    public static func display(_ unit: String) -> String {
        displayNames[unit] ?? unit
    }

    public static func formatNumber(_ n: Double) -> String {
        guard n.isFinite else { return "" }
        let cleaned = n == 0 ? 0.0 : n
        let magnitude = abs(cleaned)
        if magnitude > 0 && magnitude < 0.000001 {
            return String(format: "%.6g", cleaned)
        }
        let digits = magnitude >= 100 ? 2 : (magnitude >= 1 ? 4 : 6)
        let factor = pow(10.0, Double(digits))
        let rounded = (cleaned * factor).rounded() / factor
        let str: String
        if rounded == rounded.rounded() && abs(rounded) < 1e15 {
            str = String(format: "%.0f", rounded)
        } else {
            var s = String(format: "%.\(digits)f", rounded)
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
            str = s
        }
        let parts = str.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        let intPart = addSpaces(String(parts[0]))
        return parts.count == 2 ? "\(intPart).\(parts[1])" : intPart
    }

    private static func addSpaces(_ intStr: String) -> String {
        let neg = intStr.hasPrefix("-")
        let digits = neg ? String(intStr.dropFirst()) : intStr
        guard digits.count > 3 else { return intStr }
        var out = ""
        let rem = digits.count % 3
        for (i, ch) in digits.enumerated() {
            if i > 0 && (i - rem) % 3 == 0 { out.append(" ") }
            out.append(ch)
        }
        return neg ? "-\(out)" : out
    }

    private static func tempToKelvin(_ value: Double, unit: String) -> Double {
        switch unit {
        case "c", "celsius": return value + 273.15
        case "f", "fahrenheit": return (value - 32.0) * 5.0 / 9.0 + 273.15
        default: return value
        }
    }

    private static func kelvinToTemp(_ k: Double, unit: String) -> Double {
        switch unit {
        case "c", "celsius": return k - 273.15
        case "f", "fahrenheit": return (k - 273.15) * 9.0 / 5.0 + 32.0
        default: return k
        }
    }

    public static func convert(_ src: String) -> UnitConversion? {
        let s = src.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !s.isEmpty else { return nil }
        guard let re = try? NSRegularExpression(
            pattern: #"^(-?\d+(?:[.,]\d+)?)\s*([a-z°µ][a-z0-9°µ/²³-]*)\s*(?:to|in|as|a|verso|->|→|=)\s*([a-z°µ][a-z0-9°µ/²³-]*)$"#
        ) else { return nil }
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }

        let amountStr = ns.substring(with: m.range(at: 1)).replacingOccurrences(of: ",", with: ".")
        guard let amount = Double(amountStr), amount.isFinite else { return nil }

        func cleanUnit(_ u: String) -> String {
            var r = u
            if r.hasPrefix("°") { r.removeFirst() }
            return r.replacingOccurrences(of: "²", with: "2")
                .replacingOccurrences(of: "³", with: "3")
                .replacingOccurrences(of: "µ", with: "u")
        }

        let from = cleanUnit(ns.substring(with: m.range(at: 2)))
        let to = cleanUnit(ns.substring(with: m.range(at: 3)))

        if tempUnits.contains(from) && tempUnits.contains(to) {
            let base = tempToKelvin(amount, unit: from)
            let out = kelvinToTemp(base, unit: to)
            guard out.isFinite else { return nil }
            let formatted = formatNumber(out)
            let text = "\(formatted) \(display(to))"
            return UnitConversion(
                value: out,
                text: text,
                detail: "\(formatNumber(amount)) \(display(from)) = \(text)",
                copyText: formatted.replacingOccurrences(of: " ", with: ""),
                family: "temperature",
                baseValue: base,
                fromUnit: from,
                toUnit: to
            )
        }

        for family in linearFamilies {
            if let fromFactor = family.units[from], let toFactor = family.units[to] {
                let base = amount * fromFactor
                let out = base / toFactor
                guard out.isFinite else { return nil }
                let formatted = formatNumber(out)
                let text = "\(formatted) \(display(to))"
                return UnitConversion(
                    value: out,
                    text: text,
                    detail: "\(formatNumber(amount)) \(display(from)) = \(text)",
                    copyText: formatted.replacingOccurrences(of: " ", with: ""),
                    family: family.name,
                    baseValue: base,
                    fromUnit: from,
                    toUnit: to
                )
            }
        }
        return nil
    }

    public static func related(_ conversion: UnitConversion, limit: Int = 5) -> [String] {
        guard let keys = relatedKeys[conversion.family] else { return [] }
        let shown: Set<String> = [display(conversion.fromUnit), display(conversion.toUnit)]
        var out: [String] = []

        if conversion.family == "temperature" {
            for k in keys where out.count < limit {
                let label = display(k)
                if shown.contains(label) { continue }
                let value = kelvinToTemp(conversion.baseValue, unit: k)
                guard value.isFinite else { continue }
                out.append("\(formatNumber(value)) \(label)")
            }
            return out
        }

        guard let family = linearFamilies.first(where: { $0.name == conversion.family }) else { return [] }
        for k in keys where out.count < limit {
            guard let factor = family.units[k] else { continue }
            let label = display(k)
            if shown.contains(label) { continue }
            let value = conversion.baseValue / factor
            let magnitude = abs(value)
            if !value.isFinite || (magnitude != 0 && (magnitude < 0.01 || magnitude >= 1e6)) { continue }
            out.append("\(formatNumber(value)) \(label)")
        }
        return out
    }
}
