import Foundation

/// Datas comemorativas, sempre pela data, hora e fuso do aparelho do jogador.
nonisolated enum Holiday: String {
    case christmas, newYear, easter

    /// Bônus de moedas por peixe durante a festa.
    static let coinBonus = 1.5
    static let giftCoins = 100

    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .autoupdatingCurrent
        return c
    }

    /// Natal: 20 a 26/12. Réveillon: 31/12 a partir das 18h e 1/1. Páscoa: Sexta-feira Santa a domingo.
    static func active(at date: Date = .now) -> Holiday? {
        let cal = calendar
        let c = cal.dateComponents([.year, .month, .day, .hour], from: date)
        guard let y = c.year, let m = c.month, let d = c.day, let h = c.hour else { return nil }
        if m == 12, (20...26).contains(d) { return .christmas }
        if (m == 12 && d == 31 && h >= 18) || (m == 1 && d == 1) { return .newYear }
        if let sunday = easterSunday(y),
           let days = cal.dateComponents([.day], from: cal.startOfDay(for: date), to: sunday).day,
           (0...2).contains(days) { return .easter }
        return nil
    }

    /// Domingo de Páscoa no calendário gregoriano (algoritmo de Computus).
    static func easterSunday(_ year: Int) -> Date? {
        let a = year % 19, b = year / 100, c = year % 100
        let d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let n = h + l - 7 * m + 114
        return calendar.date(from: DateComponents(year: year, month: n / 31, day: n % 31 + 1))
    }

    /// Texto da contagem regressiva na noite de 31/12.
    static func countdown(at date: Date) -> String? {
        let cal = calendar
        let c = cal.dateComponents([.year, .month, .day], from: date)
        guard c.month == 12, c.day == 31, let y = c.year,
              let midnight = cal.date(from: DateComponents(year: y + 1, month: 1, day: 1)) else { return nil }
        let minutes = max(1, Int(midnight.timeIntervalSince(date) / 60))
        return "Virada em \(minutes / 60)h \(minutes % 60)min"
    }

    static func dayKey(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    var greeting: String {
        switch self {
        case .christmas: "Feliz Natal!"
        case .newYear: "Feliz Ano Novo!"
        case .easter: "Feliz Páscoa!"
        }
    }
    var symbol: String {
        switch self {
        case .christmas: "gift.fill"
        case .newYear: "sparkles"
        case .easter: "hare.fill"
        }
    }
    var track: String {
        switch self {
        case .christmas: "tema_natal"
        case .newYear: "tema_reveillon"
        case .easter: "tema_pascoa"
        }
    }
}
