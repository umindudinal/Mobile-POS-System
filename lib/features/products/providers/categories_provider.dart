import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';

final categoriesListProvider = StreamProvider<List<Category>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.categories)
        ..orderBy([(t) => drift.OrderingTerm(expression: t.name)]))
      .watch();
});

class CategoryActions {
  static const _uuid = Uuid();

  /// Creates a new category (or returns an existing one matching [name]
  /// case-insensitively) and returns its ID.
  static Future<Category> createOrGet(AppDatabase db, String rawName) async {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }

    final existing = await db.select(db.categories).get();
    for (final c in existing) {
      if (c.name.trim().toLowerCase() == trimmed.toLowerCase()) {
        return c;
      }
    }

    final id = _uuid.v4();
    final now = DateTime.now();
    await db.into(db.categories).insert(
          CategoriesCompanion(
            id: drift.Value(id),
            name: drift.Value(trimmed),
            createdAt: drift.Value(now),
            isSynced: const drift.Value(false),
          ),
        );

    return Category(
      id: id,
      name: trimmed,
      createdAt: now,
      isSynced: false,
    );
  }

  /// Safely deletes a category by first detaching any linked products inside a
  /// transaction (so SQLite FK constraints stay intact).
  static Future<void> deleteCategory(AppDatabase db, String categoryId) async {
    await db.transaction(() async {
      await (db.update(db.products)
            ..where((t) => t.categoryId.equals(categoryId)))
          .write(
        ProductsCompanion(
          categoryId: const drift.Value(null),
          updatedAt: drift.Value(DateTime.now()),
          isSynced: const drift.Value(false),
        ),
      );
      await (db.delete(db.categories)..where((t) => t.id.equals(categoryId)))
          .go();
    });
  }

  /// Opens a quick dialog to create a new category and returns the created
  /// [Category] (or `null` if canceled).
  static Future<Category?> showAddCategoryDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final s = ref.read(appStringsProvider);
    final ctrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final name = await showDialog<String>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.category_outlined, color: AppTheme.primaryGreen),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.t('New Category', 'නව වර්ගයක් (Category)'),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: ctrl,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: s.t('Category Name', 'Category නම'),
                      hintText: s.t(
                        'e.g., Spices, Rice & Grains, Drinks',
                        'උදා: කුළුබඩු (Spices), සහල්, බීම',
                      ),
                      prefixIcon: const Icon(Icons.label_outline_rounded),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? s.t('Enter a category name', 'Category නම ඇතුළත් කරන්න')
                        : null,
                    onFieldSubmitted: (_) {
                      if (formKey.currentState!.validate()) {
                        Navigator.pop(dialogCtx, ctrl.text.trim());
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    s.t('Quick suggestions:', 'ඉක්මන් යෝජනා:'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: (s.isSi
                            ? const [
                                'කුළුබඩු (Spices)',
                                'සහල් & ධාන්‍ය',
                                'බීම & කිරි',
                                'බේකරි & බිස්කට්',
                                'ගෘහ භාණ්ඩ',
                              ]
                            : const [
                                'Spices',
                                'Rice & Grains',
                                'Drinks & Dairy',
                                'Bakery & Snacks',
                                'Household',
                              ])
                        .map((item) {
                      return ActionChip(
                        label: Text(item, style: const TextStyle(fontSize: 11.5)),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          ctrl.text = item;
                          ctrl.selection = TextSelection.fromPosition(
                            TextPosition(offset: item.length),
                          );
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogCtx, ctrl.text.trim());
                }
              },
              child: Text(s.add),
            ),
          ],
        );
      },
    );

    ctrl.dispose();
    if (name == null || name.isEmpty) return null;

    final db = ref.read(appDatabaseProvider);
    final created = await createOrGet(db, name);
    ref.invalidate(syncStatusProvider);
    return created;
  }
}
