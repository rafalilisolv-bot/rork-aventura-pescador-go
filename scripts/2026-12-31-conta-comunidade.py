import re,subprocess,pathlib
g=subprocess.run(['rork','skills','rork-auth','swift.md'],capture_output=True,text=True).stdout
blocks=re.findall(r'```swift\n(.*?)```',g,re.S)
kc,am=blocks[0],blocks[1]
def rep(s,old,new,count=1):
    assert s.count(old)==count,(old,s.count(old)); return s.replace(old,new)
for k in ['EXPO_PUBLIC_RORK_AUTH_URL','EXPO_PUBLIC_RORK_APP_KEY','EXPO_PUBLIC_PROJECT_ID']:
    am=rep(am,f'Config.{k}',f'Config.allValues["{k}"] ?? ""')
for a,b in [('"Invalid URL")','"Endereço inválido.")'),]:
    am=am.replace(a,b)
am=am.replace('"Sign in failed (\\(statusCode))"','"Não foi possível entrar (\\(statusCode))."').replace('"Sign in failed: \\(error.localizedDescription)"','"Não foi possível entrar: \\(error.localizedDescription)"').replace('setError(errorResponse.error)','setError("Não foi possível entrar. \\(errorResponse.error)")')
root=pathlib.Path('ios-gato-pescador/GatoPescador')
(root/'KeychainHelper.swift').write_text(kc)
(root/'AuthManager.swift').write_text(am)

def edit(name,pairs):
    p=root/name; s=p.read_text()
    for o,n in pairs: s=rep(s,o,n)
    p.write_text(s)

(root/'Backend.swift').write_text('''import Foundation

struct BackendError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Acesso ao servidor do jogo (contas, progresso e comunidade).
enum Backend {
    static var base: String { Config.allValues["EXPO_PUBLIC_SUPABASE_URL"] ?? "" }
    static var anon: String { Config.allValues["EXPO_PUBLIC_SUPABASE_ANON_KEY"] ?? "" }

    static func imageURL(_ path: String) -> URL? { URL(string: "\\(base)/storage/v1/object/public/memes/\\(path)") }

    @discardableResult
    static func send(_ path: String, method: String = "GET", body: Data? = nil, prefer: String? = nil, auth: AuthManager) async throws -> Data {
        func attempt(_ token: String) async throws -> (Data, Int) {
            guard let url = URL(string: base + path) else { throw BackendError(message: "Servidor indisponível.") }
            var r = URLRequest(url: url)
            r.httpMethod = method
            r.httpBody = body
            r.timeoutInterval = 30
            r.setValue(anon, forHTTPHeaderField: "apikey")
            r.setValue("Bearer \\(token)", forHTTPHeaderField: "Authorization")
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if let prefer { r.setValue(prefer, forHTTPHeaderField: "Prefer") }
            let (data, response) = try await URLSession.shared.data(for: r)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        guard let token = await auth.accessToken() else { throw BackendError(message: "Sem conexão com a sua conta. Tente novamente.") }
        var (data, status) = try await attempt(token)
        if status == 401, let renewed = await auth.accessToken(rejected: token) { (data, status) = try await attempt(renewed) }
        guard (200..<300).contains(status) else {
            let message = (try? JSONDecoder().decode([String: String].self, from: data))?["error"]
            throw BackendError(message: message ?? "Algo deu errado (\\(status)). Tente novamente.")
        }
        return data
    }

    static func action(_ body: [String: String], auth: AuthManager) async throws {
        try await send("/functions/v1/community", method: "POST", body: JSONEncoder().encode(body), auth: auth)
    }
}
''')

