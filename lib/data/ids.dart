/// Ids the app makes for itself.
///
/// A row has to exist on the phone before the network does, so the client makes
/// the id. It is a v4 uuid: unique without asking anyone, and the same shape
/// the database's `uuid` columns take, so a row keeps its identity from the
/// first keystroke to the server.
library;

import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

/// A new id for a row this device is creating.
String newId() => _uuid.v4();

/// Whether [id] is one of ours. A legacy row carries a number as its id (the
/// web app numbered its rows), so anything that is not a uuid belongs to an
/// older document and is read, never reissued.
bool isUuid(String id) =>
    RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
            r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
        .hasMatch(id);
