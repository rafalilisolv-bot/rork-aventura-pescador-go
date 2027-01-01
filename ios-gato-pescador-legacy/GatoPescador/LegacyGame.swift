import Foundation
import CoreLocation
import UIKit

/// iOS 9 legacy runtime for iPhone 4s. Keeps core game rules; replaces SwiftUI/Observation/async.
final class GameStore {
    static let shared = GameStore()
    static let changedNotification = Notification.Name("GameStoreChanged")

    var counts: [String: Int] = [:]
    var progress = Progress()
    var wallet = Wallet()

    private let key = "fish_counts_v1"
    private let pkey = "progress_v1"
    private let wkey = "wallet_v1"

    private static let dayFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    init() {
        let defaults = UserDefaults.standard
        if let d = defaults.data(forKey: key), let c = (try? JSONSerialization.jsonObject(with: d)) as? [String: Int] { counts = c }
        if let d = defaults.data(forKey: pkey) { progress = Progress.fromData(d) }
        else { progress.total = counts.values.reduce(0, +) }
        if let d = defaults.data(forKey: wkey) { wallet = Wallet.fromData(d) }
        else { wallet.xp = FishSpecies.all.reduce(0) { $0 + (counts[$1.id] ?? 0) * $1.rarity.xp } }
        touchDay()
    }

    var level: Int { return Leveling.level(xp: wallet.xp) }
    var loadout: Loadout {
        let bait = Gear.get(wallet.bait)
        let usable = bait.pack == 0 || (wallet.baits[bait.id] ?? 0) > 0
        return Loadout(rod: Gear.get(wallet.rod), line: Gear.get(wallet.line), bait: usable ? bait : Gear.get("bait_pao"))
    }

    func wait(_ lake: Lake, now: Date = Date()) -> TimeInterval {
        let until = wallet.lakeUntil[lake.id]?.timeIntervalSince(now) ?? 0
        return max(0, until)
    }
    func caughtHere(_ lake: Lake) -> Int { return wallet.lakeCount[lake.id] ?? 0 }

    func buy(_ g: Gear) -> Bool {
        guard !g.premium, level >= g.level, wallet.coins >= g.price else { return false }
        wallet.coins -= g.price
        if g.pack > 0 { wallet.baits[g.id] = (wallet.baits[g.id] ?? 0) + g.pack }
        else if !wallet.owned.contains(g.id) { wallet.owned.append(g.id) }
        equip(g)
        return true
    }

    func equip(_ g: Gear) {
        switch g.kind {
        case .rod: wallet.rod = g.id
        case .line: wallet.line = g.id
        case .bait: wallet.bait = g.id
        }
        save()
    }
    func addCoins(_ n: Int) { wallet.coins += n; save() }

    private(set) var lastGiftDay: String = UserDefaults.standard.string(forKey: "holiday_gift_day") ?? ""
    func canOpenGift(now: Date = Date()) -> Bool { return Holiday.active(at: now) != nil && lastGiftDay != Holiday.dayKey(now) }
    func openGift(now: Date = Date()) {
        guard canOpenGift(now: now) else { return }
        lastGiftDay = Holiday.dayKey(now)
        UserDefaults.standard.set(lastGiftDay, forKey: "holiday_gift_day")
        addCoins(Holiday.giftCoins)
    }

    func useBait() {
        let b = loadout.bait
        guard b.pack > 0 else { return }
        wallet.baits[b.id] = (wallet.baits[b.id] ?? 1) - 1
        if (wallet.baits[b.id] ?? 0) <= 0 { wallet.bait = "bait_pao" }
        save()
    }

    var discovered: Int { return counts.values.filter { $0 > 0 }.count }

    func isUnlocked(_ s: FishSpecies) -> Bool {
        guard let m = s.mission else { return true }
        return progress.claimed.contains(m) || (counts[s.id] ?? 0) > 0
    }
    private func rollable(_ s: FishSpecies) -> Bool {
        guard let m = s.mission else { return true }
        return !s.grantOnly && progress.claimed.contains(m)
    }
    func canAppear(_ s: FishSpecies, in p: TimeOfDay) -> Bool { return rollable(s) && s.available(in: p) }

    static func isSongMinute(_ d: Date) -> Bool {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        let minute = c.minute ?? -1
        return c.hour == 18 && minute >= 30 && minute <= 32
    }

    func roll(period: TimeOfDay, weather: WeatherKind, rareBoost: Double = 1, bait: String = "", now: Date = Date()) -> FishSpecies {
        if GameStore.isSongMinute(now), ["bait_nota", "bait_coracao"].contains(bait), (counts["melodia"] ?? 0) == 0,
            let f = FishSpecies.all.first(where: { $0.id == "melodia" }) { return f }
        if weather == .rain || weather == .storm, (counts["chuvisco"] ?? 0) == 0,
            let f = FishSpecies.all.first(where: { $0.id == "chuvisco" }) { return f }
        let pool = FishSpecies.all.filter { canAppear($0, in: period) }
        let total = pool.reduce(0.0) { $0 + (Double($1.rarity.weight) * ($1.rarity == .common ? 1 : rareBoost)) }
        var r = Double(arc4random_uniform(UInt32.max)) / Double(UInt32.max) * max(0.0001, total)
        for s in pool {
            r -= Double(s.rarity.weight) * (s.rarity == .common ? 1 : rareBoost)
            if r < 0 { return s }
        }
        return pool.first ?? FishSpecies.all[0]
    }

