import Foundation

enum MissionMetric {
    case total, period(TimeOfDay), rareOrBetter, lakes, species, streak, flag
}

struct Mission: Identifiable {
    let id: String
    let title: String
    let desc: String
    let icon: String
    let metric: MissionMetric
    let goal: Int
    let part: String        // nome do prêmio
    var auto = false        // prêmio entregue na hora (peixe especial)

    var species: [FishSpecies] { FishSpecies.all.filter { $0.mission == id } }

    static let all: [Mission] = [
        Mission(id: "m_catch5", title: "Primeiros passos", desc: "Pesque 5 peixes.", icon: "fish.fill", metric: .total, goal: 5, part: "Bestiário · Parte 1: Riacho"),
        Mission(id: "m_morning5", title: "Madrugador", desc: "Pesque 5 peixes de manhã (6h às 11h).", icon: "sunrise.fill", metric: .period(.morning), goal: 5, part: "Bestiário · Parte: Alvorada"),
        Mission(id: "m_catch20", title: "Pescador dedicado", desc: "Pesque no mínimo 20 peixes.", icon: "figure.fishing", metric: .total, goal: 20, part: "Bestiário · Parte 2: Águas Profundas"),
        Mission(id: "m_night5", title: "Coruja do lago", desc: "Pesque 5 peixes à noite (19h às 5h).", icon: "moon.stars.fill", metric: .period(.night), goal: 5, part: "Bestiário · Parte: Noturnos"),
        Mission(id: "m_1830", title: "Hora da canção", desc: "Pesque às 18:30 (até 18:32) com a Isca Nota Musical ou Coração, vendidas nas lojas locais do mapa.", icon: "music.note", metric: .flag, goal: 1, part: "Peixe Melodia", auto: true),
        Mission(id: "m_rain", title: "Dia de chuva", desc: "Pesque enquanto estiver chovendo no seu lugar.", icon: "cloud.rain.fill", metric: .flag, goal: 1, part: "Peixe Chuvisco", auto: true),
        Mission(id: "m_lakes3", title: "Explorador de lagos", desc: "Pesque em 3 lagos diferentes.", icon: "map.fill", metric: .lakes, goal: 3, part: "Bestiário · Viajante"),
        Mission(id: "m_rare3", title: "Caçador de raridades", desc: "Pesque 3 peixes raros ou melhores.", icon: "sparkles", metric: .rareOrBetter, goal: 3, part: "Bestiário · Piratas"),
        Mission(id: "m_streak3", title: "De volta ao lago", desc: "Jogue 3 dias seguidos.", icon: "calendar", metric: .streak, goal: 3, part: "Peixe Calendário"),
        Mission(id: "m_species10", title: "Colecionador", desc: "Descubra 10 espécies diferentes.", icon: "books.vertical.fill", metric: .species, goal: 10, part: "Peixe Troféu"),
        Mission(id: "m_catch50", title: "Mestre pescador", desc: "Pesque 50 peixes.", icon: "trophy.fill", metric: .total, goal: 50, part: "Bestiário · Parte 3: Recifes Encantados"),
        Mission(id: "m_catch100", title: "Lenda do lago", desc: "Pesque 100 peixes.", icon: "crown.fill", metric: .total, goal: 100, part: "Bestiário · Parte 4: Lendas"),
    ]
}

struct Progress {
    var total = 0
    var periods: [String: Int] = [:]
    var rare = 0
    var lakes: [String] = []
    var days: [String] = []
    var claimed: [String] = []
    var flags: [String] = []
}

struct CatchOutcome {
    var isNew: Bool
    var completed: [Mission]
    var coins = 0
    var xp = 0
    var levelUp: Int? = nil
    var cooldown: TimeInterval? = nil
}

