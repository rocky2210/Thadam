import 'package:logging/logging.dart';

/// Centralised logging initialisation.
class LoggingService {
  LoggingService._();

  static Logger get logger => Logger('Thadam');

  static void init(Level level) {
    Logger.root.level = level;
    Logger.root.onRecord.listen((record) {
      // In debug builds this prints to the console.
      // ignore: avoid_print
      print('[${record.level.name}] ${record.loggerName}: ${record.message}');
    });
  }
}
