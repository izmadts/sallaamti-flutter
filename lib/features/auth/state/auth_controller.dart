import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/push/push_notification_service.dart';
import '../../../core/storage/secure_store.dart';
import '../data/auth_repository.dart';
import '../domain/app_user.dart';

enum AuthStatus { checking, authenticated, unauthenticated }

class AuthState {
  final AuthStatus status;
  final AppUser? user;
  // True while a parent is inside a son/daughter account (switched in from
  // their own account, which "switch back" returns to).
  final bool managingChild;

  const AuthState({required this.status, this.user, this.managingChild = false});

  const AuthState.checking() : this(status: AuthStatus.checking);
  const AuthState.unauthenticated() : this(status: AuthStatus.unauthenticated);
  const AuthState.authenticated(AppUser user, {bool managingChild = false})
      : this(status: AuthStatus.authenticated, user: user, managingChild: managingChild);
}

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) => AuthController(ref.watch(authRepositoryProvider), ref.watch(pushNotificationServiceProvider)),
);

// Every method either lands on AuthStatus.authenticated with a fresh user,
// or throws an ApiException the calling screen catches to show inline —
// this notifier never swallows a failure into a generic "unauthenticated"
// state, so a failed login doesn't silently look like a logged-out app.
class AuthController extends StateNotifier<AuthState> {
  final AuthRepository _repository;
  final PushNotificationService _push;

  AuthController(this._repository, this._push) : super(const AuthState.checking()) {
    _restoreSession();
  }

  // Fire-and-forget — a device-token registration failure (permission
  // denied, Firebase not reachable, etc.) must never block sign-in.
  void _registerPushSafely() {
    _push.registerThisDevice().catchError((Object e, StackTrace st) {
      if (kDebugMode) debugPrint('Push registration failed: $e');
    });
  }

  Future<void> _restoreSession() async {
    final token = await SecureStore.readToken();
    if (token == null) {
      state = const AuthState.unauthenticated();
      return;
    }
    final guardianToken = await SecureStore.readGuardianToken();

    try {
      final user = await _repository.me();
      if (guardianToken != null) {
        // Inside a son/daughter account: this phone's push token stays on
        // the parent's account, so it is not registered again here.
        state = AuthState.authenticated(user, managingChild: true);
      } else {
        state = AuthState.authenticated(user);
        _registerPushSafely();
      }
    } on ApiException {
      await SecureStore.clearToken();
      if (guardianToken != null) {
        // The child's token stopped working: go back to the parent.
        await SecureStore.clearGuardianToken();
        await SecureStore.saveToken(guardianToken);
        return _restoreSession();
      }
      state = const AuthState.unauthenticated();
    }
  }

  Future<void> register({required String name, String? email, String? phone, required String password}) async {
    final result = await _repository.register(name: name, email: email, phone: phone, password: password);
    await SecureStore.saveToken(result.token);
    state = AuthState.authenticated(result.user);
    _registerPushSafely();
  }

  Future<void> login({required String login, required String password}) async {
    final result = await _repository.login(login: login, password: password);
    await SecureStore.saveToken(result.token);
    state = AuthState.authenticated(result.user);
    _registerPushSafely();
  }

  Future<String> requestOtp({required String phone, required String email, String? name}) {
    return _repository.requestOtp(phone: phone, email: email, name: name);
  }

  Future<void> verifyOtp({required String phone, required String code, required String email, String? name}) async {
    final result = await _repository.verifyOtp(phone: phone, code: code, email: email, name: name);
    await SecureStore.saveToken(result.token);
    state = AuthState.authenticated(result.user);
    _registerPushSafely();
  }

  Future<String> forgotPassword(String email) => _repository.forgotPassword(email);

  Future<void> resetPassword({required String email, required String code, required String password}) async {
    final result = await _repository.resetPassword(email: email, code: code, password: password);
    await SecureStore.saveToken(result.token);
    state = AuthState.authenticated(result.user);
    _registerPushSafely();
  }

  Future<void> socialGoogle(String idToken) async {
    final result = await _repository.socialGoogle(idToken);
    await SecureStore.saveToken(result.token);
    state = AuthState.authenticated(result.user);
    _registerPushSafely();
  }

  // Pushes a freshly-fetched user (after a profile/module update) back into
  // the shared auth state, so the dashboard and every other screen reading
  // authControllerProvider reflect the change immediately — no re-login
  // needed just because the avatar or module visibility changed.
  void setUser(AppUser user) {
    state = AuthState.authenticated(user, managingChild: state.managingChild);
  }

  /// Re-reads the signed-in user from the API, e.g. after the Nikah wizard
  /// saved a gender onto the account. A network error keeps the old user.
  Future<void> refreshUser() async {
    try {
      setUser(await _repository.me());
    } catch (_) {}
  }

  /// "Make a profile for my son/daughter": switches this app into one of
  /// the parent's child accounts. The parent's own token is kept on the
  /// phone and put back by [switchBack]; the backend never hands a child
  /// a token for the parent.
  Future<void> switchToChild(int childId) async {
    if (state.managingChild) await switchBack();
    final parentToken = await SecureStore.readToken();
    final result = await _repository.switchToChild(childId);
    if (parentToken != null) await SecureStore.saveGuardianToken(parentToken);
    await SecureStore.saveToken(result.token);
    state = AuthState.authenticated(result.user, managingChild: true);
  }

  /// Leaves the son/daughter account and returns to the parent's own.
  Future<void> switchBack() async {
    final parentToken = await SecureStore.readGuardianToken();
    if (parentToken == null) return;
    try {
      await _repository.logout(); // revokes the child token
    } catch (_) {}
    await SecureStore.saveToken(parentToken);
    await SecureStore.clearGuardianToken();
    try {
      state = AuthState.authenticated(await _repository.me());
    } on ApiException {
      await SecureStore.clearToken();
      state = const AuthState.unauthenticated();
    }
  }

  Future<void> logout() async {
    // Logging out inside a son/daughter account logs the parent out too.
    if (state.managingChild) await switchBack();
    // Best-effort, and must happen before the token is cleared below — the
    // unregister call needs to still be authenticated to reach this device's
    // own device-token row.
    try {
      await _push.unregisterThisDevice();
    } catch (_) {
      // Not fatal — a stale token server-side just means a future send to
      // it fails silently on Firebase's end.
    }
    try {
      await _repository.logout();
    } on ApiException {
      // Token may already be invalid server-side — proceed to clear the
      // local session regardless, since the user's intent is to be logged
      // out either way.
    }
    await SecureStore.clearToken();
    state = const AuthState.unauthenticated();
  }
}
