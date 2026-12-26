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
  { title: "Localização", text: "Usamos sua localização, enquanto o jogo está aberto, para mostrar o mapa, os lagos e o clima perto de você. Coordenadas são enviadas aos serviços de mapa (OpenFreeMap) e de clima (Open-Meteo). Não criamos histórico dos seus trajetos em servidores nossos." },
  { title: "Dados salvos no aparelho", text: "Coleção, moedas, itens e níveis ficam no seu iPhone. Apagar o app apaga esses dados." },
  { title: "Game Center", text: "Se você estiver conectado, placares e conquistas são enviados ao Game Center da Apple." },
  { title: "Compras", text: "As compras são processadas pela Apple e validadas pelo RevenueCat, que recebe um identificador anônimo e os dados da compra." },
  { title: "Publicidade e rastreamento", text: "O jogo não tem anúncios, não rastreia você entre apps e não vende dados." },
  { title: "Seus direitos e suporte", text: "Para dúvidas, suporte ou pedidos sobre seus dados, escreva para o e-mail abaixo." },
];

const EN: Section[] = [
  { title: "Location", text: "While the game is open we use your location to show the map, lakes and weather near you. Coordinates are sent to the map (OpenFreeMap) and weather (Open-Meteo) services. We keep no history of your movements on our servers." },
  { title: "Data on your device", text: "Your collection, coins, gear and levels are stored on your iPhone. Deleting the app deletes them." },
  { title: "Game Center", text: "If you are signed in, scores and achievements are sent to Apple's Game Center." },
  { title: "Purchases", text: "Purchases are processed by Apple and validated by RevenueCat, which receives an anonymous identifier and purchase data." },
  { title: "Ads and tracking", text: "The game has no ads, does not track you across apps and does not sell data." },
  { title: "Your rights and support", text: "For questions, support or data requests, write to the email below." },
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
        <Block heading="Privacidade e suporte" updated="Atualizada em 23 de dezembro de 2026" sections={PT} />
        <Block heading="Privacy and support" updated="Updated December 23, 2026" sections={EN} />
      </div>
    </main>
  );
}