(root/'CloudSync.swift').write_text('''import Foundation
import RevenueCat

nonisolated struct CloudSave: Codable {
    var counts: [String: Int]
    var progress: Progress
    var wallet: Wallet
    var giftDay: String
    var tutorialDone: Bool
}

private nonisolated struct SaveRow: Codable { let data: CloudSave }
private nonisolated struct SaveUpload: Encodable { let user_id: String; let data: CloudSave; let updated_at: String }
private nonisolated struct ProfileRow: Decodable { let nickname: String }

/// Mantém o progresso do aparelho igual ao da conta.
@Observable
final class CloudSync {
    enum State { case loading, needsProfile, ready, failed(String) }
    var state: State = .loading
    var nickname = UserDefaults.standard.string(forKey: "nickname") ?? ""

    @ObservationIgnored private var auth: AuthManager?
    @ObservationIgnored private var store: GameStore?
    @ObservationIgnored private var userID = ""
    @ObservationIgnored private var pending: Task<Void, Never>?

    private var defaults: UserDefaults { .standard }

    func start(auth: AuthManager, store: GameStore, userID: String) async {
        self.auth = auth; self.store = store; self.userID = userID
        state = .loading
        store.onChange = { [weak self] in self?.schedule() }
        let owner = defaults.string(forKey: "save_owner") ?? ""
        do {
            let data = try await Backend.send("/rest/v1/saves?select=data&user_id=eq.\\(userID)", auth: auth)
            let remote = try JSONDecoder().decode([SaveRow].self, from: data).first?.data
            let dirty = defaults.bool(forKey: "save_dirty")
            if let remote, !(owner == userID && dirty) {
                store.apply(remote)
                defaults.set(userID, forKey: "save_owner")
            } else {
                // Conta nova: aproveita o que já foi jogado neste aparelho, se não for de outra conta.
                if !owner.isEmpty, owner != userID { store.reset() }
                defaults.set(userID, forKey: "save_owner")
                try await push()
            }
            let profile = try JSONDecoder().decode([ProfileRow].self, from: await Backend.send("/rest/v1/profiles?select=nickname&user_id=eq.\\(userID)", auth: auth))
            if let p = profile.first {
                setNickname(p.nickname)
                state = .ready
            } else {
                state = .needsProfile
            }
            if Purchases.isConfigured { _ = try? await Purchases.shared.logIn(userID) }
        } catch {
            // Sem internet: quem já entrou neste aparelho continua jogando e sincroniza depois.
            if owner == userID, !nickname.isEmpty { state = .ready }
            else { state = .failed(error.localizedDescription) }
        }
    }

    func setNickname(_ name: String) {
        nickname = name
        defaults.set(name, forKey: "nickname")
    }

    private func schedule() {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            try? await self?.push()
        }
    }

    /// Envia o progresso agora (também ao sair do app).
    func push() async throws {
        guard let auth, let store, !userID.isEmpty, defaults.string(forKey: "save_owner") == userID else { return }
        let snapshot = store.snapshot()
        let body = try JSONEncoder().encode(SaveUpload(user_id: userID, data: snapshot, updated_at: Date.now.ISO8601Format()))
        defaults.set(false, forKey: "save_dirty")
        do {
            try await Backend.send("/rest/v1/saves?on_conflict=user_id", method: "POST", body: body, prefer: "resolution=merge-duplicates", auth: auth)
        } catch {
            defaults.set(true, forKey: "save_dirty")
            throw error
        }
    }

    /// Apaga o que ficou neste aparelho depois de sair ou excluir a conta.
    func forget() async {
        pending?.cancel()
        userID = ""
        store?.onChange = nil
        store?.reset()
        for key in ["save_owner", "save_dirty", "nickname"] { defaults.removeObject(forKey: key) }
        nickname = ""
        state = .loading
        if Purchases.isConfigured { _ = try? await Purchases.shared.logOut() }
    }
}
''')

