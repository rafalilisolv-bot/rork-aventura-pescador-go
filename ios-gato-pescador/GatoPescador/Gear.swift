import SwiftUI

enum GearKind: String, CaseIterable, Identifiable {
    case rod, line, bait
    var id: String { rawValue }
    var title: String { self == .rod ? "Varas" : self == .line ? "Linhas" : "Iscas" }
}

/// Varas, linhas e iscas. Cada item ajuda em algo e, às vezes, atrapalha em outra coisa.
struct Gear: Identifiable {
    let id: String
    let kind: GearKind
    let name: String
    let desc: String
    let icon: String
    var price = 0            // moedas do jogo (0 = grátis)
    var pack = 0             // iscas por compra (0 = ilimitado / permanente)
    var level = 1            // nível mínimo
    var rare = 1.0           // multiplica a chance de não-comuns
    var escape = 0.0         // chance do peixe fugir
    var guardFactor = 1.0    // multiplica a chance de fuga (linhas fortes)
    var coins = 1.0
    var xp = 1.0
    var castTime = 0.0       // segundos a mais (ou a menos) por lance
    var premium = false      // só com compra real
    var shops: [ShopCategory] = []  // vazio = loja comum; senão só nas lojas locais do mapa

    static let all: [Gear] = [
        Gear(id: "rod_bambu", kind: .rod, name: "Vara de Bambu", desc: "A velha companheira do gato. Sem bônus, sem surpresas.", icon: "leaf.fill"),
        Gear(id: "rod_ferro", kind: .rod, name: "Vara de Ferro Pesada", desc: "Difícil de manejar: lance lento e peixes escapam. Quem consegue ganha XP em dobro.", icon: "dumbbell.fill", price: 80, escape: 0.20, xp: 2, castTime: 1.2),
        Gear(id: "rod_fibra", kind: .rod, name: "Vara de Fibra", desc: "Leve e rápida, atrai um pouco mais os raros.", icon: "bolt.fill", price: 200, level: 2, rare: 1.2, castTime: -0.5),
        Gear(id: "rod_ouro", kind: .rod, name: "Vara Dourada", desc: "Chama raros e rende mais moedas, mas o brilho assusta: alguns fogem.", icon: "sparkles", price: 800, level: 5, rare: 1.5, escape: 0.10, coins: 1.5),
        Gear(id: "rod_capitao", kind: .rod, name: "Vara do Capitão", desc: "Muito mais raros, lance rápido e moedas extras. Exclusiva.", icon: "crown.fill", rare: 1.7, coins: 1.25, castTime: -0.7, premium: true),

        Gear(id: "line_algodao", kind: .line, name: "Linha de Algodão", desc: "Simples e confiável.", icon: "scribble"),
        Gear(id: "line_elastico", kind: .line, name: "Linha de Elástico", desc: "Puxa e solta: muitos peixes escapam, mas o XP sobe 50%.", icon: "waveform.path", price: 40, escape: 0.25, xp: 1.5),
        Gear(id: "line_fina", kind: .line, name: "Linha Invisível", desc: "Os raros não percebem, mas ela arrebenta às vezes.", icon: "eye.slash.fill", price: 150, level: 2, rare: 1.3, escape: 0.15),
        Gear(id: "line_trancada", kind: .line, name: "Linha Trançada", desc: "Corta a chance de fuga em 70%. Grossa: atrai um pouco menos os raros.", icon: "link", price: 300, level: 3, rare: 0.9, guardFactor: 0.3),

        Gear(id: "bait_pao", kind: .bait, name: "Miolo de Pão", desc: "Grátis e sem fim.", icon: "circle.fill"),
        Gear(id: "bait_queijo", kind: .bait, name: "Queijo Fedido", desc: "Espanta os raros, mas cada peixe vale o dobro de moedas.", icon: "nose.fill", price: 20, pack: 10, rare: 0.4, coins: 2),
        Gear(id: "bait_minhoca", kind: .bait, name: "Minhoca", desc: "Um clássico: raros aparecem um pouco mais.", icon: "scribble.variable", price: 30, pack: 10, rare: 1.3),
        Gear(id: "bait_camarao", kind: .bait, name: "Camarão", desc: "Os peixes raros adoram.", icon: "fork.knife", price: 90, pack: 10, level: 3, rare: 1.7),
        Gear(id: "bait_brilho", kind: .bait, name: "Isca Brilhante", desc: "Atrai lendas, mas também os espertos que fogem.", icon: "star.fill", price: 200, pack: 5, level: 4, rare: 2.6, escape: 0.15),

        Gear(id: "bait_nota", kind: .bait, name: "Isca Nota Musical", desc: "Uma notinha que canta na água. Às 18:30, o Peixe Melodia escuta.", icon: "music.note", price: 60, pack: 3, rare: 1.3, shops: [.eletronicos, .brinquedos]),
        Gear(id: "bait_coracao", kind: .bait, name: "Isca Coração", desc: "Feita com carinho. Às 18:30, conquista o Peixe Melodia.", icon: "heart.fill", price: 60, pack: 3, rare: 1.3, shops: [.moda, .brinquedos]),
        Gear(id: "bait_bolo", kind: .bait, name: "Massa de Bolo", desc: "Cheiro irresistível: moedas e XP extras.", icon: "birthday.cake.fill", price: 80, pack: 8, rare: 1.2, coins: 1.5, xp: 1.3, shops: [.mercado]),
        Gear(id: "line_neon", kind: .line, name: "Linha Neon", desc: "Brilha no fundo: atrai raros e quase não arrebenta.", icon: "lightbulb.fill", price: 450, rare: 1.3, guardFactor: 0.6, shops: [.eletronicos, .moda]),
        Gear(id: "rod_retratil", kind: .rod, name: "Vara Retrátil", desc: "Lance muito rápido e mais XP. Difícil de achar.", icon: "arrow.up.left.and.arrow.down.right", price: 500, rare: 1.2, xp: 1.3, castTime: -0.9, shops: [.aventura, .mercado]),
    ]

