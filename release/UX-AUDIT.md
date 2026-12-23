# Aeria+ — UX audit (2026-10-31)

A feature-by-feature review from a viewer's point of view: code read-through
plus the CI screenshot tour (`Tests/AeriaUITests`). Each finding has a
priority (P1 = hurts every user, P2 = noticeable, P3 = polish) and a status.
Swedish summary for the owner at the bottom.

## Search

| # | Finding | P | Status |
|---|---|---|---|
| S1 | **Channels never appear in results** unless the query says "channel"/"live" — searching "SVT1" finds nothing. (`SQLiteCatalogRepository.search` only adds channels when `kinds` contains `.liveChannel`.) | P1 | Done (CI) |
| S2 | **No live search.** Results only appear after pressing Done on the full-screen keyboard; you type blind. Apple TV apps update results as you type. | P1 | Done (CI) |
| S3 | **Can't search the TV guide.** "Rapport", "Allsvenskan", "Melodifestivalen" — the programmes on air today — return nothing. | P1 | Done (CI) |
| S4 | **Doesn't understand Swedish.** The on-device parser only knows English ("scary", "swedish subtitles"); "skräck med svenska undertexter", "komedi under 2 timmar", "efter 2015" fall through to a literal title match and return nothing. | P1 | Done (CI) |
| S5 | Free text must match as one exact phrase — "thrones game" or "ove man" miss. | P2 | Done (CI) |
| S6 | All results in one mixed poster grid; channels drawn as 2:3 posters with a logo in them. Group by kind: Channels (wide cards with what's on), On TV, Movies, Series. | P2 | Done (CI) |
| S7 | Recent searches are only remembered on Done. | P3 | Done (CI) |

## Home

| # | Finding | P | Status |
|---|---|---|---|
| H1 | Launched with focus in the sidebar → dimmed screen. | P1 | Fixed |
| H2 | Tonight sat above Continue Watching. | P2 | Fixed |
| H3 | No row for **your favourite channels** — the thing an IPTV viewer opens the app for. | P2 | Done (CI) |
| H4 | Live Now / channel cards open a channel *info* page; you then press Play. A TV app should play on click (info via long-press). | P1 | Done (CI) |

## Live TV & Guide

| # | Finding | P | Status |
|---|---|---|---|
| L1 | Clicking a channel opens its info page instead of playing it (same as H4) — two clicks to watch TV. | P1 | Done (CI) |
| L2 | Guide: no way to watch without leaving the guide. | P1 | Fixed (preview + full screen) |
| L3 | While watching live TV, changing channel needs the transport-bar menu; no "channel list" on the remote's swipe-down Info panel. | P2 | Done (CI) |

## Detail screens

| # | Finding | P | Status |
|---|---|---|---|
| D1 | "More Like This": the title sits inside the focusable card, so it's clipped when the card lifts ("he Last Man on Earth"), and the first card is clipped at the left edge. | P2 | Done (CI) |
| D2 | Series: season picker, runtimes, progress and watched marks are good. | — | OK |
| D3 | Series page showed a spinner until the provider returned the episode list (a network call on first open). Now paints at once; episodes fill in. Hovering a card ~0.5 s pre-loads its episodes, TMDB details and backdrop. | P1 | Done (CI) |
| D4 | Back deep in the Movies/Series grid went straight to the sidebar. Now first jumps to the top of the grid. | P2 | Done (CI) |

## Player

| # | Finding | P | Status |
|---|---|---|---|
| P1 | Next episode closed the player and re-opened it. | P1 | Fixed (Up Next in place) |
| P2 | No playback speed. | P3 | Fixed |
| P3 | Info panel showed only the title. | P3 | Fixed (plot + artwork) |
| P4 | Last seconds of a resume point could be lost when the TV suspends the app. | P2 | Fixed |

## Navigation

| # | Finding | P | Status |
|---|---|---|---|
| N1 | ← into the sidebar landed on the item level with focus and switched screens. | P1 | Fixed |
| N2 | Menu in the sidebar on any section left the app. | P1 | Fixed (goes Home first) |

## Whole app

| # | Finding | P | Status |
|---|---|---|---|
| A1 | Interface language. | — | **Decision: stays English** (international feel). Search still understands Swedish queries. |
| A2 | Times follow the device region (24 h on a Swedish Apple TV) — correct. | — | OK |

---

Status "Done (CI)" = built and unit-tested on GitHub's Mac, screenshots
reviewed where the simulator can show it; not yet tried on a real TV.

### What was built (2026-10-31)
- Search: `.searchable` live search; grouped rows (Kanaler, På TV, Filmer,
  Serier); guide search (`CatalogDatabase.searchProgrammes`, vowel-wildcard
  `LIKE` prefilter + folded Swift match); Swedish parser vocabulary; every-word
  free text; channels for plain text queries.
- Channels play on click everywhere (`.liveChannelPlayer`), long-press for info
  and favourite (`ChannelContextMenu`); Home "Dina kanaler"; Favorites shows
  channel cards; Info-panel "Kanaler" tab while watching live.
- More Like This captions outside the focus lift.
- Swedish UI was built and then reverted at the owner's request — the app
  stays in English; only the search parser speaks Swedish too.

### Next candidates
- Live TV "För dig" order still full-sorts per page (needs schema bump).
- Trailers (TMDB `/videos`) — tvOS can't play YouTube; needs a plan.
- 2-D time grid in the guide as an alternative layout.

## Sammanfattning (svenska)

Allvarligast: sökningen hittar inte kanaler, söker inte i TV-tablån, förstår
inte svenska och visar inget förrän man tryckt Klar. Kanaler kräver två klick
för att börja titta. Appen förblir på engelska (beslut). Övrigt
åtgärdat i omgång 1–3; navigering, spelare och hemskärm är redan rättade.

---

## Final pre-launch pass (2026-12-23)

| # | Finding | Kind | Status |
|---|---|---|---|
| F1 | Xcode Cloud builds shipped an **empty TMDB token** (it only existed in the owner's local, skip-worktree file) — TestFlight and the review build had no TMDB posters, backdrops, ratings or descriptions. | Release blocker | Fixed: `ci_pre_xcodebuild.sh` writes it from the `TMDB_READ_TOKEN` workflow secret (owner adds it once — SUBMIT.md §1) |
| F2 | The demo library showed **real broadcasters and copyrighted shows** (SVT, TV4, BBC, CNN, Disney, MTV, Eurosport; The Simpsons, Friends, NCIS…) — reads as "access to licensed channels", the classic IPTV rejection. | Review risk | Fixed: fictional channels + generic programme names; films stay public-domain |
| F3 | TV search examples named real channels and events. | Review risk | Fixed |
| F4 | Same channel listed several times ("TV4 HD", "SE \| TV4 FHD"). | UX | Fixed: one tile per channel, best quality (FHD › HD › 4K › SD) |
| F5 | No refresh after the app sat suspended (Apple TV keeps apps for days) — the guide runs dry, "on now" goes stale. | Bug | Fixed: refresh what's due on return; re-shape after 15 min away |
| F6 | A dead live channel left you on an error with only Close. | UX | Fixed: Previous / Next Channel on the error |
| F7 | Removing a provider was one click, no confirmation. | UX | Fixed |
| F8 | No way to skip the TV / Movies picker. | UX | Fixed: Settings → Start Up |
| F9 | Market-only provider groups ("Sweden") became filter chips. | UX | Fixed: → General |
| F10 | `attributesOfItem` (required-reason file-timestamp API) without a privacy-manifest reason. | Review risk | Fixed: `.fileSizeKey` |
| F11 | Picker cards gave no sense of what's inside. | Polish | Fixed: "20 channels", "27 movies · 4 series" |
| F12 | Stale hand-over / sprint / Mac-setup docs, an outdated submission guide and listing. | Housekeeping | Removed / rewritten |

## Perfection pass (night of 2026-12-23)

Method: a **navigation audit** UI test (`Tests/AeriaUITests/NavigationAuditTests.swift`)
walks every everyday path in both modes and records what holds focus after each
press; plus five **code reviews** covering the whole app (recent changes, player
& guide & Live TV, Home/detail/navigation/search, setup/settings/app/import,
data layer). Every finding was fixed; CI green before shipping.

Navigation audit result: after Back, focus returns to exactly the card or button
you came from in every flow (Home → player/detail → back, grid → detail →
related → back, series → episode → back, search → result → back, TV Home /
Live TV → channel → back, the mode switch, Settings).

Fixed (≈55 findings), grouped:

- **Navigation & focus** — Top Shelf links open on Home in the right mode with
  focus in the page; category opening focuses its first title on load; lists
  no longer reload under you (watching a channel, channel-only refreshes,
  returning to the app); Live TV paging can't skip/double pages.
- **Player** — zapping across engines (HLS ⇄ raw TS) and from VLC; the Channels
  panel / VLC options no longer stop playback; quick presses step one channel
  each; Retry resumes where it failed with the preferred tracks; a dropped VLC
  stream is an error, not "watched"; dead channels offer Previous/Next.
- **Freshness** — TV Home, the live banner, Live TV, channel pages and History
  update with time and as the guide lands; the guide preview never doubles or
  blanks programmes.
- **Correctness** — TV search finds channels by name or kind; film search never
  empties; musicals stay films; series watching counts for For You / Surprise
  Me / Because You Watched; resume follows your latest episode; Specials sort
  last; Tonight unique; category artwork respects filters; duplicate channels
  only merge within a country.
- **Provider robustness** — lenient `get_series_info` (episodes object or
  array, `"info": []`), "+" in passwords, stricter category probing, guide-only
  refresh filtered, runtime 0 = unknown, episodes survive refreshes, "regulars"
  ranking survives channel refreshes.
- **TMDB** — titles must actually match (no unrelated or adult artwork), year
  fallback, a real request throttle.
- **Visual** — channel schedule times never wrap.
