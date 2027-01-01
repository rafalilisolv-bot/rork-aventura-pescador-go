import UIKit
import CoreLocation

final class LegacyRootTabBarController: UITabBarController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.creamUI
        tabBar.barTintColor = Theme.creamUI
        let lakes = UINavigationController(rootViewController: LegacyLakesViewController())
        lakes.tabBarItem = UITabBarItem(title: "Lagos", image: image("map"), tag: 0)
        let aquarium = UINavigationController(rootViewController: LegacyAquariumViewController())
        aquarium.tabBarItem = UITabBarItem(title: "Coleção", image: image("fish"), tag: 1)
        let missions = UINavigationController(rootViewController: LegacyMissionsViewController())
        missions.tabBarItem = UITabBarItem(title: "Missões", image: image("flag"), tag: 2)
        let shop = UINavigationController(rootViewController: LegacyShopViewController())
        shop.tabBarItem = UITabBarItem(title: "Loja", image: image("bag"), tag: 3)
        viewControllers = [lakes, aquarium, missions, shop]
        LegacyLocationService.shared.start()
    }

    private func image(_ name: String) -> UIImage? {
        // iOS 9 has no SF Symbols; use simple textless placeholders.
        let size = CGSize(width: 24, height: 24)
        UIGraphicsBeginImageContextWithOptions(size, false, 0)
        Theme.blueUI.setFill()
        UIBezierPath(ovalIn: CGRect(x: 4, y: 4, width: 16, height: 16)).fill()
        let img = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return img?.withRenderingMode(.alwaysOriginal)
    }
}

class LegacyBaseTableViewController: UITableViewController {
    let store = GameStore.shared
    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.backgroundColor = Theme.creamUI
        tableView.separatorColor = UIColor(white: 0.1, alpha: 0.1)
        tableView.estimatedRowHeight = 60
        tableView.rowHeight = UITableViewAutomaticDimension
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: GameStore.changedNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: LegacyLocationService.changedNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: LegacyAtmosphere.changedNotification, object: nil)
    }
    @objc func reload() { if isViewLoaded { tableView.reloadData() } }
    deinit { NotificationCenter.default.removeObserver(self) }

    func banner(_ text: String) -> UIView {
        let label = UILabel()
        label.text = text
        label.numberOfLines = 0
        label.font = UIFont.boldSystemFont(ofSize: 14)
        label.textColor = Theme.inkUI
        label.backgroundColor = UIColor.white
        label.textAlignment = .center
        label.frame = CGRect(x: 0, y: 0, width: tableView.bounds.width, height: 70)
        return label
    }
}

