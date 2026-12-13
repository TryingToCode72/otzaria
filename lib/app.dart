import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:otzaria/settings/settings_bloc.dart';
import 'package:otzaria/settings/settings_state.dart';
import 'package:otzaria/navigation/main_window_screen.dart';
import 'package:otzaria/lite/lite_theme.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsBloc, SettingsState>(
      builder: (context, settingsState) {
        final state = settingsState;
        return MaterialApp(
          localizationsDelegates: const [
            GlobalCupertinoLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale("he", "IL"),
          ],
          locale: const Locale("he", "IL"),
          title: 'אוצריא לייט',
          debugShowCheckedModeBanner: false,
          // Otzaria Lite has no settings screen, so follow the system's
          // light/dark preference (a saved dark-mode setting still wins).
          theme: buildLiteTheme(Brightness.light, state.seedColor),
          darkTheme: buildLiteTheme(Brightness.dark, state.seedColor),
          themeMode: state.isDarkMode ? ThemeMode.dark : ThemeMode.system,
          home: const MainWindowScreen(),
        );
      },
    );
  }
}
