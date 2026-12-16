/// The rescue copy of a stored blob, written before anything is cleared.
///
/// On a phone it lands in the app's own files under `backups/`; in a browser
/// there is nowhere to put it and the clear goes ahead without one.
export 'backup_save_stub.dart' if (dart.library.io) 'backup_save.dart';
