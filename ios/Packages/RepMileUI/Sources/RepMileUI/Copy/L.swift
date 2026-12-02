import CoachingPresentation
import Foundation

/// The copy table (Copy/copy.psv → <lang>.lproj/Localizable.strings). Engine codes map to copy; a code without copy shows nothing.
enum L {
    static func t(_ key: String) -> String { NSLocalizedString(key, bundle: .module, comment: "") }
    static func f(_ key: String, _ args: String...) -> String { String(format: t(key), arguments: args.map { $0 as CVarArg }) }
    /// The copy for `prefix.<code>`, or nil when the table has none (an unknown code is never shown raw).
    static func code(_ prefix: String, _ code: Code?) -> String? {
        guard let raw = code?.raw else { return nil }
        let key = prefix + "." + raw
        let s = t(key)
        return s == key ? nil : s
    }
    /// The bundle the copy lives in (tests read every localization's table through it).
    static var bundle: Bundle { .module }
    /// The localization the copy is read in (the bundle's choice for this device).
    static var localization: String { Bundle.module.preferredLocalizations.first ?? "pt-BR" }
    /// Whether every key has a real translation in `localization` (none is PENDING_TRANSLATION there, `PendingTranslation`).
    static func translated(_ keys: [String], in localization: String = L.localization) -> Bool {
        let pending = PendingTranslation.keys[localization] ?? []
        return keys.allSatisfy { !pending.contains($0) }
    }
}

