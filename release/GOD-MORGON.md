# God morgon! ☀️

Aeria+ är klar för att skickas in till Apple. Allt från natten ligger på
`main`, och Xcode Cloud bygger automatiskt en ny TestFlight-version av det.

## Det här gjorde jag i natt

**Ett automatiskt navigeringstest.** Testet trycker sig igenom appen som en
riktig användare med fjärrkontrollen: båda lägena, startsidor, filmer, serier,
sök, live-TV, guide, historik, inställningar och lägesbytet. Efter varje
knapptryckning loggar det var fokus står. Efter Back står fokus på exakt det
kort eller den knapp du kom ifrån, i varje flöde.

**Fem kodgranskningar av hela appen, ungefär 55 fynd, alla åtgärdade.** De viktigaste:
- Spelaren: kanalbyte fungerar mellan alla strömtyper, och snabba tryck byter
  en kanal i taget. Retry fortsätter där strömmen föll. En död kanal erbjuder
  Föregående/Nästa, och Menu tar dig alltid ut.
- Listor laddar inte om under dig. TV-startsidan, live-bannern och tablåerna
  uppdateras med klockan.
- Sök: TV-läget hittar kanaler på namn eller typ ("sport", "nyheter"), och
  filmsökningen blir aldrig tom.
- Leverantörer: seriebeskrivningar och avsnitt laddas även från panels som
  skickar data i ovanligt format. Lösenord med "+" fungerar. Svenska kanaler
  felklassas inte längre som utländska (t.ex. "My Kitchen").
- Affischer från TMDB måste faktiskt matcha titeln. Inga orelaterade eller
  vuxna bilder.
- Det visuella: tablåtider radbryts inte. AI-sök-reglaget är läsbart när det
  är markerat. Klick på Settings i menyn går in på sidan.

Allt är testat på GitHub: bygget, alla enhetstester, skärmbilderna och
navigeringstestet är gröna.

## Det enda du behöver göra

1. **Lägg in TMDB-nyckeln i Xcode Cloud** (då får alla affischer och
   beskrivningar):
   App Store Connect → din app → Xcode Cloud → Manage Workflows → workflowet →
   Environment → Environment Variables → lägg till `TMDB_READ_TOKEN` och
   kryssa i **Secret**. Starta sedan ett nytt bygge.
2. **Skicka in** enligt `release/SUBMIT.md`. Där finns hela checklistan och
   texterna att klistra in (`release/app-store-listing.md`).

Testa gärna TestFlight-versionen på din Apple TV innan du skickar in.
