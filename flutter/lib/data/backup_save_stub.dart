/// A browser has no app files directory to keep a rescue copy in. Nothing is
/// claimed to be backed up, and the caller must not clear on that basis.
Future<String> saveBackup(String name, String content) async => '';

Future<List<String>> listBackups() async => <String>[];

Future<String> readBackup(String path) async => '';
