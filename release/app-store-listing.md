# App Store Connect — listing draft (Aeria+)

Paste into App Store Connect. Bundle id `com.aeriaplus.appletv`, category
Entertainment, primary language English.

---

## Name

**Aeria+** (6 chars — well under the 30-char limit).

> Trademark note: "Aeria Games" is an existing games company. A tvOS IPTV player
> is a different class of goods and the "+" differentiates, but if Apple or a
> rights-holder ever objects, `Aeria TV` / `Aeria Player` are fallbacks that need
> no code change (only `CFBundleDisplayName` + the listing).

## Subtitle (30 chars max)

`Your IPTV, done beautifully` (26)

## Promotional text (170 chars, editable any time without review)

> Built for picture, for sound, and for the silence between them. Connect your own
> IPTV service and watch it like a modern streaming app — artwork, guide, resume, search.

## Description

> **We provide the player. You choose what to watch.**
> Aeria+ is a player for the IPTV service you already subscribe to. It provides,
> hosts, and controls no channels or content of its own — you connect your own
> source, and it turns it into something that feels like a modern streaming app
> instead of a spreadsheet.
>
> **Bring your own source**
> Connect with Xtream Codes or an M3U playlist URL. Your details are stored
> securely on your Apple TV and are only ever sent to your provider.
>
> **Two apps in one**
> Open TV Channels for live TV — a Home built around what's on right now on the
> channels you watch, a guide you can preview from, and one click to tune in.
> Open Movies & Series for everything on demand — ranked for you, browsable by
> collection and genre, with resume and Up Next.
>
> **Never miss the start**
> Pick a programme in the guide or on a channel's page and Aeria+ tells you when
> it begins — over whatever you're watching — and takes you there in one click.
> Flip back to the channel you were on with Last Channel.
>
> **It cleans up the mess**
> "SE | Channel One HD [1080p]" becomes "Channel One", and the same channel listed
> three times shows once, in its best quality. Episodes are matched into seasons.
> Languages, subtitle tracks, quality and year are detected automatically.
>
> **Built for the Siri Remote**
> Continue Watching, Tonight, Starting Soon. Movie and series pages with resume,
> favorites and episode lists. The native Apple TV player, with subtitle and audio
> track selection.
>
> **Search the way you think**
> Ask for "a scary movie with Swedish subtitles" or "something under two hours"
> and it works out what you mean, then shows you exactly which filters it applied.
>
> **Private by design**
> No account. No analytics. No ads. Nothing is sent anywhere except your own
> provider. Optional AI-assisted search sends only your words and your library's
> genre/language list — never credentials, links, or history.
>
> Aeria+ is not affiliated with any IPTV service and includes no channel lists.
> We take no responsibility for content that third parties choose to view through
> the player.

## Keywords (100 chars, comma-separated, no spaces after commas)

`iptv,m3u,xtream,player,playlist,epg,tv guide,live tv,stream,m3u8,xmltv`

## Version / build

`MARKETING_VERSION` = **1.0**, `CURRENT_PROJECT_VERSION` = **1** (both in `project.yml`).
Every upload to App Store Connect needs a build number higher than the last one
accepted — bump `CURRENT_PROJECT_VERSION` (`"2"`, `"3"`, …) and re-run `xcodegen`
before re-archiving. `MARKETING_VERSION` only changes for a user-visible release.

## "What's New in This Version" (release notes)

> First release. Connect your IPTV service and watch it like a modern streaming app.

## Category

Primary: **Entertainment**. Leave the secondary category blank (or "Utilities").

## Age rating

Answer the questionnaire for the app itself (which ships no content):
- All violence / sexual content / profanity / drugs / horror categories → **None**.
- **Unrestricted Web Access → No.** It is not a browser; it only contacts the
  IPTV service the user configures.
- Gambling, contests, unrestricted access → **No**.
- If asked whether the app can display user-generated or unmoderated content:
  the streams come from the user's own subscription. Note the built-in
  **"Hide adult categories"** filter (on by default) and the optional
  **Parental PIN**.

Expect Apple to land on **17+** for an IPTV player regardless — content the app
plays isn't moderated by Apple. That's the correct and expected outcome; the
parental controls back it up.

## App Privacy ("Data Not Collected")

Select **Data Not Collected**. Verify against the built binary before submitting:
- One SPM dependency: **VLCKitSPM** (bundled media decoder, no network, no
  telemetry). No analytics SDK, no ad SDK, no crash reporter. ✅
- Credentials (Xtream user/pass, M3U URL, optional TMDB/Claude keys): **Keychain
  only**, never transmitted except to their own service. ✅
- TMDB enrichment (on by default): each request sends only a **title + year**. No
  user identifier, no provider details, no watch history. Uses the app's bundled
  read token or the user's own key.
