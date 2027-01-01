// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SwiftUI

/// Entrada (com conta ou como convidado), apelido e sincronização.
struct AccountGate: View {
    @Environment(AuthManager.self) private var auth
    @Environment(CloudSync.self) private var sync
    @Environment(GameStore.self) private var store
    @Environment(\.scenePhase) private var phase
    @AppStorage("guest") private var guest = false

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
            } else if guest {
                ContentView()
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
    @AppStorage("guest") private var guest = false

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
                Button("Jogar sem conta") { guest = true }
                    .font(.system(size: 18, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.5), lineWidth: 1.5))
                    .disabled(auth.isSigningIn)
                Text("Com conta, seu progresso fica salvo na nuvem e você participa da Comunidade. A partir de 13 anos.")
                    .multilineTextAlignment(.center)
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
                Button("Voltar") { Task { await auth.signOut(); await sync.forget(keepProgress: true) } }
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
    @Environment(\.dismiss) private var dismiss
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

#endif
