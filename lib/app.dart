import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:app_links/app_links.dart';
import 'utils/app_theme.dart';
import 'utils/app_router.dart';
import 'providers/language_provider.dart';
import 'l10n/app_localizations.dart';

class MychanicApp extends ConsumerStatefulWidget {
  const MychanicApp({super.key});

  @override
  ConsumerState<MychanicApp> createState() => _MychanicAppState();
}

class _MychanicAppState extends ConsumerState<MychanicApp> {
  late final AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
  }

  Future<void> _initDeepLinks() async {
    _appLinks = AppLinks();

    // Handle links while app is already running
    _linkSubscription = _appLinks.uriLinkStream.listen(
      _handleDeepLink,
      onError: (_) {},
    );

    // Handle the link that launched a cold start
    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) _handleDeepLink(initialUri);
    } catch (_) {}
  }

  void _handleDeepLink(Uri uri) {
    if (uri.scheme == 'mychanic' &&
        uri.host == 'invite' &&
        uri.path == '/setup') {
      final token = uri.queryParameters['token'];
      if (token != null && token.isNotEmpty) {
        final router = ref.read(goRouterProvider);
        router.go('/invite/setup?token=$token');
      }
    }
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
