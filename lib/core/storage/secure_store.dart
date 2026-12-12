import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// One shared secure-storage box for the small bits of session state that
// need to survive an app restart: the Sanctum bearer token and the user's
// chosen language. Deliberately not a full key-value cache — anything else
// belongs in Riverpod state, refetched from the API when needed.
class SecureStore {
  SecureStore._();
  static final _storage = const FlutterSecureStorage();

  static const _tokenKey = 'auth_token';
  static const _localeKey = 'locale_code';
  static const _seenLevelKey = 'journey_seen_level';
  // Set only while a parent is inside a son/daughter account: the parent's
  // own token, put back by "switch back" (see AuthController.switchToChild).
  static const _guardianTokenKey = 'guardian_auth_token';

  // Token and language are read on every API request and by every signed-in
  // picture. A secure-storage read goes through the Android keystore each
  // time, so they are kept in memory after the first read. Every write and
  // delete goes through here, so the copy is never stale.
  static String? _token;
  static bool _tokenLoaded = false;
  static String? _locale;
  static bool _localeLoaded = false;

  /// The token if it has been read already; null before that or when signed out.
  static String? get cachedToken => _token;

  static Future<void> saveToken(String token) async {
    _token = token;
    _tokenLoaded = true;
    await _storage.write(key: _tokenKey, value: token);
  }

  static Future<String?> readToken() async {
    if (!_tokenLoaded) {
      _token = await _storage.read(key: _tokenKey);
      _tokenLoaded = true;
    }
    return _token;
  }

  static Future<void> clearToken() async {
    _token = null;
    _tokenLoaded = true;
    await _storage.delete(key: _tokenKey);
  }

  static Future<void> saveGuardianToken(String token) => _storage.write(key: _guardianTokenKey, value: token);

  static Future<String?> readGuardianToken() => _storage.read(key: _guardianTokenKey);

  static Future<void> clearGuardianToken() => _storage.delete(key: _guardianTokenKey);

  static Future<void> saveLocale(String code) async {
    _locale = code;
    _localeLoaded = true;
    await _storage.write(key: _localeKey, value: code);
  }

  static Future<String?> readLocale() async {
    if (!_localeLoaded) {
      _locale = await _storage.read(key: _localeKey);
      _localeLoaded = true;
    }
    return _locale;
  }

  // Last journey level the member has seen, so the level-up celebration
  // shows once per new level (owner, 2 Dec 2026).
  static Future<int?> readSeenLevel() async => int.tryParse(await _storage.read(key: _seenLevelKey) ?? '');
  static Future<void> saveSeenLevel(int level) => _storage.write(key: _seenLevelKey, value: '$level');
}
