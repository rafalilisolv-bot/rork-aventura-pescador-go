import Foundation
import CoreLocation
import AVFoundation
import Observation

@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {
    var coordinate: CLLocationCoordinate2D?
    var status: CLAuthorizationStatus = .notDetermined
    var tick = 0
    @ObservationIgnored private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 10
        status = manager.authorizationStatus
    }

    func start() {
        if RorkScreenshotMode.scenario == "app-store" {
            status = .authorizedWhenInUse
            // Fica ao lado de um lago do jogo, para ele aparecer no mapa.
            var spot = CLLocationCoordinate2D(latitude: -12.9831, longitude: -38.5053)
            if let lake = LakeGenerator.lakes(around: spot).first {
                spot = CLLocationCoordinate2D(latitude: lake.coordinate.latitude - 0.0007, longitude: lake.coordinate.longitude)
            }
            coordinate = spot
            tick += 1
            return
        }
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        manager.startUpdatingLocation()
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let s = manager.authorizationStatus
        Task { @MainActor in
            if RorkScreenshotMode.scenario == "app-store" { return }
            self.status = s
            if s == .authorizedWhenInUse || s == .authorizedAlways { self.manager.startUpdatingLocation() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let c = locations.last?.coordinate else { return }
        Task { @MainActor in
            self.coordinate = c
            self.tick += 1
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

nonisolated struct WeatherResponse: Decodable {
    struct Current: Decodable {
        let temperature_2m: Double
        let weather_code: Int
    }
    let current: Current
}

@Observable
final class Atmosphere {
    var weather: WeatherKind = .clear
    var temperature: Int?
    @ObservationIgnored private var lastFetch: Date?
    @ObservationIgnored private var lastCoord: CLLocationCoordinate2D?

    func refreshIfNeeded(_ c: CLLocationCoordinate2D) async {
        if let t = lastFetch, let lc = lastCoord, Date().timeIntervalSince(t) < 900,
           CLLocation(latitude: lc.latitude, longitude: lc.longitude).distance(from: CLLocation(latitude: c.latitude, longitude: c.longitude)) < 5000 { return }
        lastFetch = Date()
        lastCoord = c
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(c.latitude)&longitude=\(c.longitude)&current=temperature_2m,weather_code&timezone=auto") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let r = try JSONDecoder().decode(WeatherResponse.self, from: data)
            weather = WeatherKind.from(code: r.current.weather_code)
            temperature = Int(r.current.temperature_2m.rounded())
        } catch {
            lastFetch = nil
        }
    }
}

@Observable
final class MusicPlayer {
    var muted: Bool { didSet { UserDefaults.standard.set(muted, forKey: "muted"); apply() } }
    @ObservationIgnored private var players: [String: AVAudioPlayer] = [:]
    @ObservationIgnored private var current: String?
    @ObservationIgnored private var loop: Task<Void, Never>?

    @ObservationIgnored private var special: AVAudioPlayer?

    init() { muted = UserDefaults.standard.bool(forKey: "muted") }

    /// Nas festas toca o tema da data. Fora delas: dia das 5h às 17h, pôr do sol das 17h às 19h e noite das 19h às 5h.
    static func trackName(at date: Date) -> String {
        if let holiday = Holiday.active(at: date) { return holiday.track }
        switch Holiday.calendar.component(.hour, from: date) {
        case 5..<17: return "tema_dia"
        case 17..<19: return "tema_por_do_sol"
        default: return "tema_noite"
        }
    }

    func start() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        try? AVAudioSession.sharedInstance().setActive(true)
        refresh()
        guard loop == nil else { return }
        loop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15))
                self?.refresh()
            }
        }
    }

    private func player(_ name: String) -> AVAudioPlayer? {
        if let p = players[name] { return p }
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"), let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
        p.numberOfLoops = -1
        p.prepareToPlay()
        players[name] = p
        return p
    }

    /// Música de um momento especial (captura do Melodia): pausa o tema até `stopSpecial`.
    func playSpecial(_ name: String) {
        guard let p = player(name) else { return }
        if let c = current { players[c]?.pause() }
        special = p
        p.currentTime = 0
        p.volume = 0.8
        if !muted { p.play() }
    }

    func stopSpecial() {
        guard let p = special else { return }
        p.stop()
        special = nil
        apply()
    }

    private func refresh() {
        guard special == nil else { return }
        let want = Self.trackName(at: .now)
        guard want != current else { if !muted, let p = players[want], !p.isPlaying { p.play() }; return }
        if let old = current, let op = players[old] {
            op.setVolume(0, fadeDuration: 2)
            Task { try? await Task.sleep(for: .seconds(2.2)); op.pause() }
        }
        current = want
        guard let np = player(want) else { return }
        np.volume = 0
        if !muted { np.play() }
        np.setVolume(0.5, fadeDuration: 2)
    }

    private func apply() {
        if let s = special {
            if muted { s.pause() } else { s.play() }
            return
        }
        guard let c = current, let p = players[c] else { return }
        if muted { p.pause() } else { p.volume = 0.5; p.play() }
    }
}