    func value(_ m: Mission) -> Int {
        switch m.metric {
        case .total: return progress.total
        case .period(let p): return progress.periods[p.rawValue] ?? 0
        case .rareOrBetter: return progress.rare
        case .lakes: return progress.lakes.count
        case .species: return discovered
        case .streak: return streak
        case .flag: return progress.flags.contains(m.id) ? 1 : 0
        }
    }
    func isDone(_ m: Mission) -> Bool { return value(m) >= m.goal }
    func isClaimed(_ m: Mission) -> Bool { return progress.claimed.contains(m.id) }
    func isReady(_ m: Mission) -> Bool { return isDone(m) && !isClaimed(m) && !m.auto }
    var readyCount: Int { return Mission.all.filter(isReady).count }

    var streak: Int {
        let cal = Calendar.current
        let days = Set(progress.days)
        var d = Date()
        if !days.contains(GameStore.dayFmt.string(from: d)) {
            d = cal.date(byAdding: .day, value: -1, to: d) ?? d
        }
        var n = 0
        while days.contains(GameStore.dayFmt.string(from: d)) {
            n += 1
            d = cal.date(byAdding: .day, value: -1, to: d) ?? d
        }
        return n
    }
    func touchDay() {
        let t = GameStore.dayFmt.string(from: Date())
        if !progress.days.contains(t) { progress.days.append(t); progress.days = Array(progress.days.suffix(60)); persist() }
    }

    func record(_ s: FishSpecies, period: TimeOfDay, lake: Lake, loadout: Loadout, now: Date = Date()) -> CatchOutcome {
        let before = Set(Mission.all.filter(isDone).map { $0.id })
        let isNew = (counts[s.id] ?? 0) == 0
        counts[s.id] = (counts[s.id] ?? 0) + 1
        progress.total += 1
        progress.periods[period.rawValue] = (progress.periods[period.rawValue] ?? 0) + 1
        if s.rarity != .common { progress.rare += 1 }
        if !progress.lakes.contains(lake.id) { progress.lakes.append(lake.id) }
        if s.id == "melodia" { progress.flags.append("m_1830") }
        if s.id == "chuvisco" { progress.flags.append("m_rain") }
        touchDay()
        for m in Mission.all where m.auto && isDone(m) && !isClaimed(m) { progress.claimed.append(m.id) }
        let oldLevel = level
        let xp = Int(Double(s.rarity.xp) * loadout.xp)
        let holidayBonus = Holiday.active(at: now) == nil ? 1.0 : Holiday.coinBonus
        let coins = Int(Double(s.rarity.coinValue) * loadout.coins * holidayBonus)
        wallet.xp += xp
        wallet.coins += coins
        var cooldown: TimeInterval? = nil
        wallet.lakeCount[lake.id] = (wallet.lakeCount[lake.id] ?? 0) + 1
        if (wallet.lakeCount[lake.id] ?? 0) >= Leveling.catchesPerLake {
            let t = Leveling.cooldown(level: oldLevel)
            wallet.lakeCount[lake.id] = 0
            var filtered: [String: Date] = [:]
            for (k, v) in wallet.lakeUntil where v > now { filtered[k] = v }
            wallet.lakeUntil = filtered
            wallet.lakeUntil[lake.id] = now.addingTimeInterval(t)
            cooldown = t
        }
        save()
        let done = Mission.all.filter { isDone($0) && !before.contains($0.id) }
        return CatchOutcome(isNew: isNew, completed: done, coins: coins, xp: xp, levelUp: level > oldLevel ? level : nil, cooldown: cooldown)
    }

    @discardableResult
    func claim(_ m: Mission) -> [FishSpecies] {
        guard isReady(m) else { return [] }
        progress.claimed.append(m.id)
        save()
        return m.species
    }

    func reset() {
        counts = [:]
        progress = Progress()
        wallet = Wallet()
        lastGiftDay = ""
        UserDefaults.standard.set("", forKey: "holiday_gift_day")
        UserDefaults.standard.set(false, forKey: "tutorial_done")
        persist()
    }

    func save() {
        persist()
        NotificationCenter.default.post(name: GameStore.changedNotification, object: nil)
    }

    func saveNow() { persist() }

    private func persist() {
        let defaults = UserDefaults.standard
        if let d = try? JSONSerialization.data(withJSONObject: counts) { defaults.set(d, forKey: key) }
        defaults.set(progress.toData(), forKey: pkey)
        defaults.set(wallet.toData(), forKey: wkey)
    }
}

