import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_settings_screens/flutter_settings_screens.dart';
import 'package:otzaria/settings/settings_bloc.dart';
import 'package:otzaria/settings/settings_state.dart';
import 'package:otzaria/tabs/models/text_tab.dart';
import 'package:otzaria/text_book/bloc/text_book_bloc.dart';
import 'package:otzaria/text_book/bloc/text_book_event.dart';
import 'package:otzaria/text_book/bloc/text_book_state.dart';
import 'package:otzaria/tabs/models/tab.dart';
import 'package:otzaria/text_book/view/combined_view/combined_book_screen.dart';
import 'package:otzaria/text_book/view/splited_view/splited_view_screen.dart';
import 'package:otzaria/text_book/view/toc_navigator_screen.dart';

class TextBookViewerBloc extends StatefulWidget {
  final void Function(OpenedTab) openBookCallback;
  final TextBookTab tab;

  const TextBookViewerBloc({
    Key? key,
    required this.openBookCallback,
    required this.tab,
  }) : super(key: key);

  @override
  State<TextBookViewerBloc> createState() => _TextBookViewerBlocState();
}

class _TextBookViewerBlocState extends State<TextBookViewerBloc>
    with TickerProviderStateMixin {
  final FocusNode textSearchFocusNode = FocusNode();
  final FocusNode navigationSearchFocusNode = FocusNode();
  late TabController tabController;

  String? encodeQueryParameters(Map<String, String> params) {
    return params.entries
        .map(
          (MapEntry<String, String> e) =>
              '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}',
        )
        .join('&');
  }

    @override
    void initState() {
      super.initState();
    
      // אם יש טקסט חיפוש (searchText), נתחיל בלשונית 'חיפוש' (שנמצאת במקום ה-1)
      // אחרת, נתחיל בלשונית 'ניווט' (שנמצאת במקום ה-0)
      final int initialIndex = widget.tab.searchText.isNotEmpty ? 1 : 0;
    
      // יוצרים את בקר הלשוניות עם האינדקס ההתחלתי שקבענו
      tabController = TabController(
        length: 4, // יש 4 לשוניות
        vsync: this,
        initialIndex: initialIndex,
      );   
    }

  @override
  void dispose() {
    tabController.dispose();
    textSearchFocusNode.dispose();
    navigationSearchFocusNode.dispose();
    super.dispose();
  }

  void _openLeftPaneTab(int index) {
    context.read<TextBookBloc>().add(const ToggleLeftPane(true));
    tabController.index = index;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsBloc, SettingsState>(
      builder: (context, settingsState) {
        return BlocBuilder<TextBookBloc, TextBookState>(
          bloc: context.read<TextBookBloc>(),
          builder: (context, state) {
          if (state is TextBookInitial) {
            context.read<TextBookBloc>().add(
              LoadContent(
                fontSize: settingsState.fontSize,
                showSplitView: Settings.getValue<bool>('key-splited-view') ?? false,
                removeNikud: settingsState.defaultRemoveNikud,
              ),
            );
          }

        if (state is TextBookInitial || state is TextBookLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state is TextBookError) {
          return Center(child: Text('Error: ${(state).message}'));
        }

        if (state is TextBookLoaded) {
          return LayoutBuilder(
            builder: (context, constrains) {
              final wideScreen = (MediaQuery.of(context).size.width >= 600);
              return Scaffold(
                appBar: _buildAppBar(context, state, wideScreen),
                body: _buildBody(context, state, wideScreen),
              );
            },
          );
        }

        // Fallback
        return const Center(child: Text('Unknown state'));
      },
    );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    TextBookLoaded state,
    bool wideScreen,
  ) {
    return AppBar(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: Border(
        bottom: BorderSide(
          color: Theme.of(context).colorScheme.outlineVariant,
          width: 0.3,
        ),
      ),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      title: _buildTitle(state),
      leading: _buildMenuButton(context, state),
      actions: _buildActions(context, state, wideScreen),
    );
  }

  Widget _buildTitle(TextBookLoaded state) {
    return state.currentTitle != null
        ? SelectionArea(
            child: Text(
              state.currentTitle!,
              style: const TextStyle(fontSize: 17),
              textAlign: TextAlign.end,
            ),
          )
        : const SizedBox.shrink();
  }

  Widget _buildMenuButton(BuildContext context, TextBookLoaded state) {
    return IconButton(
      icon: const Icon(Icons.menu),
      tooltip: "תוכן עניינים",
      onPressed: () =>
          context.read<TextBookBloc>().add(ToggleLeftPane(!state.showLeftPane)),
    );
  }

  List<Widget> _buildActions(
    BuildContext context,
    TextBookLoaded state,
    bool wideScreen,
  ) {
    // Otzaria Lite: reading tools only.
    return [
      _buildNikudButton(context, state),
      if (wideScreen) ...[
        _buildZoomInButton(context, state),
        _buildZoomOutButton(context, state),
        _buildFirstPageButton(state),
        _buildPreviousPageButton(state),
        _buildNextPageButton(state),
        _buildLastPageButton(state),
      ],
    ];
  }

  Widget _buildNikudButton(BuildContext context, TextBookLoaded state) {
    return IconButton(
      onPressed: () =>
          context.read<TextBookBloc>().add(ToggleNikud(!state.removeNikud)),
      icon: const Icon(Icons.format_overline),
      tooltip: 'הצג או הסתר ניקוד',
    );
  }

  Widget _buildZoomInButton(BuildContext context, TextBookLoaded state) {
    return IconButton(
      icon: const Icon(Icons.zoom_in),
      tooltip: 'הגדלת טקסט',
      onPressed: () => context.read<TextBookBloc>().add(
            UpdateFontSize(min(50.0, state.fontSize + 3)),
          ),
    );
  }

  Widget _buildZoomOutButton(BuildContext context, TextBookLoaded state) {
    return IconButton(
      icon: const Icon(Icons.zoom_out),
      tooltip: 'הקטנת טקסט',
      onPressed: () => context.read<TextBookBloc>().add(
            UpdateFontSize(max(15.0, state.fontSize - 3)),
          ),
    );
  }

  Widget _buildFirstPageButton(TextBookLoaded state) {
    return IconButton(
      icon: const Icon(Icons.first_page),
      tooltip: 'תחילת הספר',
      onPressed: () {
        state.scrollController.scrollTo(
          index: 0,
          duration: const Duration(milliseconds: 300),
        );
      },
    );
  }

  Widget _buildPreviousPageButton(TextBookLoaded state) {
    return IconButton(
      icon: const Icon(Icons.navigate_before),
      tooltip: 'הקטע הקודם',
      onPressed: () {
        state.scrollController.scrollTo(
          duration: const Duration(milliseconds: 300),
          index: max(
            0,
            state.positionsListener.itemPositions.value.first.index - 1,
          ),
        );
      },
    );
  }

  Widget _buildNextPageButton(TextBookLoaded state) {
    return IconButton(
      icon: const Icon(Icons.navigate_next),
      tooltip: 'הקטע הבא',
      onPressed: () {
        state.scrollController.scrollTo(
          index: max(
            state.positionsListener.itemPositions.value.first.index + 1,
            state.positionsListener.itemPositions.value.length - 1,
          ),
          duration: const Duration(milliseconds: 300),
        );
      },
    );
  }

  Widget _buildLastPageButton(TextBookLoaded state) {
    return IconButton(
      icon: const Icon(Icons.last_page),
      tooltip: 'סוף הספר',
      onPressed: () {
        state.scrollController.scrollTo(
          index: state.content.length,
          duration: const Duration(milliseconds: 300),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    TextBookLoaded state,
    bool wideScreen,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) => MediaQuery.of(context).size.width < 600
          ? Stack(
              children: [
                _buildHTMLViewer(state),
                Container(
                  color: Theme.of(context).colorScheme.surface,
                  child: _buildTabBar(state),
                ),
              ],
            )
          : Row(
              children: [
                _buildTabBar(state),
                Expanded(child: _buildHTMLViewer(state)),
              ],
            ),
    );
  }

  Widget _buildHTMLViewer(TextBookLoaded state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 5, 5),
      child: GestureDetector(
        onScaleUpdate: (details) {
          context.read<TextBookBloc>().add(
                UpdateFontSize((state.fontSize * details.scale).clamp(15, 60)),
              );
        },
        child: NotificationListener<UserScrollNotification>(
          onNotification: (scrollNotification) {
            if (!(state.pinLeftPane ||
                (Settings.getValue<bool>('key-pin-sidebar') ?? false))) {
              Future.microtask(() {
                context.read<TextBookBloc>().add(const ToggleLeftPane(false));
              });
            }
            return false;
          },
          child: Focus(
            focusNode: FocusNode(),
            autofocus: !Platform.isAndroid,
            child: _buildSplitedOrCombinedView(state),
          ),
        ),
      ),
    );
  }

  Widget _buildSplitedOrCombinedView(TextBookLoaded state) {
    if (state.showSplitView && state.activeCommentators.isNotEmpty) {
      return SplitedViewScreen(
        content: state.content,
        openBookCallback: widget.openBookCallback,
        searchTextController: TextEditingValue(text: state.searchText),
        openLeftPaneTab: _openLeftPaneTab,
        tab: widget.tab,
      );
    }

    return BlocBuilder<SettingsBloc, SettingsState>(
      builder: (context, settingsState) {
        return Padding(
          padding: state.showLeftPane
              ? EdgeInsets.zero
              : EdgeInsets.symmetric(horizontal: settingsState.paddingSize),
          child: _buildCombinedView(state),
        );
      },
    );
  }

  Widget _buildCombinedView(TextBookLoaded state) {
    return CombinedView(
      data: state.content,
      textSize: state.fontSize,
      openBookCallback: widget.openBookCallback,
      openLeftPaneTab: _openLeftPaneTab,
      showSplitedView: ValueNotifier(state.showSplitView),
      tab: widget.tab,
    );
  }

  Widget _buildTabBar(TextBookLoaded state) {
    // Otzaria Lite: the side pane only shows the book's table of contents.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (state.showLeftPane && !Platform.isAndroid) {
        navigationSearchFocusNode.requestFocus();
      }
    });
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      child: SizedBox(
        width: state.showLeftPane ? 400 : 0,
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(12.0),
                    child: Text('תוכן עניינים',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                if (MediaQuery.of(context).size.width >= 600)
                  IconButton(
                    onPressed: (Settings.getValue<bool>('key-pin-sidebar') ??
                            false)
                        ? null
                        : () => context.read<TextBookBloc>().add(
                              TogglePinLeftPane(!state.pinLeftPane),
                            ),
                    icon: const Icon(Icons.push_pin),
                    isSelected: state.pinLeftPane ||
                        (Settings.getValue<bool>('key-pin-sidebar') ?? false),
                  ),
              ],
            ),
            Expanded(child: _buildTocViewer(context, state)),
          ],
        ),
      ),
    );
  }

  Widget _buildTocViewer(BuildContext context, TextBookLoaded state) {
    return TocViewer(
      scrollController: state.scrollController,
      focusNode: navigationSearchFocusNode,
      closeLeftPaneCallback: () =>
          context.read<TextBookBloc>().add(const ToggleLeftPane(false)),
    );
  }
}