(root/'AccountGate.swift').write_text('''import SwiftUI

/// Só deixa jogar com uma conta: entrada, apelido e sincronização.
struct AccountGate: View {
    @Environment(AuthManager.self) private var auth
    @Environment(CloudSync.self) private var sync
    @Environment(GameStore.self) private var store
    @Environment(\\.scenePhase) private var phase

    var body: some View {
        @Bindable var auth = auth
        Group {
            if RorkScreenshotMode.scenario == "app-store" {
                if RorkScreenshotMode.target == "login" { SignInView().screenshotScreen("login", scenario: "app-store") }
                else { ContentView() }
            } else if let user = auth.user {
                switch sync.state {
                case .ready: ContentView()
                case .needsProfile: ProfileSetupView()
                case .loading: waiting.task(id: user.id) { await sync.start(auth: auth, store: store, userID: user.id) }
                case .failed(let message): retry(message, user.id)
                }
            } else if auth.isLoading {
                waiting
            } else {
                SignInView()
            }
        }
        .alert("Não foi possível entrar", isPresented: $auth.showError) {
            Button("OK", role: .cancel) {}
        } message: { Text(auth.errorMessage) }
        .onChange(of: phase) { _, new in
            if new == .background { Task { try? await sync.push() } }
        }
    }

    private var waiting: some View {
        ProgressView("Carregando sua conta…")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.cream.ignoresSafeArea())
    }

    private func retry(_ message: String, _ id: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.exclamationmark").font(.system(size: 44))
            Text(message).multilineTextAlignment(.center)
            Button("Tentar de novo") { Task { await sync.start(auth: auth, store: store, userID: id) } }
                .buttonStyle(InkButtonStyle())
            Button("Sair") { Task { await auth.signOut(); await sync.forget() } }
        }
        .padding(32).frame(maxWidth: 480).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.cream.ignoresSafeArea())
    }
}

struct SignInView: View {
    @Environment(AuthManager.self) private var auth
    @State private var showPrivacy = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x081720), Color(hex: 0x15485C)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 14) {
                Spacer()
                Image(systemName: "water.waves").font(.system(size: 52, weight: .semibold)).foregroundStyle(Theme.yellow)
                Text("Aventura Pescador GO").font(.system(size: 34, weight: .bold)).multilineTextAlignment(.center)
                Text("Explore sua cidade, descubra espécies raras e troque estratégias com outros pescadores.")
                    .font(.system(size: 17)).multilineTextAlignment(.center).opacity(0.75)
                Spacer()
                if auth.isSigningIn { ProgressView().tint(.white) }
                button("Continuar com a Apple", provider: "apple", background: .white, foreground: .black) {
                    Image(systemName: "apple.logo")
                }
                button("Continuar com o Google", provider: "google", background: .white, foreground: .black) {
                    Text("G").font(.system(size: 19, weight: .bold)).foregroundStyle(Color(hex: 0x4285F4))
                }
                Text("Seu progresso fica salvo na sua conta. A partir de 13 anos.")
                    .font(.footnote).opacity(0.7)
                Button("Privacidade e regras") { showPrivacy = true }.font(.footnote.weight(.semibold))
            }
            .foregroundStyle(.white)
            .padding(28).frame(maxWidth: 440)
        }
        .sheet(isPresented: $showPrivacy) { PrivacyView() }
    }

    private func button(_ title: String, provider: String, background: Color, foreground: Color, @ViewBuilder icon: () -> some View) -> some View {
        Button { Task { await auth.signIn(provider: provider) } } label: {
            HStack(spacing: 8) { icon(); Text(title) }
                .font(.system(size: 18, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(background, in: RoundedRectangle(cornerRadius: 12))
                .foregroundStyle(foreground)
        }
        .disabled(auth.isSigningIn)
    }
}

struct ProfileSetupView: View {
    @Environment(AuthManager.self) private var auth
    @Environment(CloudSync.self) private var sync
    @State private var name = ""
    @State private var accepted = false
    @State private var busy = false
    @State private var message: String?
    @State private var showPrivacy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Seu nome no lago").font(.system(size: 30, weight: .bold))
                Text("Escolha um apelido. Não use seu nome completo: ele aparece para outros jogadores.").foregroundStyle(Theme.muted)
                TextField("Apelido (3 a 20 caracteres)", text: $name)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .padding(14).inkCard(radius: 12)
                Text("Regras da comunidade").font(.headline)
                Text("Respeito acima de tudo. Proibido: conteúdo sexual ou violento, ódio, bullying, golpes, links e dados pessoais (telefone, rede social, endereço, escola ou local). Publicações são analisadas por uma IA (Google, via Vercel AI Gateway) antes de aparecer. Quem descumprir pode ser removido.")
                    .font(.subheadline)
                Toggle("Tenho 13 anos ou mais (menores de 18, com autorização do responsável), aceito as regras e a análise das minhas publicações.", isOn: $accepted)
                    .font(.subheadline).tint(Theme.blue)
                Button("Ler privacidade") { showPrivacy = true }
                if let message { Text(message).foregroundStyle(Theme.red).font(.subheadline) }
                Button(busy ? "Salvando…" : "Entrar no jogo") { save() }
                    .buttonStyle(InkButtonStyle())
                    .disabled(!accepted || name.trimmingCharacters(in: .whitespaces).count < 3 || busy)
                    .opacity(accepted && name.count >= 3 ? 1 : 0.5)
                Button("Usar outra conta") { Task { await auth.signOut(); await sync.forget() } }
                    .frame(maxWidth: .infinity)
            }
            .padding(24).frame(maxWidth: 520).frame(maxWidth: .infinity)
            .foregroundStyle(Theme.ink)
        }
        .background(Theme.cream.ignoresSafeArea())
        .sheet(isPresented: $showPrivacy) { PrivacyView() }
    }

    private func save() {
        let clean = name.trimmingCharacters(in: .whitespaces)
        busy = true; message = nil
        Task {
            defer { busy = false }
            do {
                try await Backend.action(["action": "profile", "nickname": clean], auth: auth)
                sync.setNickname(clean)
                sync.state = .ready
            } catch { message = error.localizedDescription }
        }
    }
}

struct AccountSheet: View {
    @Environment(AuthManager.self) private var auth
    @Environment(CloudSync.self) private var sync
    @Environment(\\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @State private var busy = false
    @State private var message: String?
    @State private var showPrivacy = false

    var body: some View {
        NavigationStack {
            List {
                Section("Conta") {
                    LabeledContent("Apelido", value: sync.nickname)
                    if let email = auth.user?.email, !email.isEmpty { LabeledContent("E-mail", value: email) }
                }
                Section {
                    Button("Privacidade e regras") { showPrivacy = true }
                    if let mail = URL(string: "mailto:rafalilisolv@icloud.com") { Link("Falar com o suporte", destination: mail) }
                    Button("Sair da conta") { signOut() }
                }
                Section {
                    Button("Excluir minha conta", role: .destructive) { confirmDelete = true }
                } footer: {
                    Text("Apaga para sempre progresso, moedas, publicações e comentários. Compras já cobradas não são reembolsadas pelo app.")
                }
                if let message { Text(message).foregroundStyle(.red) }
            }
            .disabled(busy)
            .overlay { if busy { ProgressView() } }
            .toolbar { Button("Fechar") { dismiss() } }
            .navigationTitle("Sua conta")
            .confirmationDialog("Excluir conta e todos os dados?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Excluir definitivamente", role: .destructive) { delete() }
            }
            .sheet(isPresented: $showPrivacy) { PrivacyView() }
        }
    }

    private func signOut() {
        busy = true; message = nil
        Task {
            defer { busy = false }
            do {
                try await sync.push()
                await auth.signOut()
                await sync.forget()
            } catch { message = "Não foi possível salvar seu progresso. Conecte-se à internet antes de sair." }
        }
    }

    private func delete() {
        busy = true; message = nil
        Task {
            defer { busy = false }
            do {
                try await Backend.action(["action": "delete_account"], auth: auth)
                await sync.forget()
                await auth.signOut()
            } catch { message = error.localizedDescription }
        }
    }
}
''')

