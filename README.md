# Thadam 2.0.0

Thadam is a Flutter app for Android that helps you discover anime and manga and track what you watch or read with [AniList](https://anilist.co/), [MyAnimeList](https://myanimelist.net/) or [MangaBaka](https://mangabaka.org/).

## Getting started

Open **Settings → Accounts** to choose a provider and sign in. To switch accounts later, tap the arrows beside Refresh on **Profile**. Each provider keeps its own library, lists, and reading progress. Switching accounts does not copy or merge entries.

## MyAnimeList

Choose **Settings → Accounts → MyAnimeList** to browse as a guest or sign in to sync your anime and manga lists. You can disconnect at any time without deleting your MyAnimeList library.

### Discover anime and manga

- **Home** — Switch between anime and manga, swipe through featured titles, and explore currently airing or publishing series, upcoming releases, popular titles and top-rated picks.
- **Seasons and Interest Stacks** — Tap a season to browse releases by year. Search public Interest Stacks, preview their covers and open titles directly in Thadam.
- **Browse** — Start in card view or switch to a list. Search by title and filter by genre, format, tags, demographics, season, year, release status and minimum score. Use quick filters for Trending, Popular, Top Rated, Top 100, Airing or Publishing. You can also sort by favorites, release date or title.
- **Calendar** — Pick a date, switch to a week view, search broadcasts, filter to premieres or **My Shows**, and share the schedule. Thadam converts recurring Japanese broadcast times to local time. Exact episode numbers and schedule changes may be unavailable.

### Explore a title

- **Details** — Read the synopsis and background, check release information and credits, copy alternate titles, and follow available streaming links. Share the title or open it on MyAnimeList.
- **Episodes, characters and reviews** — Browse anime episodes with filler and recap labels, explore characters and related works, and expand community reviews.
- **Stats** — See the community score, member and favorite counts, rankings, rating totals, score distribution and list status breakdown where available.

### Track your library

- **My List** — Swipe between status tabs with title counts. Track Watching or Reading, Planned, Completed, On Hold, Dropped and Rewatching or Rereading. Search your library, switch between card and list layouts, and jump back to the top.
- **Filters and sorting** — Narrow your list by format, release status, personal score and rated or unrated entries. Sort in either direction by last update, completion date, release date, title, score or progress.
- **Entry editor** — Add a title from its details page or long-press a library entry to edit it. Update episodes, chapters, volumes, status, a score out of 10, rewatch or reread counts and personal notes. You can also remove an entry.
- **Quick progress** — Advance an episode or chapter from My List. Reaching a known final episode or chapter selects Completed and triggers confetti after the update succeeds.

### Profile and preferences

- **Profile** — View your account, join date, anime and manga summaries, mean scores and score deviations. Shortcuts open your anime list, manga list, recent activity and news.
- **Statistics** — Compare rated and unrated totals, watch time, episodes, chapters and volumes across separate Anime and Manga tabs. Charts break down scores, list statuses and formats.
- **Preferences** — Customize navigation order, start page, list layouts, grid columns and default status tabs for MyAnimeList. Title language, adult content visibility and cover blurring follow Thadam’s content and display settings.

Thadam uses the [official MyAnimeList API](https://myanimelist.net/apiconfig/references/api/v2) for account and library operations. Public catalog requests use [Tenrai](https://api.tenrai.org/documentation) with [Jikan](https://docs.api.jikan.moe/) as a fallback for compatible endpoints. Thadam stores session tokens in secure storage and keeps them out of public catalog requests.

## AniList

- **AniList tracking** — Update episode and chapter progress, reading or watching status, ratings, and notes. Browse your custom lists or edit which collections a title belongs to.
- **Discovery** — Browse trending and popular titles, search with filters, and explore series details, characters, related titles, and streaming links.
- **Calendar and notifications** — See upcoming anime episodes, filter the calendar to your tracked shows, and browse AniList notifications.
- **Local bookmarks** — Save anime and manga on your device, search them in card or list view, and see their AniList status when available. Import or export your bookmarks in JSON or plain text.
- **Profiles and activity** — View AniList profiles, stats, favorites, and activity.

## MangaBaka

- **Discovery** — Explore manga, manhwa, manhua, original English-language works, and novels. Filter by format or publication status, then explore related and similar titles.
- **My Library and My Lists** — Track chapters, volumes, ratings, and rereads. Swipe between status tabs, including Considering, or filter to private entries. Reaching the final known chapter marks the series Completed and triggers confetti after saving.
- **Stacks** — Browse public stacks, see their format breakdown, and upvote, save, or follow them. Following a stack also saves it. Unsaving a followed stack also unfollows it.
- **Profile and news** — View your reading activity, title count, chapter and volume totals, and mean score. Read news, reviews, and release announcements inside Thadam.

If you connected MangaBaka before stack actions were available, you may need to reconnect once in **Settings → Accounts** to grant write access.

## Customization

Choose a theme, accent color, typography, and card or list layout. Set your start page and drag navigation tabs into your preferred order. The default status tab also applies to custom lists. Content settings control adult title visibility and cover blurring.

## Run locally

For sign-in, copy `.env.example` to `.env` in the project root and fill in the OAuth client IDs for AniList, MangaBaka and MyAnimeList. Android reads this ignored file at build time. Environment variables with the same names take precedence. Rebuild after changing IDs. On other platforms, pass `--dart-define-from-file=.env` to Flutter.

Register `thadam://auth` for MyAnimeList and `thadam://mangabaka-auth` for MangaBaka. Client IDs are bundled in the app. Keep client secrets out of the build.

With Flutter and the Android SDK installed, connect an Android device or start an emulator, then run the following commands from the project root.

```sh
flutter pub get
flutter run
```
