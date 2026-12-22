import 'package:flutter/foundation.dart';
import 'lesson_upload.dart';

import 'api_client.dart';
import 'live_data.dart';
import 'browser_state.dart';
import 'platform_console.dart';

class AppState extends ChangeNotifier {
  AppState(
    this.api, {
    this.browserState = const BrowserState(),
    this.companyApiFactory,
  });

  final MifApiClient api;
  final BrowserState browserState;
  final PlatformApi Function()? companyApiFactory;
  PlatformApi? companyApi;
  bool restoring = false;
  bool _disposed = false;
  String? restorationError;
  String get _signOutKey => 'mif.signed-out:${api.baseUrl}';
  bool get _browserSignedOut =>
      api.browserAuth && browserState.read(_signOutKey, shared: true) == '1';
  String? get _sectionKey => session == null
      ? null
      : 'mif.page:${api.baseUrl}:${session!.userId}:${session!.role}';

  String? get rememberedSection =>
      _sectionKey == null ? null : browserState.read(_sectionKey!);

  void rememberSection(String path) {
    if (_sectionKey != null) browserState.write(_sectionKey!, path);
  }

  Future<void> restoreSession() async {
    if (!api.browserAuth ||
        session != null ||
        companyApi != null ||
        restoring) {
      return;
    }
    final version = _authVersion;
    restoring = true;
    restorationError = null;
    notifyListeners();
    try {
      if (browserState.read(_signOutKey, shared: true) == '1') {
        // A failed network logout must not sign this browser back in on reload.
        return;
      }
      final restored = await api.refresh('');
      if (!_disposed && version == _authVersion) _acceptedSession(restored);
    } catch (exception) {
      if (!_disposed &&
          version == _authVersion &&
          !(exception is ApiException && exception.statusCode == 401)) {
        restorationError =
            'We could not reconnect to your account. Please try again.';
      }
    } finally {
      if (!_disposed && version == _authVersion) {
        restoring = false;
        notifyListeners();
      }
    }
  }

  void _acceptedSession(AuthSession value) {
    companyApi?.close();
    companyApi = null;
    if (value.scope == 'platform') {
      companyApi =
          (companyApiFactory?.call() ?? PlatformApi(baseUrl: api.baseUrl))
            ..acceptSession(value);
      session = null;
    } else {
      session = value;
    }
    restorationError = null;
    browserState.write(_signOutKey, null, shared: true);
  }

  AuthSession? session;
  int _authVersion = 0;
  bool busy = false;
  String? error;