(root/'Community.swift').write_text('''import SwiftUI
import PhotosUI

nonisolated struct Post: Decodable, Identifiable {
    struct Comment: Decodable, Identifiable {
        let id: String, user_id: String, nickname: String, body: String, created_at: String
    }
    let id: String, user_id: String, nickname: String, kind: String, body: String
    let image_path: String?
    let created_at: String
    var comments: [Comment]?
}

enum PostKind: String, CaseIterable, Identifiable {
    case dica, experiencia, meme
    var id: String { rawValue }
    var title: String { self == .dica ? "Dica" : self == .experiencia ? "Experiência" : "Meme" }
    var icon: String { self == .dica ? "lightbulb.fill" : self == .experiencia ? "text.bubble.fill" : "face.smiling.fill" }
}

struct CommunityView: View {
    @Environment(AuthManager.self) private var auth
    @State private var posts: [Post] = []
    @State private var filter: PostKind?
    @State private var loading = false
    @State private var message: String?
    @State private var composing = false
    @State private var account = false
    @State private var open: String?

    private var demo: Bool { RorkScreenshotMode.scenario == "app-store" }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    Picker("Filtro", selection: $filter) {
                        Text("Tudo").tag(PostKind?.none)
                        ForEach(PostKind.allCases) { Text($0.title).tag(PostKind?.some($0)) }
                    }
                    .pickerStyle(.segmented)
                    if let message { Text(message).foregroundStyle(Theme.red).font(.subheadline) }
                    if loading && posts.isEmpty { ProgressView().padding(40) }
                    else if shown.isEmpty {
                        ContentUnavailableView("Nada por aqui ainda", systemImage: "bubble.left.and.bubble.right", description: Text("Compartilhe a primeira estratégia do lago."))
                    }
                    ForEach(shown) { post in card(post) }
                }
                .padding(16).frame(maxWidth: 640).frame(maxWidth: .infinity)
            }
            .background(Theme.cream.ignoresSafeArea())
            .navigationTitle("Comunidade")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { account = true } label: { Label("Conta", systemImage: "person.crop.circle") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { composing = true } label: { Label("Publicar", systemImage: "square.and.pencil") }
                }
            }
            .refreshable { await load() }
            .task { await load() }
            .sheet(isPresented: $composing, onDismiss: { Task { await load() } }) { ComposeView() }
            .sheet(isPresented: $account) { AccountSheet() }
            .sheet(item: Binding(get: { posts.first { $0.id == open } }, set: { open = $0?.id })) { post in
                CommentsView(post: post, reload: load)
            }
        }
    }

    private var shown: [Post] { posts.filter { filter == nil || $0.kind == filter?.rawValue } }

    private func card(_ post: Post) -> some View {
        let kind = PostKind(rawValue: post.kind) ?? .dica
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(post.nickname).font(.headline)
                Label(kind.title, systemImage: kind.icon).font(.caption.weight(.semibold)).foregroundStyle(Theme.blue)
                Spacer()
                ModerationMenu(kind: "post", id: post.id, authorID: post.user_id, author: post.nickname, reload: load)
            }
            if !post.body.isEmpty { Text(post.body) }
            if let path = post.image_path, let url = Backend.imageURL(path) {
                AsyncImage(url: url) { image in image.resizable().scaledToFit() } placeholder: { ProgressView().frame(maxWidth: .infinity, minHeight: 160) }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            Button { open = post.id } label: {
                Label("\\(post.comments?.count ?? 0) comentários", systemImage: "bubble.left").font(.subheadline.weight(.semibold))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).inkCard(radius: 16)
        .foregroundStyle(Theme.ink)
    }

    private func load() async {
        if demo {
            posts = [
                Post(id: "1", user_id: "a", nickname: "mare_alta", kind: "dica", body: "Linha Trançada antes de ir atrás dos épicos: o peixe foge bem menos.", image_path: nil, created_at: "", comments: []),
                Post(id: "2", user_id: "b", nickname: "noturno07", kind: "experiencia", body: "Peguei o Vaga-lume Aquático depois de três noites tentando. Valeu cada lance.", image_path: nil, created_at: "", comments: []),
                Post(id: "3", user_id: "c", nickname: "anzol.torto", kind: "meme", body: "Eu: só mais um lance. O lago: descansando por 30 minutos.", image_path: nil, created_at: "", comments: []),
            ]
            return
        }
        loading = true
        defer { loading = false }
        do {
            let data = try await Backend.send("/rest/v1/posts?select=*,comments(*)&order=created_at.desc&comments.order=created_at.asc&limit=50", auth: auth)
            posts = try JSONDecoder().decode([Post].self, from: data)
            message = nil
        } catch is CancellationError {
        } catch { message = error.localizedDescription }
    }
}

/// Denunciar, bloquear ou apagar (exigência da App Store para conteúdo de usuários).
struct ModerationMenu: View {
    let kind: String
    let id: String
    let authorID: String
    let author: String
    let reload: () async -> Void
    @Environment(AuthManager.self) private var auth
    @State private var message: String?

    var body: some View {
        Menu {
            if authorID == auth.user?.id {
                Button("Apagar", role: .destructive) { run("Publicação apagada.") { try await Backend.action(["action": "delete", "kind": kind, "id": id], auth: auth) } }
            } else {
                ForEach(["Ofensivo ou bullying", "Impróprio", "Spam ou golpe", "Dados pessoais"], id: \\.self) { reason in
                    Button("Denunciar: \\(reason)") {
                        run("Denúncia enviada. Vamos revisar em até 24 horas.") {
                            try await Backend.action(["action": "report", "kind": kind, "id": id, "reason": reason], auth: auth)
                        }
                    }
                }
                Button("Bloquear \\(author)", role: .destructive) {
                    run("\\(author) foi bloqueado.") {
                        try await Backend.send("/rest/v1/blocks", method: "POST", body: JSONEncoder().encode(["blocked_id": authorID]), prefer: "resolution=ignore-duplicates", auth: auth)
                    }
                }
            }
        } label: {
            Image(systemName: "ellipsis").frame(width: 44, height: 32)
        }
        .accessibilityLabel("Opções")
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil; Task { await reload() } } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func run(_ success: String, _ work: @escaping () async throws -> Void) {
        Task {
            do { try await work(); message = success }
            catch { message = error.localizedDescription }
        }
    }
}

struct ComposeView: View {
    @Environment(AuthManager.self) private var auth
    @Environment(\\.dismiss) private var dismiss
    @State private var kind = PostKind.dica
    @State private var text = ""
    @State private var item: PhotosPickerItem?
    @State private var jpeg: Data?
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                Picker("Tipo", selection: $kind) { ForEach(PostKind.allCases) { Text($0.title).tag($0) } }
                    .pickerStyle(.segmented)
                TextField("O que você quer compartilhar?", text: $text, axis: .vertical).lineLimit(4...8)
                PhotosPicker(selection: $item, matching: .images) { Label(jpeg == nil ? "Adicionar imagem ou meme" : "Trocar imagem", systemImage: "photo") }
                if let jpeg, let image = UIImage(data: jpeg) {
                    Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 240)
                    Button("Remover imagem", role: .destructive) { self.jpeg = nil; item = nil }
                }
                Text("Não publique fotos de pessoas, endereços nem dados pessoais.").font(.footnote).foregroundStyle(.secondary)
                if let message { Text(message).foregroundStyle(.red) }
            }
            .navigationTitle("Publicar").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if busy { ProgressView() }
                    else { Button("Enviar") { send() }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && jpeg == nil) }
                }
            }
            .onChange(of: item) { _, new in
                Task {
                    guard let data = try? await new?.loadTransferable(type: Data.self), let image = UIImage(data: data) else { return }
                    jpeg = Self.compress(image)
                }
            }
        }
    }

    /// Redesenha a imagem: reduz o tamanho e remove localização e outros metadados.
    private static func compress(_ image: UIImage) -> Data? {
        let scale = min(1, 1080 / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.75) { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    private func send() {
        busy = true; message = nil
        var body = ["action": "post", "kind": kind.rawValue, "body": String(text.prefix(600))]
        if let jpeg { body["image"] = jpeg.base64EncodedString() }
        Task {
            defer { busy = false }
            do { try await Backend.action(body, auth: auth); dismiss() }
            catch { message = error.localizedDescription }
        }
    }
}

struct CommentsView: View {
    let post: Post
    let reload: () async -> Void
    @Environment(AuthManager.self) private var auth
    @Environment(\\.dismiss) private var dismiss
    @State private var text = ""
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            List {
                if !post.body.isEmpty { Text(post.body).font(.headline) }
                ForEach(post.comments ?? []) { c in
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.nickname).font(.subheadline.weight(.bold))
                            Text(c.body)
                        }
                        Spacer()
                        ModerationMenu(kind: "comment", id: c.id, authorID: c.user_id, author: c.nickname, reload: reload)
                    }
                }
                if let message { Text(message).foregroundStyle(.red) }
            }
            .safeAreaInset(edge: .bottom) {
                HStack {
                    TextField("Escreva um comentário", text: $text, axis: .vertical).textFieldStyle(.roundedBorder)
                    if busy { ProgressView() }
                    else { Button("Enviar") { send() }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
                }
                .padding(12).background(.bar)
            }
            .navigationTitle("Comentários").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Fechar") { dismiss() } }
        }
    }

    private func send() {
        busy = true; message = nil
        Task {
            defer { busy = false }
            do {
                try await Backend.action(["action": "comment", "id": post.id, "body": String(text.prefix(300))], auth: auth)
                text = ""
                await reload()
            } catch { message = error.localizedDescription }
        }
    }
}
''')

