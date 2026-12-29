import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Flutter client contains no server-only API keys or secret SDKs', () {
    final forbiddenContentPatterns = <String, RegExp>{
      'GEMINI_API_KEY reference': RegExp(r'\bGEMINI_API_KEY\b'),
      'REDIS_URL reference': RegExp(r'\bREDIS_URL\b'),
      'PASSWORD_PEPPER reference': RegExp(r'\bPASSWORD_PEPPER\b'),
      'Google/Gemini API key literal': RegExp(r'AIza[0-9A-Za-z_-]{20,}'),
      'Provider API key literal': RegExp(r'\bsk-[0-9A-Za-z_-]{20,}\b'),
      'Direct Gemini REST endpoint': RegExp(
        r'generativelanguage\.googleapis\.com',
        caseSensitive: false,
      ),
    };

    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue);

    final violations = <String>[];
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final isGeneratedFirebaseConfig =
          entity.path.replaceAll('\\', '/').endsWith('lib/firebase_options.dart');
      final content = entity.readAsStringSync();
      for (final entry in forbiddenContentPatterns.entries) {
        // FlutterFire's generated firebase_options.dart holds public Firebase
        // client identifiers (enforced by Firestore rules), never Gemini keys.
        if (isGeneratedFirebaseConfig &&
            entry.key == 'Google/Gemini API key literal') {
          continue;
        }
        if (entry.value.hasMatch(content)) {
          violations.add('${entity.path}: ${entry.key}');
        }
      }
    }

    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final bannedPkg in const [
      'google_generative_ai:',
      'firebase_ai:',
      'flutter_dotenv:',
      'redis:',
    ]) {
      if (pubspec.contains(bannedPkg)) {
        violations.add('pubspec.yaml: banned client dependency $bannedPkg');
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'Server-only secrets or SDKs leaked into Flutter client:\n'
          '${violations.join('\n')}',
    );
  });
}
