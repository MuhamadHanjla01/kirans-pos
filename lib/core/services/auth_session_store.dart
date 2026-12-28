import 'auth_session_store_stub.dart'
    if (dart.library.js_interop) 'auth_session_store_web.dart';

/// Synchronous cross-platform auth token/session store.
/// On Web, reads & writes `window.localStorage` synchronously so a page refresh
/// never flashes the login screen or loses the active session.
abstract final class AuthSessionStore {
  static Map<String, dynamic>? readSync() => readPlatformAuthSessionSync();

  static void writeSync({
    required String role,
    String? storeId,
    required String email,
  }) =>
      writePlatformAuthSessionSync(
        role: role,
        storeId: storeId,
        email: email,
      );

  static void clearSync() => clearPlatformAuthSessionSync();
}