    static func get(_ id: String) -> Gear { all.first { $0.id == id } ?? all[0] }
}

/// Equipamento atual combinado.
struct Loadout {
    let rod: Gear, line: Gear, bait: Gear
    var rare: Double { rod.rare * line.rare * bait.rare }
    var escape: Double { min(0.6, (rod.escape + line.escape + bait.escape) * line.guardFactor) }
    var coins: Double { rod.coins * line.coins * bait.coins }
    var xp: Double { rod.xp * line.xp * bait.xp }
    var castTime: Double { max(0.8, 2.0 + rod.castTime) }
}

nonisolated struct Wallet: Codable {
    var coins = 50
    var xp = 0
    var owned: [String] = ["rod_bambu", "line_algodao", "bait_pao"]
    var baits: [String: Int] = [:]
    var rod = "rod_bambu"
    var line = "line_algodao"
    var bait = "bait_pao"
    var lakeCount: [String: Int] = [:]
    var lakeUntil: [String: Date] = [:]
}

enum Leveling {
    /// XP total necessário para chegar ao nível.
    static func need(_ level: Int) -> Int { 30 * (level - 1) * level }
    static func level(xp: Int) -> Int {
        var l = 1
        while xp >= need(l + 1) { l += 1 }
        return l
    }
    static let catchesPerLake = 3
    static func cooldown(level: Int) -> TimeInterval {
        switch level {
        case ...1: 60
        case 2...3: 5 * 60
        case 4...6: 10 * 60
        default: 30 * 60
        }
    }
}

extension Rarity {
    var xp: Int {
        switch self { case .common: 10; case .rare: 25; case .epic: 60; case .legendary: 150; case .special: 80 }
    }
    var coinValue: Int {
        switch self { case .common: 5; case .rare: 15; case .epic: 40; case .legendary: 100; case .special: 60 }
    }
}

func clockText(_ seconds: TimeInterval) -> String {
    let s = max(0, Int(seconds.rounded(.up)))
    return String(format: "%d:%02d", s / 60, s % 60)
}
