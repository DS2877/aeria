# Aeria+ — submitting to the App Store

Everything you paste into App Store Connect is in
[`app-store-listing.md`](app-store-listing.md). Builds come from **Xcode Cloud**
(every push to `main` → TestFlight). Bundle ID `com.aeriaplus.appletv` is
permanent.

---

## 1. One-time: the TMDB token for Xcode Cloud (do this first)

Posters, backdrops, ratings and descriptions come from The Movie Database. The
token is never in git, so Xcode Cloud has to be given it, or every build
(TestFlight and the one Apple reviews) shows grey placeholder cards.

1. Get the token: <https://www.themoviedb.org/settings/api> → **API Read Access
   Token** (the long one).
2. App Store Connect → **Apps → Aeria+ → Xcode Cloud → Manage Workflows** → your
   workflow → **Environment** → **Environment Variables → +**
   - Name: `TMDB_READ_TOKEN`
   - Value: the token
   - Tick **Secret**
3. Save. The next build picks it up — its log says
   `ci_pre_xcodebuild: TMDB token written`.

(Optional: add the same value as a GitHub repository secret named
`TMDB_READ_TOKEN` — Settings → Secrets and variables → Actions — so the CI
screenshots show real artwork too.)

## 2. Check the build on your Apple TV

Install the newest TestFlight build and run through it once:

- [ ] Fresh start shows **Try the demo** without needing credentials.
- [ ] Demo → the TV / Movies picker → both modes open, posters and ratings show.
- [ ] A film and a live channel play.

## 3. Privacy & support pages

Already in `docs/` and served by GitHub Pages:

- Privacy Policy: <https://ds2877.github.io/aeria/privacy-policy.html>
- Support: <https://ds2877.github.io/aeria/support.html>

Open both in a browser before submitting. The support address on them
(`info@aeriaplus.se`) must reach you — Apple may write to it.

## 4. App Store Connect

1. **App Information / Pricing / Privacy** — copy from `app-store-listing.md`.
   App Privacy: **Data Not Collected**.
2. **Version 1.0** — screenshots (see the listing; 1920×1080), description,
   keywords, support URL, **review notes** (paste them exactly).
3. **Build** — pick the newest Xcode Cloud build.
4. **Age rating** — as the listing says (expect 17+ for an IPTV player).
5. **Submit for Review.**

## If it comes back

- **Guideline 4.2 / 5.2.x (IPTV, "access to content you don't own"):** reply in
  Resolution Center pointing to the review notes: no bundled content, the user
  brings their own subscription, and the demo uses fictional channels and
  public-domain films playing Apple's own HLS test streams.
- **Guideline 2.1 (couldn't test):** make sure they used **Try the demo** on the
  first screen.
- **Anything else:** paste the message to Claude in this project.
