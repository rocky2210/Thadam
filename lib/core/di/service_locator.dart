import 'package:thadam/core/cache/feed_disk_cache.dart';
import 'package:get_it/get_it.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:thadam/features/home/services/home_service.dart';
import 'package:thadam/features/browse/services/browse_service.dart';
import 'package:thadam/features/list/services/anime_list_service.dart';
import 'package:thadam/features/list/services/manga_list_service.dart';
import 'package:thadam/features/list/services/media_list_store.dart';
import 'package:thadam/features/calendar/services/schedule_service.dart';
import 'package:thadam/features/profile/services/user_service.dart';
import 'package:thadam/features/detail/services/anime_episode_service.dart';
import 'package:thadam/features/detail/services/anime_notification_service.dart';
import 'package:thadam/features/detail/services/manga_updates_service.dart';
import 'package:thadam/features/editorial/editorial_service.dart';
import 'package:thadam/features/bookmarks/services/bookmark_store.dart';

final GetIt getIt = GetIt.instance;

Future<void> setupServiceLocator() async {
  // Auth (must be first — other services depend on the token)
  final authService = AuthService();
  await authService.restoreSession();
  getIt.registerSingleton<AuthService>(authService);

  // Network
  getIt.registerLazySingleton<AnilistClient>(
    () => AnilistClient(authService: getIt<AuthService>()),
  );

  getIt.registerLazySingleton<FeedDiskCache>(FeedDiskCache.new);
  getIt.registerLazySingleton<MediaListStore>(MediaListStore.new);
  getIt.registerLazySingleton<BookmarkStore>(BookmarkStore.new);
  getIt.registerLazySingleton<EditorialService>(
    () => EditorialService(getIt<FeedDiskCache>()),
  );
  getIt.registerLazySingleton<MangaUpdatesService>(
    () => MangaUpdatesService(getIt<FeedDiskCache>()),
  );

  // Feature services
  getIt.registerLazySingleton<HomeService>(
    () => HomeService(
      client: getIt<AnilistClient>(),
      diskCache: getIt<FeedDiskCache>(),
    ),
  );
  getIt.registerLazySingleton<BrowseService>(
    () => BrowseService(
      client: getIt<AnilistClient>(),
      diskCache: getIt<FeedDiskCache>(),
    ),
  );
  getIt.registerLazySingleton<AnimeListService>(
    () => AnimeListService(
      client: getIt<AnilistClient>(),
      store: getIt<MediaListStore>(),
    ),
  );
  getIt.registerLazySingleton<MangaListService>(
    () => MangaListService(
      client: getIt<AnilistClient>(),
      store: getIt<MediaListStore>(),
    ),
  );
  getIt.registerLazySingleton<ScheduleService>(
    () => ScheduleService(
      client: getIt<AnilistClient>(),
      diskCache: getIt<FeedDiskCache>(),
    ),
  );
  getIt.registerLazySingleton<UserService>(
    () => UserService(client: getIt<AnilistClient>()),
  );
  getIt.registerLazySingleton<AnimeEpisodeService>(() => AnimeEpisodeService());
  final notificationService = AnimeNotificationService();
  await notificationService.init();
  getIt.registerSingleton<AnimeNotificationService>(notificationService);
}
