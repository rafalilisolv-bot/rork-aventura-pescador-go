// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SwiftUI
import PhotosUI

struct Post: Decodable, Identifiable {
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

/// Autores bloqueados e itens denunciados somem na hora, antes da próxima leitura.
@Observable
final class HiddenContent {
    static let shared = HiddenContent()
    var ids: Set<String> = []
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

    @AppStorage("guest") private var guest = false

    private var demo: Bool { RorkScreenshotMode.scenario == "app-store" }

    var body: some View {
        if auth.user == nil && !demo { signInPrompt } else { feed }
    }

    private var signInPrompt: some View {
        NavigationStack {
            ContentUnavailableView {
                Label("Entre para participar", systemImage: "bubble.left.and.bubble.right.fill")
            } description: {
                Text("A Comunidade e o progresso na nuvem precisam de uma conta. Se ela já tiver um progresso salvo, ele substitui o deste aparelho.")
            } actions: {
                Button("Entrar ou criar conta") { guest = false }.buttonStyle(InkButtonStyle())
            }
            .background(Theme.cream.ignoresSafeArea())
            .navigationTitle("Comunidade")
        }
    }

    private var feed: some View {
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

    private var shown: [Post] {
        let hidden = HiddenContent.shared.ids
        return posts.filter { (filter == nil || $0.kind == filter?.rawValue) && !hidden.contains($0.id) && !hidden.contains($0.user_id) }
    }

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
                Label("\(post.comments?.count ?? 0) comentários", systemImage: "bubble.left").font(.subheadline.weight(.semibold))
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
                ForEach(["Ofensivo ou bullying", "Impróprio", "Spam ou golpe", "Dados pessoais"], id: \.self) { reason in
                    Button("Denunciar: \(reason)") {
                        run("Denúncia enviada. Vamos revisar em até 24 horas.") {
                            try await Backend.action(["action": "report", "kind": kind, "id": id, "reason": reason], auth: auth)
                            HiddenContent.shared.ids.insert(id)
                        }
                    }
                }
                Button("Bloquear \(author)", role: .destructive) {
                    run("\(author) foi bloqueado.") {
                        try await Backend.send("/rest/v1/blocks", method: "POST", body: JSONEncoder().encode(["blocked_id": authorID]), prefer: "resolution=ignore-duplicates", auth: auth)
                        HiddenContent.shared.ids.insert(authorID)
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
    @Environment(\.dismiss) private var dismiss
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
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            List {
                if !post.body.isEmpty { Text(post.body).font(.headline) }
                ForEach((post.comments ?? []).filter { !HiddenContent.shared.ids.contains($0.id) && !HiddenContent.shared.ids.contains($0.user_id) }) { c in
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

#endif
