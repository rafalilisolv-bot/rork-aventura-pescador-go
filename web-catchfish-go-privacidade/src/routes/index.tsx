import { createFileRoute } from "@tanstack/react-router";

import { seo } from "@/lib/seo";

const EMAIL = "rafalilisolv@icloud.com";

export const Route = createFileRoute("/")({
  head: (ctx) =>
    seo(ctx, {
      title: "Aventura Pescador GO: privacidade e suporte",
      description: "Política de privacidade e suporte do jogo Aventura Pescador GO.",
    }),
  component: Index,
});

type Section = { title: string; text: string };

const PT: Section[] = [
  { title: "Conta opcional", text: "Você pode jogar sem conta; o progresso fica só no aparelho. Se entrar com Apple ou Google (necessário para a Comunidade e o progresso na nuvem), guardamos o identificador da conta, nome e e-mail recebidos no login, seu apelido e o progresso (coleção, moedas, itens e níveis) nos servidores do jogo (Rork e Supabase)." },
  { title: "Localização", text: "Usamos sua localização, enquanto o jogo está aberto, para mostrar o mapa, os lagos e o clima. Coordenadas são enviadas aos serviços de mapa (OpenFreeMap) e de clima (Open-Meteo). Não guardamos o histórico dos seus trajetos." },
  { title: "Comunidade", text: "Apelido, textos e imagens publicados ficam visíveis a outros jogadores. Antes de aparecer, são analisados por uma IA (Google, via Vercel AI Gateway). Denúncias são enviadas ao responsável pelo jogo." },
  { title: "Regras de uso", text: "Idade mínima de 13 anos; menores de 18 precisam de autorização do responsável. Não há tolerância para conteúdo sexual ou violento, ódio, assédio, bullying, golpes, links ou dados pessoais. É possível denunciar e bloquear; denúncias são analisadas em até 24 horas e quem descumprir pode ser removido." },
  { title: "Excluir sua conta", text: "No app: Comunidade, ícone Conta, Excluir minha conta. Apaga progresso, moedas, publicações e comentários. Você também pode pedir a exclusão por e-mail." },
  { title: "Game Center e compras", text: "Placares e conquistas vão ao Game Center, se conectado. Compras são processadas pela Apple e validadas pelo RevenueCat, que recebe o identificador da conta e os dados da compra." },
  { title: "Publicidade e rastreamento", text: "O jogo não tem anúncios, não rastreia você entre apps e não vende dados." },
  { title: "Suporte", text: "Para dúvidas, denúncias ou pedidos sobre seus dados, escreva para o e-mail abaixo." },
];

const EN: Section[] = [
  { title: "Optional account", text: "You can play without an account; progress then stays on your device. If you sign in with Apple or Google (needed for the community and cloud progress), we store your account identifier, the name and email received at sign-in, your nickname and progress (collection, coins, gear and levels) on the game servers (Rork and Supabase)." },
  { title: "Location", text: "While the game is open we use your location to show the map, lakes and weather. Coordinates are sent to the map (OpenFreeMap) and weather (Open-Meteo) services. We keep no history of your movements." },
  { title: "Community", text: "Your nickname, posts and images are visible to other players. Before appearing they are reviewed by AI (Google, via Vercel AI Gateway). Reports are sent to the game owner." },
  { title: "Terms of use", text: "Minimum age 13; under 18 requires a guardian's permission. There is zero tolerance for sexual or violent content, hate, harassment, bullying, scams, links or personal data. You can report and block; reports are reviewed within 24 hours and offenders may be removed." },
  { title: "Deleting your account", text: "In the app: Comunidade, Conta icon, Excluir minha conta. This erases progress, coins, posts and comments. You can also ask by email." },
  { title: "Game Center and purchases", text: "Scores and achievements go to Game Center if signed in. Purchases are processed by Apple and validated by RevenueCat, which receives your account identifier and purchase data." },
  { title: "Ads and tracking", text: "The game has no ads, does not track you across apps and does not sell data." },
  { title: "Support", text: "For questions, reports or data requests, write to the email below." },
];

function Block({ heading, updated, sections }: { heading: string; updated: string; sections: Section[] }) {
  return (
    <section className="rounded-3xl border-4 border-[#1B1B1F] bg-white p-6 sm:p-8">
      <h2 className="text-2xl font-black">{heading}</h2>
      <p className="mt-1 text-sm opacity-60">{updated}</p>
      {sections.map((s) => (
        <div key={s.title} className="mt-5">
          <h3 className="font-bold">{s.title}</h3>
          <p className="mt-1 leading-relaxed">{s.text}</p>
        </div>
      ))}
      <a className="mt-4 inline-block font-bold underline" href={`mailto:${EMAIL}`}>
        {EMAIL}
      </a>
    </section>
  );
}

function Index() {
  return (
    <main className="min-h-screen bg-[#FFF6E6] px-4 py-10 text-[#1B1B1F]">
      <div className="mx-auto flex max-w-2xl flex-col gap-6">
        <h1 className="text-4xl font-black">
          Aventura Pescador <span className="text-[#13A4F0]">GO</span>
        </h1>
        <Block heading="Privacidade e suporte" updated="Atualizada em 31 de dezembro de 2026" sections={PT} />
        <Block heading="Privacy and support" updated="Updated December 31, 2026" sections={EN} />
      </div>
    </main>
  );
}