  Future<bool> signIn(String login, String password, {String? code}) async {
    final version = ++_authVersion;
    restoring = false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final signedIn = await api.login(login, password, code: code);
      if (_disposed || version != _authVersion) return false;
      _refreshing = null;
      _acceptedSession(signedIn);
      return true;
    } on ApiException catch (exception) {
      if (_disposed || version != _authVersion) return false;
      error = switch (exception.statusCode) {
        0 => 'We could not connect. Please try again.',
        401 => 'Invalid credentials',
        429 => 'Please wait a moment before trying again.',
        _ => 'We could not sign you in. Please try again later.',
      };
      return false;
    } finally {
      if (!_disposed && version == _authVersion) {
        busy = false;
        notifyListeners();
      }
    }
  }

  void clearError() {
    if (error == null) return;
    error = null;
    notifyListeners();
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final version = ++_authVersion;
    restoring = false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final registered = await api.register(
        fullName: fullName,
        email: email,
        password: password,
        confirmPassword: confirmPassword,
      );
      if (_disposed || version != _authVersion) return false;
      _refreshing = null;
      _acceptedSession(registered);
      return true;
    } on ApiException catch (exception) {
      if (_disposed || version != _authVersion) return false;
      error = switch (exception.statusCode) {
        0 => 'We could not connect. Please try again.',
        409 => 'This email already has an account. Please log in instead.',
        422 => 'Please check your details and try again.',
        429 => 'Please wait a few minutes before trying again.',
        _ => 'We could not create your account. Please try again later.',
      };
      return false;
    } finally {
      if (!_disposed && version == _authVersion) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<AuthSession>? _refreshing;

  Future<dynamic> load(String path) {
    if (!liveDataPath(path)) return _request(path);
    final owner = _authVersion;
    return liveRead(() {
      if (owner != _authVersion) {
        throw const ApiException('Session changed.', 409);
      }
      return _request(path);
    });
  }

  Future<dynamic> submit(String path, Map<String, dynamic> body) =>
      dataWrite(() => _request(path, method: 'POST', body: body));

  Future<dynamic> update(String path, Map<String, dynamic> body) =>
      dataWrite(() => _request(path, method: 'PATCH', body: body));

  Future<dynamic> remove(String path) =>
      dataWrite(() => _request(path, method: 'DELETE'));

  Future<dynamic> uploadLesson(
    String lessonId,
    String title,
    String format,
    String visibility,
    Uint8List bytes,
  ) {
    if (bytes.isEmpty || bytes.length > lessonUploadLimitFor(format)) {
      throw ApiException(
        'Choose a non-empty file up to ${lessonUploadLimitFor(format) ~/ (1024 * 1024)} MB.',
        422,
      );
    }
    final query = Uri(
      queryParameters: {
        'title': title,
        'format': format,
        'visibility': visibility,
      },
    ).query;
    return dataWrite(
      () => _request(
        '/api/courses/lessons/${Uri.encodeComponent(lessonId)}/upload?$query',
        method: 'POST',
        binaryBody: bytes,
      ),
    );
  }

  Future<String> exportCsv(String path) async =>
      await _request(path, expectCsv: true) as String;

  Future<dynamic> _request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
    bool expectCsv = false,
    Uint8List? binaryBody,
  }) async {
    if (_browserSignedOut) {
      _authVersion++;
      _refreshing = null;
      session = null;
      if (!_disposed) notifyListeners();
      throw const ApiException('Please sign in again.', 401);
    }
    final current = session;
    final version = _authVersion;
    if (current == null) throw const ApiException('Please sign in again.', 401);
    try {
      return await api.request(
        path,
        method: method,
        body: body,
        accessToken: current.accessToken,
        expectCsv: expectCsv,
        binaryBody: binaryBody,
      );
    } on ApiException catch (exception) {
      if (exception.statusCode != 401) rethrow;
    }
    if (_browserSignedOut ||
        session == null ||
        version != _authVersion ||
        session!.userId != current.userId) {
      throw const ApiException('Please sign in again.', 401);
    }
    if (session!.accessToken == current.accessToken) {
      final pending = _refreshing ??= api.refresh(current.refreshToken);
      try {
        final renewed = await pending;
        if (_browserSignedOut ||
            session == null ||
            version != _authVersion ||
            session!.userId != current.userId ||
            renewed.userId != current.userId ||
            renewed.scope != 'school') {
          throw const ApiException('Please sign in again.', 401);
        }
        session = renewed;
        notifyListeners();
      } on ApiException catch (exception) {
        if (exception.statusCode == 401 &&
            session?.accessToken == current.accessToken) {
          session = null;
          notifyListeners();
        }
        rethrow;
      } finally {
        if (identical(_refreshing, pending)) _refreshing = null;
      }
    }
    if (_browserSignedOut ||
        session == null ||
        version != _authVersion ||
        session!.userId != current.userId) {
      throw const ApiException('Please sign in again.', 401);
    }
    return api.request(
      path,
      method: method,
      body: body,
      accessToken: session!.accessToken,
      expectCsv: expectCsv,
      binaryBody: binaryBody,
    );
  }

  Future<void> signOut() async {
    final company = companyApi;
    companyApi = null;
    _authVersion++;
    _refreshing = null;
    restoring = false;
    busy = false;
    restorationError = null;
    browserState.write(_signOutKey, '1', shared: true);
    if (_sectionKey != null) browserState.write(_sectionKey!, null);
    final refreshToken = session?.refreshToken;
    session = null;
    error = null;
    notifyListeners();
    if (company != null) {
      try {
        if (company.user != null) await company.call('/logout', body: {});
      } catch (_) {
        /* Local logout still completes. */
      }
      company.close();
      if (api.browserAuth) {
        try {
          await api.logout('');
        } catch (_) {
          /* Local sign-out marker remains. */
        }
      }
      if (!_disposed) notifyListeners();
      return;
    }
    if (refreshToken == null && !api.browserAuth) return;
    try {
      await api.logout(refreshToken ?? '');
    } catch (_) {
      // Local sign-out completes when the server cannot be reached.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _authVersion++;
    companyApi?.close();
    api.dispose();
    super.dispose();
  }
}
