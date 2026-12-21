# Thadam 2.0.0

Thadam is a Flutter app for Android that helps you discover anime and manga and track what you watch or read. Version 2.0.0 adds [MangaBaka](https://mangabaka.org/) alongside [AniList](https://anilist.co/).

## Getting started

Open **Settings → Accounts** to choose a provider and sign in. To switch accounts later, tap the arrows beside Refresh on **Profile**. Each provider keeps its own library, lists, and reading progress. Switching accounts does not copy or merge entries.

## AniList

- **AniList tracking** — Update episode and chapter progress, reading or watching status, ratings, and notes. Browse your custom lists or edit which collections a title belongs to.
- **Discovery** — Browse trending and popular titles, search with filters, and explore series details, characters, related titles, and streaming links.
- **Calendar and notifications** — See upcoming anime episodes, filter the calendar to your tracked shows, and browse AniList notifications.
- **Local bookmarks** — Save anime and manga on your device, search them in card or list view, and see their AniList status when available. Import or export your bookmarks in JSON or plain text.
- **Profiles and activity** — View AniList profiles, stats, favorites, and activity.

## MangaBaka

- **Discovery** — Explore manga, manhwa, manhua, original English-language works, and novels. Filter by format or publication status, then explore related and similar titles.
- **My Library and My Lists** — Track chapters, volumes, ratings, and rereads. Swipe between status tabs, including Considering, or filter to private entries.
- **Stacks** — Browse public stacks, see their format breakdown, and upvote, save, or follow them. Following a stack also saves it. Unsaving a followed stack also unfollows it.
- **Profile and news** — View your reading activity, title count, chapter and volume totals, and mean score. Read news, reviews, and release announcements inside Thadam.

If you connected MangaBaka before stack actions were available, you may need to reconnect once in **Settings → Accounts** to grant write access.

## Customization

Choose a theme, accent color, typography, and card or list layout. Set your start page and drag navigation tabs into your preferred order. The default status tab also applies to custom lists. Content settings control adult title visibility and cover blurring.

## Run locally

With Flutter and the Android SDK installed, connect an Android device or start an emulator, then run the following commands from the project root.

```sh
flutter pub get
flutter run
```
