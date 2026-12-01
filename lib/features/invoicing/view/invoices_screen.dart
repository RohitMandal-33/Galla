import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/providers.dart';
import '../../../core/theme/galla_theme.dart';
import '../../../shared/widgets/galla_components.dart';
import '../../../domain/models.dart';
import '../viewmodel/invoices_viewmodel.dart';

class InvoicesScreen extends ConsumerWidget {
  const InvoicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(settingsProvider).valueOrNull ?? const AppSettings();
    final s = S(settings.locale);
    final invAsync = ref.watch(invoicesViewModelProvider);
    final vm = ref.read(invoicesViewModelProvider.notifier);
    final currency = settings.currency;

    return Scaffold(
      backgroundColor: GallaColors.canvas,
      appBar: AppBar(
        backgroundColor: GallaColors.canvas,
        title: Text(s.invoices),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            tooltip: 'Create Invoice',
            onPressed: () => context.push('/invoices/create'),
          ),
        ],
      ),
      body: invAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (state) {
          final invoices = state.filtered;

          return Column(
            children: [
              // ── Filter Chips: All | Unpaid | Partial | Overdue | Paid ────
              // Loose height (not a fixed-height ListView) so chips keep their
              // natural pill shape, matching the Khata filter row.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: GallaSpacing.base,
                  vertical: GallaSpacing.sm,
                ),
                child: Row(
                  children: [
                    GallaFilterChip(
                      label: 'All',
                      selected: state.filter == InvoiceFilter.all,
                      onTap: () => vm.setFilter(InvoiceFilter.all),
                    ),
                    const SizedBox(width: 8),
                    GallaFilterChip(
                      label: s.unpaid,
                      selected: state.filter == InvoiceFilter.unpaid,
                      onTap: () => vm.setFilter(InvoiceFilter.unpaid),
                    ),
                    const SizedBox(width: 8),
                    GallaFilterChip(
                      label: s.partiallyPaid,
                      selected: state.filter == InvoiceFilter.partiallyPaid,
                      onTap: () => vm.setFilter(InvoiceFilter.partiallyPaid),
                    ),
                    const SizedBox(width: 8),
                    GallaFilterChip(
                      label: s.overdue,
                      selected: state.filter == InvoiceFilter.overdue,
                      onTap: () => vm.setFilter(InvoiceFilter.overdue),
                    ),
                    const SizedBox(width: 8),
                    GallaFilterChip(
                      label: s.paid,
                      selected: state.filter == InvoiceFilter.paid,
                      onTap: () => vm.setFilter(InvoiceFilter.paid),
                    ),
                  ],
                ),
              ),

              // ── Invoice List ──────────────────────────────────────────────
              Expanded(
                child: invoices.isEmpty
                    ? GallaEmptyState(
                        icon: Icons.receipt_long_outlined,
                        imageUrl:
                            'https://images.unsplash.com/photo-1554415707-9e4466b88730?auto=format&fit=crop&w=200&q=80',
                        headline: 'No invoices found',
                        body:
                            'Create your first invoice to start billing customers.',
                        actionLabel: 'Create First Invoice',
                        onAction: () => context.push('/invoices/create'),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                        itemCount: invoices.length,
                        itemBuilder: (context, index) {
                          final inv = invoices[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _InvoiceCard(
                              invoice: inv,
                              currency: currency,
                              s: s,
                              onTap: () => context.push('/invoices/${inv.id}'),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InvoiceCard extends StatelessWidget {
  const _InvoiceCard({
    required this.invoice,
    required this.currency,
    required this.s,
    required this.onTap,
  });

  final Invoice invoice;
  final String currency;
  final S s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: GallaColors.surface,
        borderRadius: BorderRadius.circular(GallaRadius.card),
        border: Border.all(color: GallaColors.line),
      ),
      // ListTile paints ink on the nearest Material — without this the
      // decorated background would swallow it.
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          onTap: onTap,
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(invoice.invoiceNumber, style: GallaType.numberSm),
              Text(
                Money(invoice.totalMinor, currency: currency).format(),
                style: GallaType.numberSm,
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invoice.partyName ?? 'Walk-in Customer',
                      style: GallaType.body.copyWith(color: GallaColors.muted),
                    ),
                    Text(
                      DateFormat.yMMMd().format(invoice.issueDate),
                      style: GallaType.captionSm,
                    ),
                  ],
                ),
                GallaInvoiceStatusBadge(status: invoice.status, s: s),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
