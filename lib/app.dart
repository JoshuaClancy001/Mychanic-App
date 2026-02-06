import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'utils/app_theme.dart';
import 'utils/app_router.dart';
import 'providers/language_provider.dart';
import 'l10n/app_localizations.dart';

class MychanicApp extends ConsumerWidget {
  const MychanicApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);
    final locale = ref.watch(languageProvider);
    
    return MaterialApp.router(
      title: 'Mychanic',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
      
      // Internationalization configuration
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: LanguageNotifier.supportedLocales,
      // Use the user's selected locale from languageProvider
      // Do NOT use localeResolutionCallback as it would override the user's choice with device locale
      locale: locale,
    );
  }
}