final class LegacyLakesViewController: LegacyBaseTableViewController {
    private var lakes: [Lake] = []
    private var selected: Lake?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Aventura Pescador GO"
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Atualizar", style: .plain, target: self, action: #selector(refreshLakes))
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        refreshLakes()
    }

    @objc private func refreshLakes() {
        guard let c = LegacyLocationService.shared.coordinate else {
            lakes = []
            tableView.tableHeaderView = banner("Ative a localização para ver lagos perto de você. Esta versão legacy usa lista 2D para rodar no iPhone 4s/iOS 9.")
            tableView.reloadData()
            return
        }
        LegacyAtmosphere.shared.refreshIfNeeded(c)
        lakes = LakeGenerator.lakes(around: c).sorted { $0.distance(from: c) < $1.distance(from: c) }
        let period = TimeOfDay.at(Date())
        let weather = LegacyAtmosphere.shared.weather
        let temp = LegacyAtmosphere.shared.temperature.map { " \($0)°" } ?? ""
        let header = "GPS ok · \(lakes.count) lagos · \(period.title) · \(weather.title)\(temp)\nToque num lago para pescar. (Mapa 3D original desativado nesta versão legacy.)"
        tableView.tableHeaderView = banner(header)
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int { return 1 }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { return max(1, lakes.count) }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        cell.backgroundColor = Theme.creamUI
        cell.textLabel?.numberOfLines = 0
        cell.textLabel?.textColor = Theme.inkUI
        if lakes.isEmpty {
            cell.textLabel?.text = "Procurando lagos... caminhe um pouco ou aguarde o GPS."
            cell.accessoryType = .none
            return cell
        }
        let lake = lakes[indexPath.row]
        let c = LegacyLocationService.shared.coordinate
        let d = c.map { lake.distance(from: $0) } ?? 99999
        let inRange = d <= LakeGenerator.radius
        let wait = store.wait(lake)
        cell.textLabel?.text = "\(lake.name)\n\(formatDistance(d)) · \(inRange ? "no alcance" : "longe") · \(wait > 0 ? "descansa " + clockText(wait) : "pronto")"
        cell.accessoryType = inRange ? .disclosureIndicator : .none
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.row < lakes.count else { return }
        let lake = lakes[indexPath.row]
        guard let c = LegacyLocationService.shared.coordinate else { return }
        let d = lake.distance(from: c)
        guard d <= LakeGenerator.radius else {
            alert("Muito longe", "Chegue a 3 km do lago para pescar. Distância atual: \(formatDistance(d)).")
            return
        }
        let wait = store.wait(lake)
        guard wait <= 0 else {
            alert("Lago descansando", "Volte em \(clockText(wait)).")
            return
        }
        cast(at: lake)
    }

    private func cast(at lake: Lake) {
        let period = TimeOfDay.at(Date())
        let weather = LegacyAtmosphere.shared.weather
        let gear = store.loadout
        store.useBait()
        SFX.play(.cast)
        SFX.play(.splash, after: 0.4)
        let result = store.roll(period: period, weather: weather, rareBoost: gear.rare, bait: gear.bait.id, now: Date())
        // escape check
        let escaped = !result.grantOnly && (Double(arc4random_uniform(10000)) / 10000.0) < gear.escape
        if escaped {
            SFX.play(.splash)
            alert("Escapou!", "O peixe escapou. Tente de novo.")
            reload()
            return
        }
        let outcome = store.record(result, period: period, lake: lake, loadout: gear, now: Date())
        SFX.play(.catchFish)
        let vc = LegacyCatchViewController(species: result, lake: lake, outcome: outcome, period: period, weather: weather)
        navigationController?.pushViewController(vc, animated: true)
    }

    private func alert(_ title: String, _ message: String) {
        let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
        present(a, animated: true, completion: nil)
    }
}

final class LegacyCatchViewController: UIViewController {
    let species: FishSpecies
    let lake: Lake
    let outcome: CatchOutcome
    let period: TimeOfDay
    let weather: WeatherKind

    init(species: FishSpecies, lake: Lake, outcome: CatchOutcome, period: TimeOfDay, weather: WeatherKind) {
        self.species = species; self.lake = lake; self.outcome = outcome; self.period = period; self.weather = weather
        super.init(nibName: nil, bundle: nil)
        title = "Captura!"
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.creamUI
        let scroll = UIScrollView(frame: view.bounds)
        scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(scroll)
        let card = UIView(frame: CGRect(x: 16, y: 20, width: view.bounds.width - 32, height: 420))
        card.autoresizingMask = [.flexibleWidth]
        card.backgroundColor = UIColor.white
        card.layer.cornerRadius = 16
        card.layer.borderWidth = 1
        card.layer.borderColor = UIColor(white: 0.1, alpha: 0.15).cgColor
        scroll.addSubview(card)

        let name = UILabel(frame: CGRect(x: 16, y: 16, width: card.bounds.width - 32, height: 40))
        name.autoresizingMask = [.flexibleWidth]
        name.font = UIFont.boldSystemFont(ofSize: 30)
        name.textAlignment = .center
        name.textColor = Theme.inkUI
        name.text = outcome.isNew ? "NOVO! \(species.name)" : species.name
        card.addSubview(name)

        let fish = FishArtView(species: species, silhouette: false)
        fish.frame = CGRect(x: (card.bounds.width - 220) / 2, y: 66, width: 220, height: 160)
        fish.autoresizingMask = [.flexibleLeftMargin, .flexibleRightMargin]
        card.addSubview(fish)

        let info = UILabel(frame: CGRect(x: 16, y: 236, width: card.bounds.width - 32, height: 160))
        info.autoresizingMask = [.flexibleWidth]
        info.numberOfLines = 0
        info.textAlignment = .center
        info.textColor = Theme.inkUI
        info.font = UIFont.systemFont(ofSize: 16)
        var lines = [species.desc, "", "Raridade: \(species.rarity.title)", "Horário: \(period.title) · Clima: \(weather.title)", "Lago: \(lake.name)", "+\(outcome.xp) XP · +\(outcome.coins) moedas"]
        if let up = outcome.levelUp { lines.append("Subiu para o nível \(up)!") }
        if let cd = outcome.cooldown { lines.append("Lago descansa por \(Int(cd / 60)) min.") }
        if !outcome.missions.isEmpty { lines.append("Missão cumprida: " + outcome.missions.map { $0.title }.joined(separator: ", ")) }
        info.text = lines.joined(separator: "\n")
        card.addSubview(info)
        scroll.contentSize = CGSize(width: view.bounds.width, height: 480)
    }
}

