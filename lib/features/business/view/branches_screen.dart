import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/providers.dart';
import '../../../core/theme/galla_theme.dart';
import '../../../data/galla_repository.dart';
import '../../../domain/models.dart';
import '../../../shared/widgets/galla_components.dart';

class BranchesScreen extends ConsumerStatefulWidget {
  const BranchesScreen({super.key});

  @override
  ConsumerState<BranchesScreen> createState() => _BranchesScreenState();
}

class _BranchesScreenState extends ConsumerState<BranchesScreen> {
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _showAddBranchDialog(BuildContext context, S s) {
    _nameController.clear();
    _addressController.clear();
    _phoneController.clear();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.addBranch),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              decoration: InputDecoration(
                labelText: '${s.branchName} *',
                hintText: 'e.g. Branch 2 / Thamel Store',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _addressController,
              decoration: InputDecoration(
                labelText: 'Location / Address',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneController,
              decoration: InputDecoration(
                labelText: 'Contact Phone',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final name = _nameController.text.trim();
              if (name.isEmpty) return;
              await ref
                  .read(repositoryProvider)
                  .createBranch(
                    name,
                    address: _addressController.text.trim().isEmpty
                        ? null
                        : _addressController.text.trim(),
                    phone: _phoneController.text.trim().isEmpty
                        ? null
                        : _phoneController.text.trim(),
                  );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: GallaButtonStyles.dialog,
            child: Text(s.save),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(Branch b, String? activeBranchId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete branch?'),
        content: Text('"${b.name}" will be removed from your branch list.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: GallaButtonStyles.dialogDestructive,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(repositoryProvider).deleteBranch(b.id);
    if (activeBranchId == b.id) {
      ref.read(selectedBranchIdProvider.notifier).state = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings =
        ref.watch(settingsProvider).valueOrNull ?? const AppSettings();
    final s = S(settings.locale);
    final branchesAsync = ref.watch(branchesProvider);
    final activeBranchId = ref.watch(selectedBranchIdProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.branches),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            tooltip: s.addBranch,
            onPressed: () => _showAddBranchDialog(context, s),
          ),
        ],
      ),
      body: branchesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (branches) {
          return ListView(
            padding: const EdgeInsets.all(GallaSpacing.base),
            children: [
              // Info Card
              Container(
                padding: const EdgeInsets.all(GallaSpacing.base),
                decoration: BoxDecoration(
                  color: GallaColors.surface,
                  borderRadius: BorderRadius.circular(GallaRadius.card),
                  border: Border.all(color: GallaColors.line),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.store_mall_directory_outlined,
                      color: GallaColors.brand,
                      size: 28,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Track cash books and inventory separately for multiple store locations, or view all combined.',
                        style: GallaType.body.copyWith(
                          color: GallaColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // "All Branches" Option
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(GallaRadius.card),
                  side: BorderSide(
                    color: activeBranchId == null
                        ? GallaColors.brand
                        : GallaColors.line,
                    width: activeBranchId == null ? 2 : 1,
                  ),
                ),
                tileColor: GallaColors.surface,
                leading: Icon(
                  Icons.apps_rounded,
                  color: GallaColors.brand,
                ),
                title: Text(s.allBranches, style: GallaType.tileTitle),
                subtitle: Text(
                  'Combined view across all locations',
                  style: GallaType.caption,
                ),
                trailing: activeBranchId == null
                    ? Icon(Icons.check_circle, color: GallaColors.brand)
                    : null,
                onTap: () {
                  ref.read(selectedBranchIdProvider.notifier).state = null;
                  ref.read(repositoryProvider).loadSettings().then((set) {
                    ref
                        .read(repositoryProvider)
                        .saveSettings(set.copyWith(activeBranchId: null));
                  });
                },
              ),
              const SizedBox(height: 12),

              Text(
                'Your Branches (${branches.length})',
                style: GallaType.tileTitle,
              ),
              const SizedBox(height: 8),

              if (branches.isEmpty)
                GallaEmptyState(
                  icon: Icons.storefront_outlined,
                  headline: 'No branches yet',
                  body: 'No additional branches added yet.',
                  actionLabel: s.addBranch,
                  onAction: () => _showAddBranchDialog(context, s),
                ),

              ...branches.map((b) {
                final isSelected = activeBranchId == b.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: GallaSpacing.sm),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(GallaRadius.card),
                      side: BorderSide(
                        color: isSelected
                            ? GallaColors.brand
                            : GallaColors.line,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    tileColor: GallaColors.surface,
                    leading: Icon(
                      Icons.storefront_outlined,
                      color: GallaColors.brand,
                    ),
                    title: Text(b.name, style: GallaType.tileTitle),
                    subtitle: b.address != null
                        ? Text(b.address!, style: GallaType.caption)
                        : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSelected)
                          Icon(
                            Icons.check_circle,
                            color: GallaColors.brand,
                          ),
                        IconButton(
                          tooltip: 'Delete',
                          icon: Icon(
                            Icons.delete_outline,
                            color: GallaColors.moneyOut,
                          ),
                          onPressed: () => _confirmDelete(b, activeBranchId),
                        ),
                      ],
                    ),
                    onTap: () {
                      ref.read(selectedBranchIdProvider.notifier).state = b.id;
                      ref.read(repositoryProvider).loadSettings().then((set) {
                        ref
                            .read(repositoryProvider)
                            .saveSettings(set.copyWith(activeBranchId: b.id));
                      });
                    },
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