/// Display formatting. Plan dates are plan-local days (`YYYY-MM-DD`), parsed and formatted in UTC so no device time zone shifts them.
enum Fmt {
    static var locale: Locale { Locale(identifier: Bundle.module.preferredLocalizations.first ?? "pt-BR") }
    static let utc = TimeZone(identifier: "UTC")!
    static var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = utc; c.firstWeekday = 2; return c }

    static func day(_ s: String) -> Date? {
        let f = DateFormatter(); f.calendar = calendar; f.timeZone = utc; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.date(from: s)
    }
    /// The device's local calendar day (used only where no plan-local day exists yet, e.g. onboarding). `timeZone` is for tests.
    static func deviceDay(_ d: Date, in timeZone: TimeZone = .current) -> String {
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.timeZone = timeZone; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }
    static func dayString(_ d: Date) -> String {
        let f = DateFormatter(); f.calendar = calendar; f.timeZone = utc; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }
    static func formatted(_ d: Date, _ template: String) -> String {
        let f = DateFormatter(); f.calendar = calendar; f.timeZone = utc; f.locale = locale
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: d).replacingOccurrences(of: ".", with: "")
    }
    /// "Quinta · 12 nov" (Figma form: the weekday without "-feira", the short date; English "Thursday · Nov 12").
    static func longDay(_ s: String) -> String {
        guard day(s) != nil else { return "" }
        return weekdayLong(s) + " · " + dayMonthShort(s)
    }
    /// "Quinta", "Domingo", "Thursday": the weekday name, "-feira" dropped in Portuguese, first letter capitalised.
    static func weekdayLong(_ s: String) -> String {
        guard let d = day(s) else { return "" }
        return formatted(d, "EEEE").replacingOccurrences(of: "-feira", with: "").capitalizedFirst
    }
    /// "Qui", "Thu".
    static func weekdayShort(_ s: String) -> String { day(s).map { formatted($0, "EEE").capitalized(with: locale) } ?? "" }
    /// "na sexta" style phrase is avoided (it is language specific): the weekday name alone.
    static func weekdayName(_ s: String) -> String { day(s).map { formatted($0, "EEEE") } ?? "" }
    /// "na sexta", "no sábado", "on Friday", "el viernes".
    static func onWeekday(_ s: String) -> String {
        guard let d = day(s) else { return "" }
        let name = formatted(d, "EEEE")
        switch locale.language.languageCode?.identifier {
        case "pt":
            let short = name.replacingOccurrences(of: "-feira", with: "")
            return (["sábado", "domingo"].contains(short) ? "no " : "na ") + short
        case "es": return "el " + name
        default: return "on " + name.capitalized(with: locale)
        }
    }
    static func dayNumber(_ s: String) -> String { day(s).map { formatted($0, "d") } ?? "" }
    static func shortDate(_ s: String) -> String { day(s).map { formatted($0, "d MMM") } ?? "" }
    /// "Qui, 12 nov" (Figma short form: no "de", no dots).
    /// The Figma short form in pt and es ("Qui, 12 nov", "Jue, 12 nov": no "de", no dots); English keeps its own order ("Thu, Nov 12").
    /// `loc` is for tests.
    static func weekdayAndDate(_ s: String, locale loc: Locale = locale) -> String {
        guard let d = day(s) else { return "" }
        func f(_ template: String) -> String {
            let f = DateFormatter(); f.calendar = calendar; f.timeZone = utc; f.locale = loc
            f.setLocalizedDateFormatFromTemplate(template)
            return f.string(from: d).replacingOccurrences(of: ".", with: "")
        }
        if loc.language.languageCode?.identifier == "en" { return f("EEE, MMM d") }
        let df = DateFormatter(); df.locale = loc
        let month = df.shortStandaloneMonthSymbols[calendar.component(.month, from: d) - 1].replacingOccurrences(of: ".", with: "")
        return f("EEE").capitalized(with: loc) + ", " + f("d") + " " + month.lowercased(with: loc)
    }
    /// An engine instant (ISO 8601, e.g. `hold.since`) as the device shows it: "ter, 17 nov · 08:00". Nil when it does not parse (then the
    /// screen shows no time rather than a made-up one). `timeZone` is for tests.
    /// The time of an engine instant when it falls on the device's today ("08:10"), else nil (Plano `598:2705` "hoje, às 8h10"; device time,
    /// as `instant`). `now` and `timeZone` are for tests.
    static func timeToday(_ iso: String, now: Date = Date(), in timeZone: TimeZone = .current) -> String? {
        let parser = ISO8601DateFormatter(); parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let d = parser.date(from: iso) ?? ISO8601DateFormatter().date(from: iso) else { return nil }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        guard cal.isDate(d, inSameDayAs: now) else { return nil }
        let f = DateFormatter(); f.calendar = cal; f.timeZone = timeZone; f.locale = locale
        f.setLocalizedDateFormatFromTemplate("jmm")
        return f.string(from: d)
    }
    /// "quarta, 22:10": a device instant's weekday ("-feira" dropped) and time, in the device's zone (`577:2074` last update).
    static func weekdayAndTime(_ d: Date, in timeZone: TimeZone = .current) -> String {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        func f(_ template: String) -> String {
            let f = DateFormatter(); f.calendar = cal; f.timeZone = timeZone; f.locale = locale
            f.setLocalizedDateFormatFromTemplate(template)
            return f.string(from: d)
        }
        return f("EEEE").replacingOccurrences(of: "-feira", with: "") + ", " + f("jmm")
    }
    static func instant(_ iso: String, in timeZone: TimeZone = .current) -> String? {
        let parser = ISO8601DateFormatter(); parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let d = parser.date(from: iso) ?? ISO8601DateFormatter().date(from: iso) else { return nil }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        func f(_ template: String) -> String {
            let f = DateFormatter(); f.calendar = cal; f.timeZone = timeZone; f.locale = locale
            f.setLocalizedDateFormatFromTemplate(template)
            return f.string(from: d).replacingOccurrences(of: ".", with: "")
        }
        return f("EEE, d MMM") + " · " + f("jmm")
    }

    static func number(_ v: Double, fraction: Int = 0) -> String {
        v.formatted(.number.precision(.fractionLength(0...fraction)).locale(locale))
    }
    static func minutes(_ v: Double) -> String { number(v.rounded()) }
    /// 2925 → "48:45"; 3725 → "1:02:05".
    static func clock(_ seconds: Double) -> String {
        let t = Int(seconds.rounded()); let h = t / 3600, m = (t % 3600) / 60, s = t % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
    static var usesMiles: Bool { locale.measurementSystem == .us }
    /// A pace band (s/km) in the locale's unit: "6:15–7:10 /km".
    static func paceBand(fast: Double, slow: Double) -> String {
        let k = usesMiles ? 1.609344 : 1
        return clock(fast * k) + "–" + clock(slow * k) + (usesMiles ? " /mi" : " /km")
    }
    static func distance(km: Double) -> String {
        usesMiles ? number(km / 1.609344, fraction: 1) + " mi" : number(km, fraction: 1) + " km"
    }
    static func rpe(_ r: [Double]?) -> String? {
        guard let r, let lo = r.first, let hi = r.last else { return nil }
        return lo == hi ? number(lo) : number(lo) + "–" + number(hi)
    }
}