final class LegacyAquariumViewController: LegacyBaseTableViewController {
    private var items: [FishSpecies] = FishSpecies.all
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Coleção"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
    }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { return items.count }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let s = items[indexPath.row]
        let n = store.counts[s.id] ?? 0
        cell.backgroundColor = Theme.creamUI
        cell.textLabel?.numberOfLines = 0
        let status = n > 0 ? "x\(n) · \(s.rarity.title)" : (store.isUnlocked(s) ? "não descoberto" : "bloqueado por missão")
        cell.textLabel?.text = "\(n > 0 ? s.name : "???")\n\(status) · \(s.periods.isEmpty ? "qualquer hora" : s.periods.map { $0.title }.joined(separator: ", "))"
        cell.textLabel?.textColor = n > 0 ? Theme.inkUI : Theme.mutedUI
        cell.accessoryType = n > 0 ? .disclosureIndicator : .none
        return cell
    }
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let s = items[indexPath.row]
        guard (store.counts[s.id] ?? 0) > 0 else { return }
        let vc = LegacyCatchViewController(species: s, lake: Lake(id: "collection", name: "Coleção", coordinate: CLLocationCoordinate2D(latitude: 0, longitude: 0)),
                                           outcome: CatchOutcome(isNew: false, completed: [], coins: 0, xp: 0, levelUp: nil, cooldown: nil),
                                           period: TimeOfDay.at(Date()), weather: LegacyAtmosphere.shared.weather)
        vc.title = s.name
        navigationController?.pushViewController(vc, animated: true)
    }
}

final class LegacyMissionsViewController: LegacyBaseTableViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Missões"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
    }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { return Mission.all.count }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let m = Mission.all[indexPath.row]
        let v = min(store.value(m), m.goal)
        let claimed = store.isClaimed(m)
        let ready = store.isReady(m)
        cell.backgroundColor = Theme.creamUI
        cell.textLabel?.numberOfLines = 0
        let state = claimed ? "concluída" : (ready ? "PRONTA PARA RESGATAR" : "em progresso")
        cell.textLabel?.text = "\(m.title) [\(state)]\n\(m.desc)\n\(v)/\(m.goal) · Prêmio: \(m.part)"
        cell.textLabel?.textColor = ready ? Theme.blueUI : Theme.inkUI
        cell.accessoryType = ready ? .checkmark : .none
        return cell
    }
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let m = Mission.all[indexPath.row]
        guard store.isReady(m) else { return }
        let got = store.claim(m)
        let names = got.isEmpty ? m.part : got.map { $0.name }.joined(separator: ", ")
        let a = UIAlertController(title: "Missão cumprida!", message: names, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
        present(a, animated: true, completion: nil)
        reload()
    }
}

