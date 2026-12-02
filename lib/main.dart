import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants.dart';
import 'core/firebase_setup.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode_provider.dart';
import 'core/widgets/states.dart';
import 'features/auth/data/demo_auth_repository.dart';
import 'features/auth/presentation/auth_providers.dart';
import 'firebase_options.dart';

/// Run with `--dart-define=DEMO=true` to preview the UI without Firebase.
const _demo = bool.fromEnvironment('DEMO');
const _demoFirstRun = bool.fromEnvironment('DEMO_FIRST_RUN');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (_demo) {
    runApp(ProviderScope(
      overrides: [
        authRepositoryProvider
            .overrideWithValue(DemoAuthRepository(firstRun: _demoFirstRun)),
      ],
      child: const WarehouseApp(),
    ));
    return;
  }

  if (!DefaultFirebaseOptions.isConfigured) {
    runApp(const _FirebaseNotConfiguredApp());
    return;
  }

  await initFirebase();
  runApp(const ProviderScope(child: WarehouseApp()));
}

class WarehouseApp extends ConsumerWidget {
  const WarehouseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      // Arabic (Egypt) + RTL everywhere.
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}

class _FirebaseNotConfiguredApp extends StatelessWidget {
  const _FirebaseNotConfiguredApp();
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        locale: const Locale('ar', 'EG'),
        supportedLocales: const [Locale('ar', 'EG')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const Scaffold(
          body: MessageView(
            icon: Icons.settings_suggest_outlined,
            title: 'Firebase لسه متضبطش',
            message:
                'شغل الأمر:\nflutterfire configure\nوبعدين شغل التطبيق تاني. التفاصيل في README.md',
          ),
        ),
      );
}
