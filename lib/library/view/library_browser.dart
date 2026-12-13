import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:otzaria/library/bloc/library_bloc.dart';
import 'package:otzaria/library/bloc/library_event.dart';
import 'package:otzaria/library/bloc/library_state.dart';
import 'package:otzaria/navigation/bloc/navigation_bloc.dart';
import 'package:otzaria/navigation/bloc/navigation_event.dart';
import 'package:otzaria/navigation/bloc/navigation_state.dart';
import 'package:otzaria/tabs/bloc/tabs_bloc.dart';
import 'package:otzaria/tabs/bloc/tabs_event.dart';
import 'package:otzaria/models/books.dart';
import 'package:otzaria/library/models/library.dart';
import 'package:otzaria/tabs/models/pdf_tab.dart';
import 'package:otzaria/tabs/models/text_tab.dart';
import 'package:otzaria/library/view/grid_items.dart';

/// The library root is a [Library] whose parent points at itself.
bool isLibraryRoot(Category c) =>
    c is Library || c.parent == null || identical(c.parent, c);

/// Otzaria Lite library index: walk the category tree and open a book.
class LibraryBrowser extends StatefulWidget {
  const LibraryBrowser({Key? key}) : super(key: key);

  @override
  State<LibraryBrowser> createState() => _LibraryBrowserState();
}

class _LibraryBrowserState extends State<LibraryBrowser>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    context.read<LibraryBloc>().add(LoadLibrary());
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<LibraryBloc, LibraryState>(
      builder: (context, state) {
        if (state.isLoading) {
          return const LibraryMessage(
            busy: true,
            title: 'טוען את הספרייה…',
          );
        }
        if (state.error != null) {
          return LibraryMessage(
            icon: Icons.error_outline_rounded,
            title: 'לא הצלחנו לטעון את הספרייה',
            body: state.error,
            actionLabel: 'נסה שוב',
            onAction: () => context.read<LibraryBloc>().add(LoadLibrary()),
          );
        }
        if (state.library == null || state.currentCategory == null) {
          return LibraryMessage(
            icon: Icons.library_books_outlined,
            title: 'לא נמצאה ספרייה',
            body: 'שים תיקייה בשם "אוצריא" ליד התוכנה ונסה שוב.',
            actionLabel: 'נסה שוב',
            onAction: () => context.read<LibraryBloc>().add(LoadLibrary()),
          );
        }
        final current = state.currentCategory!;
        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: isLibraryRoot(current)
                ? null
                : IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'חזרה לתיקייה הקודמת',
                    onPressed: () =>
                        context.read<LibraryBloc>().add(NavigateUp()),
                  ),
            titleSpacing: isLibraryRoot(current) ? 16 : 0,
            title: LibraryBreadcrumb(
              category: current,
              onOpenCategory: _openCategory,
            ),
          ),
          body: LibraryFolderView(
            key: PageStorageKey(current),
            category: current,
            onOpenCategory: _openCategory,
            onOpenBook: _openBook,
          ),
        );
      },
    );
  }

  void _openBook(Book book) {
    // In Lite the book's own index (table of contents) opens with the book.
    if (book is PdfBook) {
      context.read<TabsBloc>().add(AddTab(PdfBookTab(
            book: book,
            pageNumber: 1,
            openLeftPane: true,
          )));
    } else if (book is TextBook) {
      context.read<TabsBloc>().add(AddTab(TextBookTab(
            book: book,
            index: 0,
            openLeftPane: true,
          )));
    }
    context.read<NavigationBloc>().add(const NavigateToScreen(Screen.reading));
  }

  void _openCategory(Category category) {
    context.read<LibraryBloc>().add(NavigateToCategory(category));
  }
}

/// "ספרייה › תנך › תורה" – every step is tappable.
class LibraryBreadcrumb extends StatelessWidget {
  final Category category;
  final ValueChanged<Category> onOpenCategory;