edit('GatoPescadorApp.swift',[
 ('    @State private var purchases = PurchaseService()\n','    @State private var purchases = PurchaseService()\n    @State private var auth = AuthManager()\n    @State private var sync = CloudSync()\n'),
 ('            ContentView()\n','            AccountGate()\n                .environment(auth)\n                .environment(sync)\n')])
edit('ContentView.swift',[
 ('                    .tabItem { Label("Coleção", systemImage: "fish.fill") }\n','                    .tabItem { Label("Coleção", systemImage: "fish.fill") }\n                CommunityView()\n                    .screenshotScreen("community", scenario: "app-store")\n                    .tag("community")\n                    .tabItem { Label("Comunidade", systemImage: "bubble.left.and.bubble.right.fill") }\n')])
edit('Missions.swift',[
 ('    private let wkey = "wallet_v1"\n','    private let wkey = "wallet_v1"\n    @ObservationIgnored var onChange: (() -> Void)?\n'),
 ('        lastGiftDay = Holiday.dayKey(now)\n        UserDefaults.standard.set(lastGiftDay, forKey: "holiday_gift_day")\n','        lastGiftDay = Holiday.dayKey(now)\n        UserDefaults.standard.set(lastGiftDay, forKey: "holiday_gift_day")\n'),
 ('    private func save() {\n','''    // MARK: Conta
    func snapshot() -> CloudSave {
        CloudSave(counts: counts, progress: progress, wallet: wallet, giftDay: lastGiftDay, tutorialDone: UserDefaults.standard.bool(forKey: "tutorial_done"))
    }
    func apply(_ s: CloudSave) {
        counts = s.counts; progress = s.progress; wallet = s.wallet
        lastGiftDay = s.giftDay
        UserDefaults.standard.set(s.giftDay, forKey: "holiday_gift_day")
        UserDefaults.standard.set(s.tutorialDone, forKey: "tutorial_done")
        persist()
        UserDefaults.standard.set(false, forKey: "save_dirty")
        touchDay()
    }
    func reset() {
        apply(CloudSave(counts: [:], progress: Progress(), wallet: Wallet(), giftDay: "", tutorialDone: false))
    }
    /// Avisa que há algo novo para enviar à conta.
    func changed() {
        UserDefaults.standard.set(true, forKey: "save_dirty")
        onChange?()
    }

    private func save() {
        persist()
        changed()
    }

    private func persist() {
'''),
 ('        addCoins(Holiday.giftCoins)\n','        addCoins(Holiday.giftCoins)\n'),
 ('Button("Legal!")','Button("Continuar")'),
])
edit('ContentView.swift',[('                    tutorialDone = true\n','                    tutorialDone = true\n                    store.changed()\n')])
edit('TutorialView.swift',[
 ('"Miau! Eu sou o Gato Pescador. Que bom ter você aqui! Vou te ensinar a pescar."','"Eu sou o Gato Pescador. Há espécies neste mundo que poucos já viram. Vou mostrar como encontrá-las."'),
 ('Eu lanço a linha e torço os bigodes!','Eu lanço a linha, e o resto depende do seu equipamento.'),
 ('"Cumpra missões para liberar peixes novos. Agora vamos pescar, parceiro!"','"Missões liberam espécies novas. Na Comunidade, troque estratégias com outros pescadores. Boa pesca."'),
 ('"Vamos pescar!"','"Começar"')])
