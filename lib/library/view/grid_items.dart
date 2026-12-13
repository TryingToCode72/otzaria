import 'package:flutter/material.dart';
import 'package:otzaria/library/models/library.dart';
import 'package:otzaria/models/books.dart';

/// Section heading for a sub-folder inside the current folder.
class HeaderItem extends StatelessWidget {
  final Category category;

  const HeaderItem({Key? key, required this.category}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(4, 24, 4, 10),
        child: Row(
          children: [
            Icon(Icons.folder_open_rounded,
                size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                category.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Divider(color: theme.colorScheme.outlineVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared tile layout for folders and books: icon, title, optional subtitle.
class _LibraryTile extends StatelessWidget {
  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final String? tooltip;
  final VoidCallback onTap;
  final bool isFolder;

  const _LibraryTile({
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.title,
    required this.onTap,
    required this.isFolder,
    this.subtitle,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget tile = Card(
      child: InkWell(
        onTap: onTap,
        mouseCursor: SystemMouseCursors.click,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (isFolder)
                InwardChevron(color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
    if (tooltip != null && tooltip!.isNotEmpty) {
      tile = Tooltip(message: tooltip!, child: tile);
    }
    return Semantics(
      button: true,
      label: isFolder ? 'תיקייה $title' : 'ספר $title',
      excludeSemantics: true,
      child: tile,
    );
  }
}

String _countLabel(int n, String one, String many) =>
    n == 1 ? one : '$n $many';

class CategoryGridItem extends StatelessWidget {
  final Category category;
  final VoidCallback onCategoryClickCallback;

  const CategoryGridItem({
    Key? key,
    required this.category,
    required this.onCategoryClickCallback,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final books = category.books.length;
    final folders = category.subCategories.length;
    final parts = <String>[
      if (folders > 0) _countLabel(folders, 'תיקייה אחת', 'תיקיות'),
      if (books > 0) _countLabel(books, 'ספר אחד', 'ספרים'),
    ];
    return _LibraryTile(
      icon: Icons.folder_rounded,
      iconBackground: scheme.secondaryContainer,
      iconColor: scheme.onSecondaryContainer,
      title: category.title,
      subtitle: parts.join(' · '),
      tooltip: category.shortDescription,
      onTap: onCategoryClickCallback,
      isFolder: true,
    );
  }
}

class BookGridItem extends StatelessWidget {
  final bool showTopics;
  final Book book;
  final VoidCallback onBookClickCallback;

  const BookGridItem({
    Key? key,
    required this.book,
    required this.onBookClickCallback,
    this.showTopics = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final author = book.author ?? '';
    final subtitle = showTopics
        ? book.topics
        : [author, book.pubDate ?? ''].where((s) => s.isNotEmpty).join(' · ');
    return _LibraryTile(
      icon: book is PdfBook
          ? Icons.picture_as_pdf_rounded
          : Icons.menu_book_rounded,
      iconBackground: scheme.primaryContainer,
      iconColor: scheme.onPrimaryContainer,
      title: book.title,
      subtitle: subtitle,
      tooltip: book.heShortDesc,
      onTap: onBookClickCallback,
      isFolder: false,
    );
  }
}

/// Responsive grid of library tiles. Tiles are at most ~300px wide and grow
/// in height with the system text size so titles are never clipped.
class MyGridView extends StatelessWidget {
  final Future<List<Widget>> items;

  const MyGridView({Key? key, required this.items}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return FutureBuilder<List<Widget>>(
      future: items,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return GridView.builder(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 300,
            mainAxisExtent: 76 * textScale.clamp(1.0, 2.0),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: snapshot.data!.length,
          itemBuilder: (context, index) => snapshot.data![index],
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
        );
      },
    );
  }
}

/// "Go into" arrow for a right-to-left UI: always points left (‹), whatever
/// the icon font does with mirroring.
class InwardChevron extends StatelessWidget {
  final Color? color;
  final double size;

  const InwardChevron({super.key, this.color, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Icon(Icons.chevron_left_rounded, color: color, size: size),
      ),
    );
  }
}
