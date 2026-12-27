import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/offline/offline_store.dart';
import 'core/push/firebase_push_messaging.dart';
import 'core/push/push_messaging.dart';
import 'core/theme/theme_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final offlineStore = await openOfflineStore();
  // `null` zonder Firebase-defines: push staat dan uit.
  final pushMessaging = await initializePushMessaging();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        offlineStoreProvider.overrideWithValue(offlineStore),
        pushMessagingProvider.overrideWithValue(pushMessaging),
      ],
      child: const AssistjeApp(),
    ),
  );
}