edit('CatchView.swift',[('"NOVO!"','"NOVO"')])

# Visual mais sóbrio
edit('Theme.swift',[('0xFFF6E6','0xF2F0EB'),('0x1B1B1F','0x14222C'),('0x6B6470','0x56666F'),('0x13A4F0','0x1C6E8C'),('0x3FC6E8','0x2F9DB5'),('0xF5C84B','0xE2A93B'),('0xB445C4','0x6B4A8E'),('0xED1C24','0xB93A36'),
 ('.stroke(Theme.ink, lineWidth: 3))\n            .background(RoundedRectangle(cornerRadius: radius).fill(Theme.ink).offset(x: 3, y: 5))','.stroke(Theme.ink.opacity(0.14), lineWidth: 1))\n            .shadow(color: Theme.ink.opacity(0.12), radius: 10, y: 4)'),
 ('RoundedRectangle(cornerRadius: 22).fill(color))\n            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Theme.ink, lineWidth: 3))\n            .background(RoundedRectangle(cornerRadius: 22).fill(Theme.ink).offset(y: configuration.isPressed ? 1 : 5))\n            .offset(y: configuration.isPressed ? 4 : 0)','RoundedRectangle(cornerRadius: 14).fill(color))\n            .scaleEffect(configuration.isPressed ? 0.97 : 1)\n            .opacity(configuration.isPressed ? 0.85 : 1)'),
 ('size: 20, weight: .heavy','size: 18, weight: .semibold')])
