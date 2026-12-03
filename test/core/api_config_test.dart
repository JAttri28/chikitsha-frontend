import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swasthya_setu/core/api_config.dart';

void main() {
  test('selects the local web API default', () {
    final configuration = ApiConfiguration.resolve(
      isWeb: true,
      platform: TargetPlatform.android,
    );

    expect(configuration.isValid, isTrue);
    expect(
      configuration.safeBaseUrl,
      'http://127.0.0.1:8001/api/v1',
    );
  });

  test('selects the Android emulator API default', () {
    final configuration = ApiConfiguration.resolve(
      isWeb: false,
      platform: TargetPlatform.android,
    );

    expect(configuration.isValid, isTrue);
    expect(
      configuration.safeBaseUrl,
      'http://10.0.2.2:8001/api/v1',
    );
  });

  test('uses an explicit host override for physical Android devices', () {
    final configuration = ApiConfiguration.resolve(
      isWeb: false,
      platform: TargetPlatform.android,
      override: 'http://192.168.1.25:8001/api/v1',
    );

    expect(configuration.isValid, isTrue);
    expect(configuration.safeBaseUrl, 'http://192.168.1.25:8001/api/v1');
  });

  test('explicit API_BASE_URL overrides platform defaults', () {
    final configuration = ApiConfiguration.resolve(
      isWeb: true,
      platform: TargetPlatform.android,
      override: 'https://api.example.test/api/v1',
    );

    expect(configuration.isValid, isTrue);
    expect(configuration.safeBaseUrl, 'https://api.example.test/api/v1');
  });

  test('rejects malformed, credentialed, or incomplete API URLs', () {
    for (final invalidUrl in [
      'not a URL',
      'ftp://api.example.test/api/v1',
      'http://user:password@api.example.test/api/v1',
      'http://api.example.test/api/v1?token=hidden',
      'http://api.example.test/wrong-prefix',
    ]) {
      final configuration = ApiConfiguration.resolve(
        isWeb: true,
        platform: TargetPlatform.windows,
        override: invalidUrl,
      );

      expect(configuration.isValid, isFalse);
      expect(configuration.safeBaseUrl, 'invalid (redacted)');
      expect(configuration.errorMessage, contains('API_BASE_URL'));
      expect(configuration.errorMessage, isNot(contains('hidden')));
    }
  });

  test('requires HTTPS in release builds', () {
    final insecure = ApiConfiguration.resolve(
      isWeb: true,
      platform: TargetPlatform.windows,
      override: 'http://api.example.test/api/v1',
      requireHttps: true,
    );
    final secure = ApiConfiguration.resolve(
      isWeb: true,
      platform: TargetPlatform.windows,
      override: 'https://api.example.test/api/v1',
      requireHttps: true,
    );

    expect(insecure.isValid, isFalse);
    expect(insecure.errorMessage, contains('HTTPS'));
    expect(secure.isValid, isTrue);
  });
}
