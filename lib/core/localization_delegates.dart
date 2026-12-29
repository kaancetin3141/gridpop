import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'constants/app_strings.dart';

/// Every delegate the app needs, for all supported languages.
///
/// Flutter's built-in delegates only accept English. Without a fallback, a
/// Turkish player has no [MaterialLocalizations] at all and every dialog (game
/// over, pause, second chance) throws instead of opening. The fallback serves
/// the English system labels, which the game itself never shows; its own texts
/// come from [AppStrings].
const List<LocalizationsDelegate<Object>> appLocalizationsDelegates =
    <LocalizationsDelegate<Object>>[
  AppLocalizations.delegate,
  _AnyLocale<MaterialLocalizations>(DefaultMaterialLocalizations.delegate),
  _AnyLocale<CupertinoLocalizations>(DefaultCupertinoLocalizations.delegate),
];

class _AnyLocale<T> extends LocalizationsDelegate<T> {
  const _AnyLocale(this._inner);

  final LocalizationsDelegate<T> _inner;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<T> load(Locale locale) => _inner.load(const Locale('en'));

  @override
  bool shouldReload(_AnyLocale<T> old) => false;
}
