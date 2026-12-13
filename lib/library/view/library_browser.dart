import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:otzaria/library/bloc/library_bloc.dart';
import 'package:otzaria/library/bloc/library_event.dart';
import 'package:otzaria/library/bloc/library_state.dart';
import 'package:otzaria/navigation/bloc/navigation_bloc.dart';
import 'package:otzaria/navigation/bloc/navigation_event.dart';
import 'package:otzaria/navigation/bloc/navigation_state.dart';
import 'package:otzaria/settings/settings_bloc.dart';
import 'package:otzaria/settings/settings_state.dart';
import 'package:otzaria/tabs/bloc/tabs_bloc.dart';
import 'package:otzaria/tabs/bloc/tabs_event.dart';
import 'package:otzaria/models/books.dart';
import 'package:otzaria/library/models/library.dart';
import 'package:otzaria/tabs/models/pdf_tab.dart';
import 'package:otzaria/tabs/models/text_tab.dart';
import 'package:flutter_settings_screens/flutter_settings_screens.dart';
import 'package:otzaria/library/view/grid_items.dart';

class LibraryBrowser extends StatefulWidget {
  const LibraryBrowser({Key? key}) : super(key: key);

  @override
  State<LibraryBrowser> createState() => _LibraryBrowserState();
}

class _LibraryBrowserState extends State<LibraryBrowser>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  int _depth = 0;
  @override
  void initState() {
    super.initState();
    context.read<LibraryBloc>().add(LoadLibrary());
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, settingsState) {
      return BlocBuilder<LibraryBloc, LibraryState>(
        builder: (context, state) {
          if (state.isLoading) {
            return const Center(
                child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                Text('טוען ספרייה...'),
              ],
            ));
          }

          if (state.error != null) {
            return Center(child: Text('Error: ${state.error}'));
          }

          if (state.library == null) {
            return const Center(child: Text('No library data available'));
          }

          return Scaffold(
            appBar: AppBar(
              title: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.home),
                    tooltip: 'חזרה לתיקיה הראשית',
                    onPressed: () {
                      setState(() => _depth = 0);
                      context.read<LibraryBloc>().add(LoadLibrary());
                    },
                  ),
                  Expanded(
                    child: Center(
                        child: Text(state.currentCategory?.title ?? '',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.secondary,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ))),
                  ),
                ],
              ),
              leading: IconButton(
                icon: const Icon(Icons.arrow_upward),
                tooltip: 'חזרה לתיקיה הקודמת',
                onPressed: () {
                  if (state.currentCategory?.parent != null) {
                    setState(() => _depth = _depth > 0 ? _depth - 1 : 0);
                    context.read<LibraryBloc>().add(NavigateUp());
                  }
                },
              ),
            ),
            body: _buildContent(state),
          );
        },
      );
    });
  }

  Widget _buildContent(LibraryState state) {
    final items = _buildCategoryContent(state.currentCategory!);

    return FutureBuilder<List<Widget>>(
      future: items,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (snapshot.hasData && snapshot.data!.isEmpty) {
          return const Center(
            child: Text(
              'אין פריטים להצגה בתיקייה זו',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          );
        }
        return ListView.builder(
          shrinkWrap: true,
          key: PageStorageKey(state.currentCategory),
          itemCount: snapshot.data!.length,
          itemBuilder: (context, index) => snapshot.data![index],
        );
      },
    );
  }

  Future<List<Widget>> _buildCategoryContent(Category category) async {
    List<Widget> items = [];

    category.books.sort((a, b) => a.order.compareTo(b.order));
    category.subCategories.sort((a, b) => a.order.compareTo(b.order));

    if (_depth != 0) {
      // Add books
      items.add(
        MyGridView(
          items: Future.value(
            category.books.map((book) => _buildBookItem(book)).toList(),
          ),
        ),
      );

      // Add subcategories
      for (Category subCategory in category.subCategories) {
        subCategory.books.sort((a, b) => a.order.compareTo(b.order));
        subCategory.subCategories.sort((a, b) => a.order.compareTo(b.order));

        items.add(Center(child: HeaderItem(category: subCategory)));
        items.add(
          MyGridView(
            items: Future.value(
              [
                ...subCategory.books.map((book) => _buildBookItem(book)),
                ...subCategory.subCategories.map(
                  (cat) => CategoryGridItem(
                    category: cat,
                    onCategoryClickCallback: () => _openCategory(cat),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } else {
      items.add(
        MyGridView(
          items: Future.value(
            [
              ...category.books.map((book) => _buildBookItem(book)),
              ...category.subCategories.map(
                (cat) => CategoryGridItem(
                  category: cat,
                  onCategoryClickCallback: () => _openCategory(cat),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return items;
  }

  Widget _buildBookItem(Book book) {
    return BookGridItem(
      book: book,
      onBookClickCallback: () => _openBook(book),
    );
  }

  void _openBook(Book book) {
    if (book is PdfBook) {
      context.read<TabsBloc>().add(AddTab(PdfBookTab(
            book: book,
            pageNumber: 1,
            openLeftPane: (Settings.getValue<bool>('key-pin-sidebar') ??
                    false) ||
                (Settings.getValue<bool>('key-default-sidebar-open') ?? false),
          )));
    } else if (book is TextBook) {
      context.read<TabsBloc>().add(AddTab(TextBookTab(
            book: book,
            index: 0,
            openLeftPane: (Settings.getValue<bool>('key-pin-sidebar') ??
                    false) ||
                (Settings.getValue<bool>('key-default-sidebar-open') ?? false),
          )));
    }
    context.read<NavigationBloc>().add(const NavigateToScreen(Screen.reading));
  }

  void _openCategory(Category category) {
    setState(() => _depth++);
    context.read<LibraryBloc>().add(NavigateToCategory(category));
  }
}
