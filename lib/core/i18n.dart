import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tr_table.dart';

// App language: Turkmen by default, Russian as the second language.
// Texts are written in English in the code and looked up in [kTr]
// (lib/core/tr_table.dart): tr('Pickup') → 'Nireden' / 'Откуда'.
// This file is the same in every Ak Ulag Flutter app.

enum AppLang { tk, ru }

extension AppLangName on AppLang {
  /// The language's name in itself, for the switch.
  String get label => this == AppLang.tk ? 'Türkmençe' : 'Русский';
  String get short => this == AppLang.tk ? 'TM' : 'RU';
}

class Lang {
  Lang._();
  static const _key = 'app_lang';
  static AppLang current = AppLang.tk;

  static Locale get locale => Locale(current.name);

  /// Language code for the server and the address search.
  static String get code => current.name;

  /// Reads the saved choice; Turkmen until the user picks Russian.
  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      current = p.getString(_key) == 'ru' ? AppLang.ru : AppLang.tk;
    } catch (_) {}
  }

  /// Switches the language and redraws every screen at once.
  static Future<void> set(AppLang lang) async {
    if (lang == current) return;
    current = lang;
    final root = WidgetsBinding.instance.rootElement;
    if (root != null) {
      void mark(Element e) {
        e.markNeedsBuild();
        e.visitChildren(mark);
      }

      root.visitChildren(mark);
    }
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, lang.name);
    } catch (_) {}
  }

  static const supportedLocales = [Locale('tk'), Locale('ru')];

  static final List<LocalizationsDelegate<dynamic>> delegates = [
    _TkDelegate<MaterialLocalizations>(() => const _TkMaterialLocalizations()),
    _TkDelegate<CupertinoLocalizations>(() => const DefaultCupertinoLocalizations()),
    _TkDelegate<WidgetsLocalizations>(() => const DefaultWidgetsLocalizations()),
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];
}

/// The text in the current language; {0}, {1}… are replaced by [args].
/// Unknown texts (e.g. a new server message) are shown as they are.
String tr(String text, [List<Object?> args = const []]) {
  final row = kTr[text];
  var s = row == null ? text : row[Lang.current.index];
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i] ?? ''}');
  }
  return s;
}

/// Turkmen / Русский switch for menus and the sign-in screen.
class LanguageSwitch extends StatelessWidget {
  final bool compact;
  const LanguageSwitch({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<AppLang>(
      segments: [
        for (final l in AppLang.values)
          ButtonSegment(value: l, label: Text(compact ? l.short : l.label)),
      ],
      selected: {Lang.current},
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      onSelectionChanged: (s) => Lang.set(s.first),
    );
  }
}

class _TkDelegate<T> extends LocalizationsDelegate<T> {
  final T Function() make;
  const _TkDelegate(this.make);

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'tk';

  @override
  Future<T> load(Locale locale) => SynchronousFuture<T>(make());

  @override
  bool shouldReload(covariant LocalizationsDelegate<T> old) => false;
}

/// Flutter has no Turkmen texts for its own widgets (dialog buttons, date
/// picker, copy/paste…), so the ones people see are given here.
class _TkMaterialLocalizations extends DefaultMaterialLocalizations {
  const _TkMaterialLocalizations();

  static const _months = [
    'Ýanwar', 'Fewral', 'Mart', 'Aprel', 'Maý', 'Iýun',
    'Iýul', 'Awgust', 'Sentýabr', 'Oktýabr', 'Noýabr', 'Dekabr',
  ];
  static const _days = ['Ýekşenbe', 'Duşenbe', 'Sişenbe', 'Çarşenbe', 'Penşenbe', 'Anna', 'Şenbe'];

  @override
  String get okButtonLabel => 'BOLÝAR';
  @override
  String get cancelButtonLabel => 'ÝATYR';
  @override
  String get closeButtonLabel => 'ÝAP';
  @override
  String get continueButtonLabel => 'DOWAM ET';
  @override
  String get saveButtonLabel => 'ÝATDA SAKLA';
  @override
  String get backButtonTooltip => 'Yza';
  @override
  String get closeButtonTooltip => 'Ýap';
  @override
  String get deleteButtonTooltip => 'Poz';
  @override
  String get moreButtonTooltip => 'Başga';
  @override
  String get openAppDrawerTooltip => 'Menýuny aç';
  @override
  String get searchFieldLabel => 'Gözleg';
  @override
  String get copyButtonLabel => 'Göçür';
  @override
  String get cutButtonLabel => 'Kes';
  @override
  String get pasteButtonLabel => 'Goý';
  @override
  String get selectAllButtonLabel => 'Hemmesini saýla';
  @override
  String get showMenuTooltip => 'Menýuny görkez';
  @override
  String get refreshIndicatorSemanticLabel => 'Täzele';
  @override
  String get datePickerHelpText => 'Senäni saýlaň';
  @override
  String get dateRangePickerHelpText => 'Aralygy saýlaň';
  @override
  String get dateRangeStartLabel => 'Başlangyç sene';
  @override
  String get dateRangeEndLabel => 'Soňky sene';
  @override
  String get dateInputLabel => 'Senäni giriziň';
  @override
  String get dateHelpText => 'gg.aa.ýýýý';
  @override
  String get inputDateModeButtonLabel => 'Girizmäge geç';
  @override
  String get calendarModeButtonLabel => 'Senenama geç';
  @override
  String get invalidDateFormatLabel => 'Nädogry görnüş.';
  @override
  String get invalidDateRangeLabel => 'Nädogry aralyk.';
  @override
  String get timePickerHourLabel => 'Sagat';
  @override
  String get timePickerMinuteLabel => 'Minut';
  @override
  String get timePickerDialHelpText => 'Wagty saýlaň';
  @override
  String get timePickerInputHelpText => 'Wagty giriziň';
  @override
  String get invalidTimeLabel => 'Dogry wagt giriziň';
  @override
  String get anteMeridiemAbbreviation => 'AM';
  @override
  String get postMeridiemAbbreviation => 'PM';
  @override
  int get firstDayOfWeekIndex => 1;
  @override
  List<String> get narrowWeekdays => const ['Ý', 'D', 'S', 'Ç', 'P', 'A', 'Ş'];
  @override
  String formatMonthYear(DateTime date) => '${_months[date.month - 1]} ${date.year}';
  @override
  String formatShortMonthDay(DateTime date) => '${date.day} ${_months[date.month - 1].substring(0, 3)}';
  @override
  String formatMediumDate(DateTime date) =>
      '${_days[date.weekday % 7].substring(0, 3)}, ${date.day} ${_months[date.month - 1].substring(0, 3)}';
  @override
  String formatFullDate(DateTime date) =>
      '${_days[date.weekday % 7]}, ${date.day} ${_months[date.month - 1]} ${date.year}';
  @override
  String formatCompactDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  @override
  String formatShortDate(DateTime date) => '${date.day} ${_months[date.month - 1].substring(0, 3)} ${date.year}';
  @override
  TimeOfDayFormat timeOfDayFormat({bool alwaysUse24HourFormat = false}) => TimeOfDayFormat.HH_colon_mm;
}