  const LibraryBreadcrumb({
    super.key,
    required this.category,
    required this.onOpenCategory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chain = <Category>[];
    Category c = category;
    chain.insert(0, c);
    while (!isLibraryRoot(c) && chain.length < 32) {
      c = c.parent!;
      chain.insert(0, c);
    }
    final children = <Widget>[];
    for (var i = 0; i < chain.length; i++) {
      final isLast = i == chain.length - 1;
      final label = i == 0 ? 'ספרייה' : chain[i].title;
      if (i > 0) {
        children.add(Icon(Icons.chevron_right_rounded,
            size: 18, color: theme.colorScheme.onSurfaceVariant));
      }
      children.add(isLast
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                label,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            )
          : TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 40),
                foregroundColor: theme.colorScheme.onSurfaceVariant,
                textStyle: theme.textTheme.titleMedium,
              ),
              onPressed: () => onOpenCategory(chain[i]),
              child: Text(label),
            ));
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      reverse: true, // keep the current folder visible on narrow screens
      child: Row(children: children),
    );
  }
}

/// Contents of one folder: its books and sub-folders. At the top level the
/// folders are shown as one grid; deeper down each sub-folder gets a heading
/// with its contents, so a whole section can be scanned at once.
class LibraryFolderView extends StatelessWidget {
  final Category category;
  final ValueChanged<Category> onOpenCategory;
  final ValueChanged<Book> onOpenBook;

  const LibraryFolderView({
    super.key,
    required this.category,
    required this.onOpenCategory,
    required this.onOpenBook,
  });

  Widget _book(Book b) =>
      BookGridItem(book: b, onBookClickCallback: () => onOpenBook(b));
  Widget _folder(Category c) => CategoryGridItem(
      category: c, onCategoryClickCallback: () => onOpenCategory(c));

  @override
  Widget build(BuildContext context) {
    category.books.sort((a, b) => a.order.compareTo(b.order));
    category.subCategories.sort((a, b) => a.order.compareTo(b.order));
    final isRoot = isLibraryRoot(category);

    if (category.books.isEmpty && category.subCategories.isEmpty) {
      return const LibraryMessage(
        icon: Icons.folder_off_outlined,
        title: 'התיקייה ריקה',
        body: 'אין ספרים או תיקיות בתיקייה זו.',
      );
    }

    final sections = <Widget>[];
    if (isRoot) {
      sections.add(MyGridView(
        items: Future.value([
          ...category.books.map(_book),
          ...category.subCategories.map(_folder),
        ]),
      ));
    } else {
      if (category.books.isNotEmpty) {
        sections.add(MyGridView(
            items: Future.value(category.books.map(_book).toList())));
      }
      for (final sub in category.subCategories) {
        sub.books.sort((a, b) => a.order.compareTo(b.order));
        sub.subCategories.sort((a, b) => a.order.compareTo(b.order));
        sections.add(HeaderItem(category: sub));
        sections.add(MyGridView(
          items: Future.value([
            ...sub.books.map(_book),
            ...sub.subCategories.map(_folder),
          ]),
        ));
      }
    }

    return LayoutBuilder(builder: (context, constraints) {
      final side = constraints.maxWidth < 600 ? 12.0 : 24.0;
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: ListView(
            padding: EdgeInsets.fromLTRB(side, 8, side, 24),
            children: sections,
          ),
        ),
      );
    });
  }
}

/// Centered status message used for loading, error and empty states.
class LibraryMessage extends StatelessWidget {
  final IconData? icon;
  final bool busy;
  final String title;
  final String? body;
  final String? actionLabel;
  final VoidCallback? onAction;

  const LibraryMessage({
    super.key,
    this.icon,
    this.busy = false,
    required this.title,
    this.body,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                const SizedBox(
                    width: 36, height: 36, child: CircularProgressIndicator())
              else if (icon != null)
                Icon(icon, size: 48, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text(title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600)),
              if (body != null && body!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(body!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 20),
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