final class LegacyShopViewController: LegacyBaseTableViewController {
    private var items: [Gear] = Gear.all
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Loja"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tableView.tableHeaderView = banner("Moedas: \(store.wallet.coins) · Nível \(store.level)\nToque para comprar/equipar. Compras reais/RevenueCat desativadas no port legacy.")
    }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { return items.count }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let g = items[indexPath.row]
        let owned = store.wallet.owned.contains(g.id)
        let stock = store.wallet.baits[g.id] ?? 0
        let equipped = [store.wallet.rod, store.wallet.line, store.wallet.bait].contains(g.id)
        cell.backgroundColor = Theme.creamUI
        cell.textLabel?.numberOfLines = 0
        var status = equipped ? "EQUIPADO" : (owned ? "possui" : "\(g.price) moedas")
        if g.pack > 0 { status = "\(g.price) moedas · pack \(g.pack) · você tem \(stock)" }
        if g.premium { status = "indisponível nesta versão legacy" }
        cell.textLabel?.text = "\(g.name) [\(g.kind.title)]\n\(g.desc)\n\(status)"
        cell.textLabel?.textColor = Theme.inkUI
        return cell
    }
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let g = items[indexPath.row]
        if g.premium {
            simpleAlert("Indisponível", "Compras com dinheiro real (RevenueCat/StoreKit moderno) foram removidas nesta versão legacy iOS 9. O jogo completo permanece jogável sem elas.")
            return
        }
        let owned = store.wallet.owned.contains(g.id)
        if g.pack == 0 && owned {
            store.equip(g); reload(); return
        }
        if g.pack > 0 && (store.wallet.baits[g.id] ?? 0) > 0 && [store.wallet.rod, store.wallet.line, store.wallet.bait].contains(g.id) == false {
            store.equip(g); reload(); return
        }
        if store.buy(g) { SFX.play(.newfish); reload() }
        else { simpleAlert("Não foi possível", "Moedas insuficientes ou nível baixo. Nível necessário: \(g.level).") }
    }
    private func simpleAlert(_ t: String, _ m: String) {
        let a = UIAlertController(title: t, message: m, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
        present(a, animated: true, completion: nil)
    }
}

/// Simple 2D fish drawing for iOS 9 (no SceneKit/USDZ dependency).
final class FishArtView: UIView {
    let species: FishSpecies
    let silhouette: Bool
    init(species: FishSpecies, silhouette: Bool) {
        self.species = species; self.silhouette = silhouette
        super.init(frame: .zero)
        backgroundColor = UIColor.clear
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func draw(_ rect: CGRect) {
        let ctx = UIGraphicsGetCurrentContext()
        let body = silhouette ? UIColor(white: 0.2, alpha: 0.5) : UIColor(hex: species.look.body)
        let fin = silhouette ? UIColor(white: 0.1, alpha: 0.5) : UIColor(hex: species.look.fin)
        let mid = CGPoint(x: rect.midX, y: rect.midY)
        let w = rect.width * 0.55, h = rect.height * 0.35
        ctx?.saveGState()
        fin.setFill()
        let tail = UIBezierPath()
        tail.move(to: CGPoint(x: mid.x - w*0.45, y: mid.y))
        tail.addLine(to: CGPoint(x: mid.x - w*0.75, y: mid.y - h*0.7))
        tail.addLine(to: CGPoint(x: mid.x - w*0.75, y: mid.y + h*0.7))
        tail.close(); tail.fill()
        body.setFill()
        UIBezierPath(ovalIn: CGRect(x: mid.x - w/2, y: mid.y - h/2, width: w, height: h)).fill()
        UIColor.white.setFill()
        UIBezierPath(ovalIn: CGRect(x: mid.x + w*0.15, y: mid.y - h*0.25, width: h*0.28, height: h*0.28)).fill()
        UIColor.black.setFill()
        UIBezierPath(ovalIn: CGRect(x: mid.x + w*0.22, y: mid.y - h*0.18, width: h*0.14, height: h*0.14)).fill()
        ctx?.restoreGState()
    }
}

extension Theme {
    static let creamUI = UIColor(red: 242/255, green: 240/255, blue: 235/255, alpha: 1)
    static let inkUI = UIColor(red: 20/255, green: 34/255, blue: 44/255, alpha: 1)
    static let mutedUI = UIColor(red: 86/255, green: 102/255, blue: 111/255, alpha: 1)
    static let blueUI = UIColor(red: 28/255, green: 110/255, blue: 140/255, alpha: 1)
}