for p in root.glob('*.swift'):
    s=p.read_text(); n=s.replace(', design: .rounded','').replace('stroke(Theme.ink, lineWidth: 3)','stroke(Theme.ink.opacity(0.25), lineWidth: 1)').replace('stroke(Theme.ink, lineWidth: 2.5)','stroke(Theme.ink.opacity(0.25), lineWidth: 1)')
    if n!=s: p.write_text(n)

# Descrições num tom menos infantil
D={
'melodia':"Nasceu do sonho sustentado de Lorna Mikalle. Séria e determinada a alcançar seus objetivos, ela só deixa o sorriso escapar quando toca piano. Às 18h30, uma nota dessa canção ganhou vida no lago.",
'fogo':"A cauda arde como brasa. Nada em zigue-zague e não dá segunda chance a quem hesita.",
'dourado':"Carrega uma coroa recuperada do fundo. Só se mostra no pôr do sol.",
'lua':"Reflete a lua com tanta precisão que muitos a confundem com a própria água.",
'arcoiris':"Uma das capturas mais disputadas: cada escama guarda uma cor. Surge a qualquer hora, para quem persiste.",
'estrela':"Caiu do céu direto no lago. Discreto, só aparece para quem presta atenção.",
'chuvisco':"Só sobe quando a chuva quebra a superfície. Conhece cada tempestade.",
'girino':"Em plena metamorfose: ainda escolhendo o que vai se tornar.",
'pulinho':"Inquieto e veloz. Salta tão alto que desafia qualquer linha.",
'baiacu':"Infla para parecer maior do que é. Funciona mais do que deveria.",
'abissal':"Vive onde a luz não chega e carrega a própria lanterna.",
'algodao':"Parece flutuar entre as pedras. Calmo até sentir a linha.",
'cometa':"Corta o lago tão rápido que deixa um rastro dourado.",
'coral':"Camufla-se nas cores do recife e desaparece num piscar.",
'pipoca':"Imprevisível: muda de direção quando parece já estar fisgado.",
'esmeralda':"Escamas verdes que já viraram lenda entre pescadores.",
'dragao':"Solta rajadas de bolhas coloridas. Os veteranos juram que descende de um mito.",
'cristal':"Feito de gelo e luz. Quando passa, o lago inteiro silencia.",
'vagalume':"Sinaliza no escuro com pulsos de luz que só a noite revela.",
'sonambulo':"Nada adormecido e acorda em águas onde nunca esteve.",
'cafe':"Morador das primeiras horas, lento até o sol firmar.",
'alvorada':"Surge com o primeiro raio e some com a primeira sombra.",
'pirata':"Guarda uma rota de tesouro que ninguém conseguiu decifrar.",
'viajante':"Já cruzou incontáveis lagos. Cada listra é um lugar.",
'trofeu':"Só aparece para quem já provou conhecer o lago.",
'calendario':"Registra cada retorno. Recompensa a constância.",
}
p=root/'Species.swift'; s=p.read_text()
for k,v in D.items():
    s,n=re.subn(r'(id: "%s", name: "[^"]*", desc: ")[^"]*"'%k, lambda m:m.group(1)+v+'"', s); assert n==1,k
