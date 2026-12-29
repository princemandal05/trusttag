import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = true;

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Render the first frame immediately; warm Google Fonts asynchronously
  // after the frame draws so startup never stalls on network lookups.
  runApp(const ProviderScope(child: TrustTagApp()));

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_preloadFonts());
  });
}

Future<void> _preloadFonts() async {
  try {
    await GoogleFonts.pendingFonts().timeout(const Duration(seconds: 5));
  } on Object catch (error) {
    if (kDebugMode) {
      debugPrint('Font preload skipped: $error');
    }
  }
}
