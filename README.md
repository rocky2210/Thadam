# Thadam 2.0.0

Thadam is a Flutter app for Android that helps you discover and track anime, manga, movies and TV series with [AniList](https://anilist.co/), [MyAnimeList](https://myanimelist.net/), [MangaBaka](https://mangabaka.org/) and [Simkl](https://simkl.com/).

## Getting started

Open **Settings → Accounts** to choose a provider and sign in. You can also tap the provider name on **Home**, **My List** or MangaBaka’s **My Library** to switch accounts. Each provider keeps its own library and progress. Switching accounts does not copy or merge entries.

In **Browse**, switch between cards and rows. After scrolling down, tap the up arrow to return to the search and filter controls.

## Simkl

- **Discover** — Switch between Movies, TV Series and Anime on Home, Browse and Calendar. Explore trending and top-rated titles, search by name or tap a genre on a title’s details page to open filtered results.
- **My List** — Swipe between status tabs or choose All. For movies and TV series, use **Animation only** or **Exclude animation**. The first lookup can take longer when synced entries lack genre data.
- **Progress** — Tap **+** to advance to the next episode across seasons. In the editor, adjust season counts, change status, rate a title and choose **Now**, **Release** or **Custom** for watch dates.
- **Details** — Tap a title to copy it. Explore episodes, trailers, cast, similar titles, reviews, statistics and streaming options where available.
- **Preferences** — Choose your starting media type in General settings and set default status tabs for each media type in List customization.

Simkl handles sign-in, list updates and watch history. Optional TMDB data supplements title details, including cast, reviews and streaming availability.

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

- **Quick progress** — Tap **+** in My List to advance an episode or chapter. Reaching the known total marks the entry Completed. If a save fails, Thadam restores the last confirmed count and shows the error.
- **AniList tracking** — Update episode and chapter progress, reading or watching status, ratings, and notes. Browse your custom lists or edit which collections a title belongs to.
- **Discovery** — Browse trending and popular titles, search with filters, and explore series details, characters, related titles, and streaming links.
- **Calendar and notifications** — See upcoming anime episodes, filter the calendar to your tracked shows, and browse AniList notifications.
- **Local bookmarks** — Save anime and manga on your device, search them in card or list view, and see their AniList status when available. Import or export your bookmarks in JSON or plain text.
- **Profiles and activity** — View AniList profiles, stats, favorites, and activity.

## MangaBaka

- **Discovery** — Explore manga, manhwa, manhua, original English-language works, and novels. Filter by format or publication status, or tap a genre on a title’s details page to browse matching series.
- **My Library and My Lists** — Track chapters, volumes, ratings, and rereads. Swipe between status tabs, including Considering, or filter to private entries. Reaching the final known chapter marks the series Completed and triggers confetti after saving.
- **Stacks** — Browse public stacks, see their format breakdown, and upvote, save, or follow them. Following a stack also saves it. Unsaving a followed stack also unfollows it.
- **Profile and news** — View your reading activity, title count, chapter and volume totals, and mean score. Read news, reviews, and release announcements inside Thadam.

If you connected MangaBaka before stack actions were available, you may need to reconnect once in **Settings → Accounts** to grant write access.

## Customization

Turn on **Settings → Appearance → Minimal design** for a simpler layout across all four providers. It works with your selected theme and accent, keeps status swipes and makes the back-to-top button jump instantly. Turn it off to return to your previous layout. You can also pair the Charcoal theme with a soft pastel yellow accent.

Choose a theme, accent color, typography, and card or list layout. Set your start page and drag navigation tabs into your preferred order. The default status tab also applies to custom lists. Content settings control adult title visibility and cover blurring.

## Run locally

Copy `.env.example` to `.env` in the project root. Set the OAuth client IDs for the providers you use (`ANILIST_CLIENT_ID`, `MANGABAKA_CLIENT_ID`, `MAL_CLIENT_ID` and `SIMKL_CLIENT_ID`). Optionally set `TMDB_API_KEY` for additional Simkl metadata. Android reads this ignored file at build time. Environment variables with the same names take precedence. Rebuild after changing values. On other platforms, pass `--dart-define-from-file=.env` to Flutter.

Register `thadam://auth` for MyAnimeList and Simkl and `thadam://mangabaka-auth` for MangaBaka. Client IDs and the optional TMDB API key are bundled in the app. Keep client secrets and personal access tokens out of the build.

With Flutter and the Android SDK installed, connect an Android device or start an emulator, then run the following commands from the project root.

```sh
flutter pub get
flutter run
```
