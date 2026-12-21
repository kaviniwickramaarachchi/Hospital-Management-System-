import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Error with the server's human-readable message.
class ApiError implements Exception {
  final int? status;
  final String message;
  ApiError(this.status, this.message);
  @override
  String toString() => message;
}

/// HTTP client for the Spring Boot API. Adds the access token, refreshes it once on 401,
/// and turns server errors into [ApiError] with the server's message.
class Api {
  Api._();
  static final Api instance = Api._();

  /// Where the Spring Boot backend is:
  /// * --dart-define=API_URL=http://host:8080 always wins;
  /// * web app served by the backend itself (port 8080 or behind a proxy): same origin;
  /// * web app run from Android Studio / `flutter run -d chrome` (dev server on another port): same host, port 8080;
  /// * Android emulator: 10.0.2.2 is the computer running the emulator;
  /// * Windows / other desktop: localhost.
  static final String baseUrl = _resolveBaseUrl();

  static String _resolveBaseUrl() {
    const fromEnv = String.fromEnvironment('API_URL');
    if (fromEnv.isNotEmpty) return fromEnv.endsWith('/') ? fromEnv.substring(0, fromEnv.length - 1) : fromEnv;
    if (kIsWeb) {
      final u = Uri.base;
      if (!u.hasPort || u.port == 8080 || u.port == 80 || u.port == 443) return u.origin;
      return '${u.scheme}://${u.host}:8080';
    }
    if (defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:8080';
    return 'http://localhost:8080';
  }

  late final Dio _dio = Dio(BaseOptions(baseUrl: '$baseUrl/api', connectTimeout: const Duration(seconds: 15), receiveTimeout: const Duration(seconds: 60)))
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) {
          if (accessToken != null) o.headers['Authorization'] = 'Bearer $accessToken';
          h.next(o);
        },
      ),
    );

  String? accessToken;
  String? refreshToken;

  /// Called when the session cannot be refreshed (the app returns to login).
  void Function()? onSessionExpired;
  Future<void>? _refreshing;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) => _send(() => _dio.get(path, queryParameters: _clean(query)));
  Future<dynamic> post(String path, [Object? body]) => _send(() => _dio.post(path, data: body));
  Future<dynamic> put(String path, [Object? body]) => _send(() => _dio.put(path, data: body));
  Future<dynamic> patch(String path, [Object? body]) => _send(() => _dio.patch(path, data: body));
  Future<dynamic> delete(String path) => _send(() => _dio.delete(path));

  Future<Uint8List> bytes(String path, {Map<String, dynamic>? query}) async {
    final r = await _send(
      () => _dio.get<List<int>>(
        path,
        queryParameters: _clean(query),
        options: Options(responseType: ResponseType.bytes),
      ),
    );
    return Uint8List.fromList(r as List<int>);
  }

  /// Multipart form: text [fields] plus an optional file (PDF, Word, JPEG or PNG) under [fileField].
  Future<dynamic> form(String path, Map<String, String> fields, {Uint8List? file, String? filename, String fileField = 'file'}) {
    DioMediaType typeOf(String name) {
      final ext = name.toLowerCase().split('.').last;
      return switch (ext) {
        'pdf' => DioMediaType('application', 'pdf'),
        'png' => DioMediaType('image', 'png'),
        'jpg' || 'jpeg' => DioMediaType('image', 'jpeg'),
        'doc' => DioMediaType('application', 'msword'),
        'docx' => DioMediaType('application', 'vnd.openxmlformats-officedocument.wordprocessingml.document'),
        _ => DioMediaType('application', 'octet-stream'),
      };
    }

    return _send(
      () => _dio.post(
        path,
        data: FormData.fromMap({
          ...fields,
          if (file != null && filename != null) fileField: MultipartFile.fromBytes(file, filename: filename, contentType: typeOf(filename)),
        }),
      ),
    );
  }

  Future<dynamic> upload(String path, Uint8List data, String filename, {Map<String, dynamic>? query}) {
    final ext = filename.toLowerCase().split('.').last;
    final type = ext == 'pdf' ? DioMediaType('application', 'pdf') : DioMediaType('image', ext == 'png' ? 'png' : 'jpeg');
    return _send(
      () => _dio.post(
        path,
        queryParameters: query,
        data: FormData.fromMap({'file': MultipartFile.fromBytes(data, filename: filename, contentType: type)}),
      ),
    );
  }

  Map<String, dynamic>? _clean(Map<String, dynamic>? q) => q == null ? null : (Map.of(q)..removeWhere((k, v) => v == null || (v is String && v.isEmpty)));

  Future<dynamic> _send(Future<Response> Function() request, {bool retried = false}) async {
    try {
      final r = await request();
      return r.data;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final isAuthCall = e.requestOptions.path.startsWith('/auth/login') || e.requestOptions.path.startsWith('/auth/refresh');
      if (status == 401 && !retried && !isAuthCall && refreshToken != null) {
        if (await _tryRefresh()) return _send(request, retried: true);
        onSessionExpired?.call();
      }
      throw _toError(e);
    }
  }

  Future<bool> _tryRefresh() async {
    _refreshing ??= () async {
      try {
        final r = await _dio.post('/auth/refresh', data: {'refreshToken': refreshToken});
        accessToken = r.data['accessToken'];
        refreshToken = r.data['refreshToken'];
      } catch (_) {
        accessToken = null;
        refreshToken = null;
      }
    }();
    await _refreshing;
    _refreshing = null;
    return accessToken != null;
  }

  ApiError _toError(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['message'] != null) return ApiError(e.response?.statusCode, data['message'].toString());
    if (e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout) {
      return ApiError(null, 'Cannot reach the server. Check the network connection.');
    }
    return ApiError(e.response?.statusCode, 'Request failed (${e.response?.statusCode ?? e.type.name})');
  }
}

final api = Api.instance;