p.write_text(s)

# Privacidade no app
s=(root/'ShopView.swift').read_text()
a=s.index('                Text("Coleção, moedas e níveis ficam salvos'); b=s.index('                Text("Compras são processadas')
s=s[:a]+'''                Text("Para jogar, você entra com Apple ou Google. Guardamos o identificador da conta, o e-mail, seu apelido e o progresso (coleção, moedas, itens e níveis) no servidor do jogo. Game Center recebe placares e conquistas, se você estiver conectado.")
                Text("Na Comunidade, textos e imagens que você publica ficam visíveis a outros jogadores e são analisados por uma IA (Google, via Vercel AI Gateway) antes de aparecer. Você pode denunciar, bloquear e apagar. Proibido conteúdo sexual, violento, de ódio, bullying, golpes, links e dados pessoais.")
                Text("Excluir a conta, em Comunidade > Conta, apaga seus dados do jogo. Suporte: rafalilisolv@icloud.com")
'''+s[b:]
s=s.replace('recebe um identificador anônimo e os dados da compra','recebe o identificador da sua conta e os dados da compra')
(root/'ShopView.swift').write_text(s)
edit('GatoPescador.entitlements',[('	<key>com.apple.developer.game-center</key>','	<key>com.apple.developer.applesignin-placeholder</key>\n	<key>com.apple.developer.game-center</key>')] if False else [('	<key>com.apple.developer.game-center</key>\n	<true/>\n','	<key>com.apple.developer.game-center</key>\n	<true/>\n	<key>keychain-access-groups</key>\n	<array>\n		<string>$(AppIdentifierPrefix)$(CFBundleIdentifier)</string>\n	</array>\n')])
