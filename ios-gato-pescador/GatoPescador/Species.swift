import UIKit

enum FishExtra { case crest, antenna, dorsal, spots, bow, hair, earrings, notes }

struct FishLook {
    var body: UInt
    var fin: UInt
    var accent: UInt
    var length: CGFloat = 1.1
    var height: CGFloat = 1.0
    var extras: [FishExtra] = []
    var legs = true
    var sleepy = false
    var star = false
}

struct FishSpecies: Identifiable, Hashable {
    let id: String
    let name: String
    let desc: String
    let rarity: Rarity
    let periods: [TimeOfDay]
    let look: FishLook
    var mission: String? = nil   // missão que libera o peixe (nil = sempre disponível)
    var grantOnly = false        // só vem como prêmio direto da missão
    static func == (a: FishSpecies, b: FishSpecies) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    func available(in p: TimeOfDay) -> Bool { periods.isEmpty || periods.contains(p) }

    static let all: [FishSpecies] = [
        FishSpecies(id: "pessego", name: "Peixinho Pêssego", desc: "Curioso e sempre de boca aberta, achando que tudo é novidade. Anda pelo fundo do lago com suas perninhas laranja.", rarity: .common, periods: [], look: FishLook(body: 0xFFD8B8, fin: 0xFF8326, accent: 0xFF8326, extras: [.crest])),
        FishSpecies(id: "por_do_sol", name: "Peixe Pôr do Sol", desc: "Sonolento como o fim da tarde. Boceja quando o céu fica laranja e só nada devagarinho.", rarity: .rare, periods: [.afternoon, .sunset], look: FishLook(body: 0xFFF000, fin: 0xFF8326, accent: 0xFFB000, length: 1.3, height: 0.75, sleepy: true)),
        FishSpecies(id: "lanterna", name: "Peixe Lanterna", desc: "Vive nas águas mais escuras e usa sua luz verde para fazer amigos à noite. Só aparece depois das 19h.", rarity: .rare, periods: [.night], look: FishLook(body: 0xB83FB8, fin: 0xB83FB8, accent: 0xC8FF10, length: 1.0, extras: [.antenna], legs: false)),
        FishSpecies(id: "bolhudo", name: "Bolhudo Matinal", desc: "Acorda com o sol soprando bolhas gigantes. Dizem que cada bolha é um bom dia.", rarity: .common, periods: [.morning], look: FishLook(body: 0x8ED8FF, fin: 0x13A4F0, accent: 0xFFFFFF, extras: [.crest])),
        FishSpecies(id: "sapeca", name: "Sapeca Verde", desc: "Pula fora d'água só para ver quem está olhando. Esconde-se entre as folhas do lago.", rarity: .common, periods: [], look: FishLook(body: 0x7ED957, fin: 0x2F9E44, accent: 0xFFF000, extras: [.dorsal])),
        FishSpecies(id: "rosinha", name: "Rosinha Sonolenta", desc: "Adora a luz da lua. Dorme de olhinhos fechados e sonha com o fundo do mar.", rarity: .common, periods: [.night], look: FishLook(body: 0xFF9ECB, fin: 0xFF5FA2, accent: 0xFFFFFF, sleepy: true)),
        FishSpecies(id: "tomate", name: "Peixe Tomate", desc: "Vermelho e redondinho, fica ainda mais vermelho quando fica com vergonha.", rarity: .common, periods: [.afternoon], look: FishLook(body: 0xFF4B3E, fin: 0x2F9E44, accent: 0xFFD8B8, height: 1.1, extras: [.spots])),
        FishSpecies(id: "orvalho", name: "Peixe Orvalho", desc: "Só aparece de manhãzinha, quando a água ainda está fria e cheia de brilho.", rarity: .rare, periods: [.morning], look: FishLook(body: 0x35D0BA, fin: 0x1B998B, accent: 0xFFFFFF, extras: [.spots, .dorsal])),
        FishSpecies(id: "fogo", name: "Rabo de Fogo", desc: "A cauda arde como brasa. Nada em zigue-zague e não dá segunda chance a quem hesita.", rarity: .rare, periods: [.afternoon, .sunset], look: FishLook(body: 0xFF8A1F, fin: 0xED1C24, accent: 0xFFF000, length: 1.2, extras: [.dorsal])),
        FishSpecies(id: "dourado", name: "Dourado Real", desc: "Carrega uma coroa recuperada do fundo. Só se mostra no pôr do sol.", rarity: .epic, periods: [.sunset], look: FishLook(body: 0xFFC400, fin: 0xFF7A2F, accent: 0xED1C24, extras: [.crest, .dorsal])),
        FishSpecies(id: "lua", name: "Lua Prateada", desc: "Reflete a lua com tanta precisão que muitos a confundem com a própria água.", rarity: .epic, periods: [.night], look: FishLook(body: 0xC9D6FF, fin: 0x6C7DE8, accent: 0x5CF2FF, extras: [.antenna], legs: false)),
        FishSpecies(id: "arcoiris", name: "Peixe Arco-Íris", desc: "Uma das capturas mais disputadas: cada escama guarda uma cor. Surge a qualquer hora, para quem persiste.", rarity: .legendary, periods: [], look: FishLook(body: 0xFF4F9A, fin: 0x13A4F0, accent: 0xFFF000, height: 1.1, extras: [.crest, .spots, .dorsal])),
        // Novas espécies entram aqui no fim da lista; ids existentes nunca mudam.
        FishSpecies(id: "estrela", name: "Peixe Estrela", desc: "Caiu do céu direto no lago. Discreto, só aparece para quem presta atenção.", rarity: .special, periods: [], look: FishLook(body: 0x3D4FD0, fin: 0x3D4FD0, accent: 0xFFFFFF, legs: false, star: true)),
        // Bestiário: peixes liberados por missões (ver Missions.swift).
        FishSpecies(id: "melodia", name: "Peixe Melodia", desc: "Nasceu do sonho sustentado de Lorna Mikalle. Séria e determinada a alcançar seus objetivos, ela só deixa o sorriso escapar quando toca piano. Às 18h30, uma nota dessa canção ganhou vida no lago.", rarity: .special, periods: [], look: FishLook(body: 0xFF9A1A, fin: 0x4B1C86, accent: 0xFFD21F, legs: false), mission: "m_1830", grantOnly: true),
        FishSpecies(id: "chuvisco", name: "Peixe Chuvisco", desc: "Só sobe quando a chuva quebra a superfície. Conhece cada tempestade.", rarity: .rare, periods: [], look: FishLook(body: 0x8EA7C8, fin: 0x4A6FA5, accent: 0xFFFFFF, extras: [.spots]), mission: "m_rain", grantOnly: true),
        FishSpecies(id: "girino", name: "Girino Pintado", desc: "Em plena metamorfose: ainda escolhendo o que vai se tornar.", rarity: .common, periods: [], look: FishLook(body: 0xFFE066, fin: 0x4B8F29, accent: 0x3A2A10, extras: [.spots]), mission: "m_catch5"),
        FishSpecies(id: "pulinho", name: "Pulinho Azul", desc: "Inquieto e veloz. Salta tão alto que desafia qualquer linha.", rarity: .common, periods: [], look: FishLook(body: 0x4DA3FF, fin: 0xFFFFFF, accent: 0xFFF000, extras: [.crest]), mission: "m_catch5"),
        FishSpecies(id: "baiacu", name: "Baiacu Bochecha", desc: "Infla para parecer maior do que é. Funciona mais do que deveria.", rarity: .rare, periods: [], look: FishLook(body: 0xFFB347, fin: 0xE0662A, accent: 0xFFF1CC, length: 0.85, height: 1.2, extras: [.spots]), mission: "m_catch20"),
        FishSpecies(id: "abissal", name: "Abissal Gentil", desc: "Vive onde a luz não chega e carrega a própria lanterna.", rarity: .rare, periods: [.night], look: FishLook(body: 0x2B2F77, fin: 0x5A3DB5, accent: 0x7DFFD0, extras: [.antenna], legs: false), mission: "m_catch20"),
        FishSpecies(id: "algodao", name: "Peixe Algodão", desc: "Parece flutuar entre as pedras. Calmo até sentir a linha.", rarity: .common, periods: [], look: FishLook(body: 0xFFFFFF, fin: 0xFFB3D9, accent: 0xFFB3D9, extras: [.crest], sleepy: true), mission: "m_catch20"),
        FishSpecies(id: "cometa", name: "Mergulhão Cometa", desc: "Corta o lago tão rápido que deixa um rastro dourado.", rarity: .epic, periods: [], look: FishLook(body: 0x14C8C8, fin: 0xFFF000, accent: 0xFFFFFF, length: 1.4, height: 0.7, extras: [.dorsal]), mission: "m_catch20"),
        FishSpecies(id: "coral", name: "Coral Faceiro", desc: "Camufla-se nas cores do recife e desaparece num piscar.", rarity: .rare, periods: [], look: FishLook(body: 0xFF6F91, fin: 0xFFC75F, accent: 0xF9F871, extras: [.crest, .spots]), mission: "m_catch50"),
        FishSpecies(id: "pipoca", name: "Palhaço Pipoca", desc: "Imprevisível: muda de direção quando parece já estar fisgado.", rarity: .rare, periods: [], look: FishLook(body: 0xFF8A1F, fin: 0xFFFFFF, accent: 0x1B1B1F, extras: [.spots, .dorsal]), mission: "m_catch50"),
        FishSpecies(id: "esmeralda", name: "Peixe Esmeralda", desc: "Escamas verdes que já viraram lenda entre pescadores.", rarity: .epic, periods: [], look: FishLook(body: 0x2ED47A, fin: 0x0B7A4B, accent: 0xFFFFFF, extras: [.crest, .dorsal]), mission: "m_catch50"),
        FishSpecies(id: "dragao", name: "Dragãozinho do Lago", desc: "Solta rajadas de bolhas coloridas. Os veteranos juram que descende de um mito.", rarity: .legendary, periods: [], look: FishLook(body: 0x9B5DE5, fin: 0xF15BB5, accent: 0xFEE440, length: 1.5, extras: [.crest, .dorsal, .antenna]), mission: "m_catch100"),
        FishSpecies(id: "cristal", name: "Imperador Cristal", desc: "Feito de gelo e luz. Quando passa, o lago inteiro silencia.", rarity: .legendary, periods: [], look: FishLook(body: 0xB8F2FF, fin: 0x5CE1E6, accent: 0xFFFFFF, height: 1.15, extras: [.crest, .spots, .dorsal]), mission: "m_catch100"),
        FishSpecies(id: "vagalume", name: "Vaga-lume Aquático", desc: "Sinaliza no escuro com pulsos de luz que só a noite revela.", rarity: .rare, periods: [.night], look: FishLook(body: 0x2A3A6B, fin: 0x4B5FB8, accent: 0xC8FF10, extras: [.antenna], legs: false), mission: "m_night5"),
        FishSpecies(id: "sonambulo", name: "Peixe Sonâmbulo", desc: "Nada adormecido e acorda em águas onde nunca esteve.", rarity: .common, periods: [.night], look: FishLook(body: 0xB9A3FF, fin: 0x7A5CE0, accent: 0xFFFFFF, sleepy: true), mission: "m_night5"),
        FishSpecies(id: "cafe", name: "Peixe Café com Leite", desc: "Morador das primeiras horas, lento até o sol firmar.", rarity: .common, periods: [.morning], look: FishLook(body: 0xC89F7A, fin: 0x8A5A2B, accent: 0xFFF1DD, sleepy: true), mission: "m_morning5"),
        FishSpecies(id: "alvorada", name: "Alvorada Dourada", desc: "Surge com o primeiro raio e some com a primeira sombra.", rarity: .rare, periods: [.morning], look: FishLook(body: 0xFFE08A, fin: 0xFF9F6E, accent: 0xFFFFFF, extras: [.crest]), mission: "m_morning5"),
        FishSpecies(id: "pirata", name: "Peixe Pirata", desc: "Guarda uma rota de tesouro que ninguém conseguiu decifrar.", rarity: .epic, periods: [], look: FishLook(body: 0x3B3B55, fin: 0xED1C24, accent: 0xFFC400, extras: [.spots]), mission: "m_rare3"),
        FishSpecies(id: "viajante", name: "Viajante Listrado", desc: "Já cruzou incontáveis lagos. Cada listra é um lugar.", rarity: .rare, periods: [], look: FishLook(body: 0x5CC8FF, fin: 0xFF8A1F, accent: 0x1B1B1F, extras: [.spots, .dorsal]), mission: "m_lakes3"),
        FishSpecies(id: "trofeu", name: "Peixe Troféu", desc: "Só aparece para quem já provou conhecer o lago.", rarity: .epic, periods: [], look: FishLook(body: 0xFFD21F, fin: 0xFFF1A8, accent: 0xED1C24, extras: [.crest]), mission: "m_species10"),
        FishSpecies(id: "calendario", name: "Peixe Calendário", desc: "Registra cada retorno. Recompensa a constância.", rarity: .epic, periods: [], look: FishLook(body: 0xFFFFFF, fin: 0xED1C24, accent: 0x1B1B1F, extras: [.spots]), mission: "m_streak3"),
    ]
}