- AI-assisted search: **off by default**; when on, sends only the query string +
  the library's genre/language vocabulary. Requires the user's own Claude key.
- Catalog cache + preferences + watch progress: local files / `UserDefaults` /
  Keychain on the device only. No iCloud, no server.

## Export compliance

Uses only standard HTTPS / system crypto → typically "No" to the custom-encryption
question (`ITSAppUsesNonExemptEncryption = false`).

## Required URLs — GitHub Pages

Hosting is the repo's `docs/` folder on GitHub Pages (see `release/SUBMIT.md` step 1).
The repo is already named **`aeria`** (`github.com/DS2877/aeria`), so:

- **Privacy Policy URL:** `https://ds2877.github.io/aeria/privacy-policy.html`
- **Support URL:** `https://ds2877.github.io/aeria/support.html`
- **Marketing URL** (optional field): `https://ds2877.github.io/aeria/`

Later, point `aeriaplus.se` at Pages with a `docs/CNAME` file containing
`aeriaplus.se` and the DNS records GitHub shows you.

**Support email:** the pages use `info@aeriaplus.se`. Apple emails the support
address during review and may verify it. If that mailbox isn't live yet, either
stand it up now or do a find-and-replace in `docs/privacy-policy.html`,
`docs/support.html`, `docs/index.html` and the review notes with an address you
control (your Gmail is fine for a first release).

After Pages builds (~1 min), open all three URLs in a browser and confirm they render.

## App Review notes (paste into the review notes field)

> **What this app is:** an IPTV **player only**. It ships with no channels, no
> playlists, no streams, and no content of any kind. It does not sell, host,
> aggregate, or recommend media. The user brings an IPTV service they already
> subscribe to (Xtream Codes credentials or an M3U playlist URL); the app fetches
> that user's own list, tidies the naming, and plays it with a native interface.
> It is the same category as a media player or a browser: neutral software,
> user-supplied content.
>
> **Reviewing without credentials:** on the first screen, choose **"Try the demo"**,
> then pick **TV Channels** or **Movies & Series** (switch any time from the bottom
> of the sidebar, or press Menu on Home to return to the choice). The demo is a
> built-in sample library: its films and series are **public-domain** titles
> (Night of the Living Dead, Nosferatu, Metropolis, …) with poster/cast data from
> The Movie Database, and its channels and TV guide are **fictional** ("Aurora 1",
> "Arena Sport") — no real broadcaster or programme. Whatever you press Play on,
> the stream is one of **Apple's public HLS reference clips** (the "BipBop" test
> pattern): the demo exercises the app, it distributes nothing. It covers every
> screen — both Homes, Live TV, the TV guide with preview, Movies/Series browsing
> by genre and collection, natural-language search, detail pages, Favorites,
> History, Settings — and plays end to end.
>
> **Privacy:** no account is required or offered. We operate no servers; nothing is
> transmitted to us. Preferences, the library cache and watch progress are stored
> locally; provider credentials and optional API keys are in the keychain and are
> only ever sent to the user's own provider. Optional artwork enrichment queries
> The Movie Database with only a title + year (no identifier, no history). Optional
> AI-assisted search is off by default and needs the user's own API key.
>
> **`NSAllowsArbitraryLoads`:** IPTV panels and streams are very frequently plain
> HTTP on non-standard ports; a working IPTV client cannot require HTTPS. No
> first-party endpoint is contacted over HTTP (there are none).
>
> **App Group** (`group.com.aeriaplus.appletv`): used only to hand a short local
> "Continue Watching" list to the bundled Top Shelf extension on the same device.
> Nothing leaves the device.
>
> Contact for any questions during review: info@aeriaplus.se

## Screenshots

Apple TV screenshots must be exactly **1920×1080** or **3840×2160** (landscape).
Minimum 1; upload 5–8. Capture from the tvOS **Simulator** (menu **File → Save
Screen** / ⌘S — saves to the Desktop at native resolution).

**Prep for a full-looking Home:** load the **Demo Library**, wait ~30s for TMDB
artwork, then **play 2–3 different titles** for a few seconds each (and start one
series) so *Continue Watching*, *Because You Watched* and *Top Rated* all have
content. The hero rotates every 9s — catch it on a title with a good backdrop
(Metropolis, Nosferatu, The Stranger).

1. **The picker** — TV Channels / Movies & Series
2. **Movies & Series Home** — the rotating hero + Top 10 / genre shelves
3. **TV Channels Home** — the live banner + Recently Watched / Tonight
4. **Movie detail** — poster + backdrop, the cast rail, "More Like This"
5. **Movies** — genre tiles, quick picks, the For You grid
6. **TV Guide** — with the preview window playing
7. **Search** — a query with the interpreted filter chips showing

A reviewer sees these before the demo, so lead with Home. Optional: a 15–30s
app-preview video at the same resolution.
