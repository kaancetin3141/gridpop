import 'package:flutter/material.dart';

import 'core/constants/app_strings.dart';
import 'core/localization_delegates.dart';
import 'core/theme/app_theme.dart';
import 'state/app_scope.dart';
import 'screens/home/home_screen.dart';

/// Root widget of GridPop.
///
/// Only two things can change the app shell: the theme and the language, both
/// owned by [SettingsController]. Every other state change rebuilds a much
/// smaller subtree.
class GridPopApp extends StatefulWidget {
  const GridPopApp({super.key, required this.services});

  final AppServices services;

  @override
  State<GridPopApp> createState() => _GridPopAppState();
}

class _GridPopAppState extends State<GridPopApp> {
  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: widget.services,
      child: ListenableBuilder(
        listenable: Listenable.merge(<Listenable>[
          widget.services.settings,
          widget.services.inventory.skin,
        ]),
        builder: (BuildContext context, Widget? child) {
          final settings = widget.services.settings;
          final block = widget.services.inventory.skin.value?.block;
          return MaterialApp(
            title: 'GridPop',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(style: settings.visualStyle, block: block),
            darkTheme: AppTheme.dark(style: settings.visualStyle, block: block),
            themeMode: settings.themeMode,
            locale: settings.locale,
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}