final class LegacyLocationService: NSObject, CLLocationManagerDelegate {
    static let shared = LegacyLocationService()
    static let changedNotification = Notification.Name("LegacyLocationChanged")

    var coordinate: CLLocationCoordinate2D?
    var status: CLAuthorizationStatus = .notDetermined
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 10
        status = CLLocationManager.authorizationStatus()
    }

    func start() {
        let st = CLLocationManager.authorizationStatus()
        status = st
        if st == .notDetermined { manager.requestWhenInUseAuthorization() }
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        self.status = status
        if status == .authorizedWhenInUse || status == .authorizedAlways { manager.startUpdatingLocation() }
        NotificationCenter.default.post(name: LegacyLocationService.changedNotification, object: nil)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let c = locations.last?.coordinate else { return }
        coordinate = c
        NotificationCenter.default.post(name: LegacyLocationService.changedNotification, object: nil)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

final class LegacyAtmosphere {
    static let shared = LegacyAtmosphere()
    static let changedNotification = Notification.Name("LegacyAtmosphereChanged")
    var weather: WeatherKind = .clear
    var temperature: Int?
    private var lastFetch: Date?
    private var lastCoord: CLLocationCoordinate2D?

    func refreshIfNeeded(_ c: CLLocationCoordinate2D) {
        if let t = lastFetch, let lc = lastCoord, Date().timeIntervalSince(t) < 900,
           CLLocation(latitude: lc.latitude, longitude: lc.longitude).distance(from: CLLocation(latitude: c.latitude, longitude: c.longitude)) < 5000 { return }
        lastFetch = Date(); lastCoord = c
        let urlString = "https://api.open-meteo.com/v1/forecast?latitude=\(c.latitude)&longitude=\(c.longitude)&current=temperature_2m,weather_code&timezone=auto"
        guard let url = URL(string: urlString) else { return }
        let task = URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data = data,
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let current = obj["current"] as? [String: Any] else { return }
            let code = (current["weather_code"] as? NSNumber)?.intValue ?? 0
            let temp = (current["temperature_2m"] as? NSNumber)?.intValue
            DispatchQueue.main.async {
                self.weather = WeatherKind.from(code: code)
                self.temperature = temp
                NotificationCenter.default.post(name: LegacyAtmosphere.changedNotification, object: nil)
            }
        }
        task.resume()
    }
}

extension Progress {
    func toData() -> Data {
        let obj: [String: Any] = [
            "total": total,
            "periods": periods,
            "rare": rare,
            "lakes": lakes,
            "days": days,
            "claimed": claimed,
            "flags": flags
        ]
        return (try? JSONSerialization.data(withJSONObject: obj)) ?? Data()
    }
    static func fromData(_ data: Data) -> Progress {
        var p = Progress()
        guard let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return p }
        p.total = (obj["total"] as? NSNumber)?.intValue ?? 0
        p.periods = (obj["periods"] as? [String: Int]) ?? [:]
        p.rare = (obj["rare"] as? NSNumber)?.intValue ?? 0
        p.lakes = (obj["lakes"] as? [String]) ?? []
        p.days = (obj["days"] as? [String]) ?? []
        p.claimed = (obj["claimed"] as? [String]) ?? []
        p.flags = (obj["flags"] as? [String]) ?? []
        return p
    }
}

extension Wallet {
    func toData() -> Data {
        var lakeUntilObj: [String: Double] = [:]
        for (k,v) in lakeUntil { lakeUntilObj[k] = v.timeIntervalSince1970 }
        let obj: [String: Any] = [
            "coins": coins, "xp": xp, "owned": owned, "baits": baits,
            "rod": rod, "line": line, "bait": bait,
            "lakeCount": lakeCount, "lakeUntil": lakeUntilObj
        ]
        return (try? JSONSerialization.data(withJSONObject: obj)) ?? Data()
    }
    static func fromData(_ data: Data) -> Wallet {
        var w = Wallet()
        guard let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return w }
        w.coins = (obj["coins"] as? NSNumber)?.intValue ?? w.coins
        w.xp = (obj["xp"] as? NSNumber)?.intValue ?? w.xp
        w.owned = (obj["owned"] as? [String]) ?? w.owned
        w.baits = (obj["baits"] as? [String: Int]) ?? w.baits
        w.rod = (obj["rod"] as? String) ?? w.rod
        w.line = (obj["line"] as? String) ?? w.line
        w.bait = (obj["bait"] as? String) ?? w.bait
        w.lakeCount = (obj["lakeCount"] as? [String: Int]) ?? w.lakeCount
        if let lu = obj["lakeUntil"] as? [String: Double] {
            var out: [String: Date] = [:]
            for (k,v) in lu { out[k] = Date(timeIntervalSince1970: v) }
            w.lakeUntil = out
        }
        return w
    }
}
