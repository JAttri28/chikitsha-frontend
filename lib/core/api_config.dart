import 'package:flutter/foundation.dart';

class ApiConfiguration {
  const ApiConfiguration._({
    required Uri? baseUri,
    required this.errorMessage,
  }) : _baseUri = baseUri;

  static const _configuredBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const webDevelopmentUrl = 'http://127.0.0.1:8001/api/v1';
  static const androidEmulatorDevelopmentUrl = 'http://10.0.2.2:8001/api/v1';

  static final current = resolve(
    override: _configuredBaseUrl,
    isWeb: kIsWeb,
    platform: defaultTargetPlatform,
    requireHttps: kReleaseMode,
  );

  final Uri? _baseUri;
  final String? errorMessage;

  bool get isValid => _baseUri != null;

  String get safeBaseUrl => _baseUri?.toString() ?? 'invalid (redacted)';

  Uri get baseUri {
    final uri = _baseUri;
    if (uri == null) {
      throw StateError('The API base URL configuration is invalid.');
    }
    return uri;
  }

  Uri get readinessUri => baseUri.replace(path: '/ready');

  Uri endpoint(String path, {Map<String, String>? query}) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return baseUri.replace(
      path: '${baseUri.path}$normalizedPath',
      queryParameters: query,
    );
  }

  static ApiConfiguration resolve({
    required bool isWeb,
    required TargetPlatform platform,
    String? override,
    bool requireHttps = false,
  }) {
    final configured = override?.trim();
    final candidate = configured != null && configured.isNotEmpty
        ? configured
        : isWeb
            ? webDevelopmentUrl
            : platform == TargetPlatform.android
                ? androidEmulatorDevelopmentUrl
                : webDevelopmentUrl;
    final uri = Uri.tryParse(candidate);

    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.path.replaceFirst(RegExp(r'/+$'), '') != '/api/v1') {
      return const ApiConfiguration._(
        baseUri: null,
        errorMessage:
            'API_BASE_URL is invalid. Use an HTTP(S) URL ending in /api/v1 without credentials or query parameters.',
      );
    }

    if (requireHttps && uri.scheme != 'https') {
      return const ApiConfiguration._(
        baseUri: null,
        errorMessage:
            'This release build requires an HTTPS API_BASE_URL ending in /api/v1.',
      );
    }

    return ApiConfiguration._(
      baseUri: uri.replace(
        path: '/api/v1',
        query: null,
        fragment: null,
      ),
      errorMessage: null,
    );
  }
}
