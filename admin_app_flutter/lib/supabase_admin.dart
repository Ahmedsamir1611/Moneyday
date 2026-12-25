/// The project the app already uses. The publishable key is meant to sit in a
/// client: it identifies the project, it grants nothing on its own, and every
/// table and bucket behind it is guarded by row-level security.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

const String kSupabaseUrl = 'https://kgzwyfjllqduttngwheh.supabase.co';
const String kSupabaseKey = 'sb_publishable_CNYNgvKBWVD7KD1OBhY4Ug_f56l9tdm';

Future<void> startSupabase() async {
  await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseKey);
}

/// Where the browser comes back to after Google. It has to be an origin the
/// project's Auth redirect allowlist carries; on the web it is whatever origin
/// served the page.
String get webAuthRedirect {
  final Uri base = Uri.base;
  return '${base.scheme}://${base.authority}/';
}
