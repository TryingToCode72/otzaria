import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:otzaria/navigation/bloc/navigation_bloc.dart';
import 'package:otzaria/navigation/bloc/navigation_event.dart';
import 'package:otzaria/navigation/bloc/navigation_state.dart';
import 'package:otzaria/empty_library/empty_library_screen.dart';
import 'package:otzaria/library/view/library_browser.dart';
import 'package:otzaria/tabs/reading_screen.dart';

/// Otzaria Lite main window: only two places, the library index (ספרייה)
/// and the open books (עיון).
class MainWindowScreen extends StatefulWidget {
  const MainWindowScreen({super.key});

  @override
  MainWindowScreenState createState() => MainWindowScreenState();
}

class MainWindowScreenState extends State<MainWindowScreen> {
  late final PageController pageController;

  static const List<Screen> _screens = [Screen.library, Screen.reading];

  final List<Widget> _pages = const [
    KeepAlivePage(child: LibraryBrowser()),
    KeepAlivePage(child: ReadingScreen()),
  ];

  int _pageFor(Screen screen) {
    final index = _screens.indexOf(screen);
    // Any screen that does not exist in Lite falls back to the reading page.
    return index == -1 ? 1 : index;
  }

  @override
  void initState() {
    super.initState();
    pageController = PageController(
      initialPage:
          _pageFor(context.read<NavigationBloc>().state.currentScreen),
    );
  }

  @override
  void dispose() {
    pageController.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    context.read<NavigationBloc>().add(NavigateToScreen(_screens[index]));
  }

  void _handleNavigationChange(BuildContext context, NavigationState state) {
    if (!mounted || !pageController.hasClients) return;
    final target = _pageFor(state.currentScreen);
    if (pageController.page?.round() != target) {
      pageController.jumpToPage(target);
    }
  }

  static const _destinations = [
    NavigationDestination(icon: Icon(Icons.library_books), label: 'ספרייה'),
    NavigationDestination(icon: Icon(Icons.menu_book), label: 'עיון'),
  ];

  @override
  Widget build(BuildContext context) {
    return BlocListener<NavigationBloc, NavigationState>(
      listenWhen: (previous, current) =>
          previous.currentScreen != current.currentScreen,
      listener: _handleNavigationChange,
      child: BlocBuilder<NavigationBloc, NavigationState>(
        builder: (context, state) {
          if (state.isLibraryEmpty) {
            return EmptyLibraryScreen(
              onLibraryLoaded: () {
                context.read<NavigationBloc>().refreshLibrary();
              },
            );
          }

          final selected = _pageFor(state.currentScreen);

          return SafeArea(
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: OrientationBuilder(
                builder: (context, orientation) {
                  final pageView = PageView(
                    physics: const NeverScrollableScrollPhysics(),
                    controller: pageController,
                    children: _pages,
                  );

                  if (orientation == Orientation.landscape) {
                    return Row(
                      children: [
                        NavigationRail(
                          labelType: NavigationRailLabelType.all,
                          destinations: [
                            for (final d in _destinations)
                              NavigationRailDestination(
                                icon: d.icon,
                                label: Text(d.label),
                              ),
                          ],
                          selectedIndex: selected,
                          onDestinationSelected: _goTo,
                        ),
                        Expanded(child: pageView),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      Expanded(child: pageView),
                      NavigationBar(
                        destinations: _destinations,
                        selectedIndex: selected,
                        onDestinationSelected: _goTo,
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class KeepAlivePage extends StatefulWidget {
  final Widget child;

  const KeepAlivePage({
    super.key,
    required this.child,
  });

  @override
  State<KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}