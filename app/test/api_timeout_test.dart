import 'package:flutter_test/flutter_test.dart';
import 'package:trusttag_app/core/utils/api_timeout.dart';

void main() {
  test('returns value when future completes before timeout', () async {
    final result = await runWithTimeout(
      () async => 'loaded',
      timeout: const Duration(milliseconds: 200),
      operation: 'wallet_load',
    );
    expect(result, 'loaded');
  });

  test('throws ApiTimeoutException when future exceeds timeout', () async {
    expect(
      () => runWithTimeout<String>(
        () => Future<String>.delayed(
          const Duration(milliseconds: 200),
          () => 'late',
        ),
        timeout: const Duration(milliseconds: 25),
        operation: 'ai_assistant',
      ),
      throwsA(
        isA<ApiTimeoutException>()
            .having((e) => e.operation, 'operation', 'ai_assistant')
            .having((e) => e.timeout, 'timeout', const Duration(milliseconds: 25)),
      ),
    );
  });

  test('default client timeouts increase monotonically by workload', () {
    expect(AppTimeouts.publicRead < AppTimeouts.standardCall, isTrue);
    expect(AppTimeouts.standardCall < AppTimeouts.aiAssistant, isTrue);
    expect(AppTimeouts.aiAssistant < AppTimeouts.fileUpload, isTrue);
  });
}
