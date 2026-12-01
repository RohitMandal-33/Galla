import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/providers.dart';
import '../../../core/theme/galla_theme.dart';
import '../../../data/galla_repository.dart';
import '../../../domain/models.dart';
import '../../../shared/widgets/galla_components.dart';
import 'invoice_pdf_generator.dart';

class InvoiceDetailScreen extends ConsumerStatefulWidget {
  const InvoiceDetailScreen({super.key, required this.invoiceId});
  final String invoiceId;

  @override
  ConsumerState<InvoiceDetailScreen> createState() =>
      _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends ConsumerState<InvoiceDetailScreen> {
  InvoiceWithItems? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = ref.read(repositoryProvider);
    final res = await repo.getInvoiceWithItems(widget.invoiceId);
    if (mounted) {
      setState(() {
        _data = res;
        _loading = false;
      });
    }
  }

  Future<void> _recordPaymentDialog(
    BuildContext context,
    Invoice inv,
    String currency,
    S s,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PaymentSheet(invoice: inv, currency: currency, s: s),
    );
    if (saved == true) await _load();
  }

  Future<void> _cancelInvoice(Invoice inv, S s) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.cancelInvoiceAction),
        content: const Text(
          'The invoice will be marked cancelled and its amount removed from '
          'your udhaar. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: GallaButtonStyles.dialogDestructive,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.cancelInvoiceAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final ok = await ref.read(repositoryProvider).cancelInvoice(inv.id);
    if (!ok) {
      showGallaSnackBar(
        messenger,
        'Only invoices without payments can be cancelled',
      );
      return;
    }
    await _load();
    showGallaSnackBar(messenger, s.invoiceCancelled);
    router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final settings =
        ref.watch(settingsProvider).valueOrNull ?? const AppSettings();
    final s = S(settings.locale);
    final currency = settings.currency;

    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_data == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Invoice not found')),
      );
    }

    final inv = _data!.invoice;
    final items = _data!.items;
    final isPaid = inv.status == InvoiceStatus.paid;
    final isCancelled = inv.status == InvoiceStatus.cancelled;
    // A cancelled invoice is void: nothing is due and no payment can be taken.
    final isOpen = !isPaid && !isCancelled;

    return Scaffold(
      appBar: AppBar(
        title: Text(inv.invoiceNumber),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: s.sharePdf,
            onPressed: () => InvoicePdfGenerator.shareInvoice(
              invoiceWithItems: _data!,
              businessName: settings.businessName,
              currency: currency,
            ),
          ),
          if (isOpen)
            IconButton(
              icon: const Icon(Icons.block_rounded, size: 20),
              tooltip: s.cancelInvoiceAction,
              onPressed: () => _cancelInvoice(inv, s),
            )
          else
            IconButton(
              icon: Icon(Icons.delete_outline, color: GallaColors.moneyOut),
              tooltip: 'Delete',
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                final router = GoRouter.of(context);
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete Invoice?'),
                    content: Text(
                      inv.status == InvoiceStatus.cancelled
                          ? 'The cancelled invoice and its entry will be removed.'
                          : 'Only unpaid invoices can be deleted. Its stock deduction will be restored.',
                    ),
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
                if (confirm != true || !mounted) return;
                final ok = await ref
                    .read(repositoryProvider)
                    .deleteInvoice(inv.id);
                if (!ok) {
                  showGallaSnackBar(
                    messenger,
                    'Invoices with payments cannot be deleted — cancel the invoice instead',
                  );
                  return;
                }
                router.pop();
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.all(GallaSpacing.base),
            decoration: _cardDecoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      inv.invoiceNumber,
                      style: GallaType.numberLg.copyWith(
                        color: GallaColors.brand,
                      ),
                    ),
                    GallaInvoiceStatusBadge(status: inv.status, s: s),
                  ],
                ),
                const SizedBox(height: 12),
                Text(inv.partyName ?? 'Customer', style: GallaType.cardTitle),
                const SizedBox(height: 4),
                Text(
                  'Issued: ${DateFormat.yMMMd().format(inv.issueDate)}',
                  style: GallaType.caption,
                ),
                if (inv.dueDate != null)
                  Text(
                    'Due: ${DateFormat.yMMMd().format(inv.dueDate!)}',
                    style: GallaType.label.copyWith(
                      color: GallaColors.moneyOut,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Line Items
          Text(s.lineItems, style: GallaType.cardTitle),
          const SizedBox(height: 8),

          Container(
            decoration: _cardDecoration,
            child: Column(
              children: [
                ...items.asMap().entries.map((e) {
                  final idx = e.key;
                  final item = e.value;
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.description,
                                    style: GallaType.bodyStrong.copyWith(
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    '${item.quantity == item.quantity.toInt() ? item.quantity.toInt() : item.quantity} × ${Money(item.unitPriceMinor, currency: currency).format()}',
                                    style: GallaType.caption,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              Money(
                                item.totalMinor,
                                currency: currency,
                              ).format(),
                              style: GallaType.subtitle,
                            ),
                          ],
                        ),
                      ),
                      if (idx < items.length - 1) const Divider(height: 1),
                    ],
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Financial Breakdown
          Container(
            padding: const EdgeInsets.all(GallaSpacing.base),
            decoration: _cardDecoration,
            child: Column(
              children: [
                _row(
                  s.subtotal,
                  Money(inv.subtotalMinor, currency: currency).format(),
                ),
                if (inv.taxRatePct > 0)
                  _row(
                    '${s.tax} (${inv.taxRatePct}%)',
                    Money(inv.taxMinor, currency: currency).format(),
                  ),
                const Divider(),
                _row(
                  s.total,
                  Money(inv.totalMinor, currency: currency).format(),
                  isBold: true,
                ),
                _row(
                  s.paid,
                  Money(inv.paidAmountMinor, currency: currency).format(),
                  color: GallaColors.moneyIn,
                ),
                if (isOpen)
                  _row(
                    s.due,
                    Money(inv.dueAmountMinor, currency: currency).format(),
                    isBold: true,
                    color: GallaColors.moneyOut,
                  ),
              ],
            ),
          ),

          if (inv.notes != null && inv.notes!.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(GallaSpacing.base),
              decoration: _cardDecoration,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Notes',
                    style: GallaType.chipLabel.copyWith(
                      color: GallaColors.muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    inv.notes!,
                    style: GallaType.body.copyWith(fontSize: 14),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        decoration: BoxDecoration(
          color: GallaColors.surface,
          border: Border(top: BorderSide(color: GallaColors.line)),
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => InvoicePdfGenerator.shareInvoice(
                  invoiceWithItems: _data!,
                  businessName: settings.businessName,
                  currency: currency,
                ),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(s.sharePdf),
                // Match the filled button's themed height beside it.
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  padding: _barButtonPadding,
                ),
              ),
            ),
            if (isOpen) ...[
              const SizedBox(width: GallaSpacing.md),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () =>
                      _recordPaymentDialog(context, inv, currency, s),
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(s.recordPayment),
                  // Two buttons share the bar; default icon-button padding
                  // would wrap the label onto two lines.
                  style: FilledButton.styleFrom(padding: _barButtonPadding),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static const _barButtonPadding = EdgeInsets.symmetric(
    horizontal: GallaSpacing.md,
  );

  BoxDecoration get _cardDecoration => BoxDecoration(
    color: GallaColors.surface,
    borderRadius: BorderRadius.circular(GallaRadius.card),
    border: Border.all(color: GallaColors.line),
  );

  Widget _row(String label, String value, {bool isBold = false, Color? color}) {
    final style = isBold
        ? GallaType.subtitle
        : GallaType.body.copyWith(fontSize: 14);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: GallaSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(value, style: style.copyWith(color: color ?? GallaColors.ink)),
        ],
      ),
    );
  }
}

// ── Payment sheet ──────────────────────────────────────────────────────────────
/// Payment entry with a hard cap at the amount due — the ledger must never
/// record more cash than is owed.

class _PaymentSheet extends ConsumerStatefulWidget {
  const _PaymentSheet({
    required this.invoice,
    required this.currency,
    required this.s,
  });

  final Invoice invoice;
  final String currency;
  final S s;

  @override
  ConsumerState<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<_PaymentSheet> {
  late final TextEditingController _amountCtrl;
  final _noteCtrl = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // Prefill the exact due amount (whole rupees; paisa shown in the label).
    _amountCtrl = TextEditingController(
      text: (widget.invoice.dueAmountMinor / 100).toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final valMinor = Money.parseToMinor(_amountCtrl.text);
    setState(() {
      if (valMinor <= 0) {
        _error = 'Enter an amount greater than zero';
        return;
      }
      if (valMinor > widget.invoice.dueAmountMinor) {
        _error =
            'More than the amount due (${Money(widget.invoice.dueAmountMinor, currency: widget.currency).format()})';
        return;
      }
      _error = null;
    });
    if (_error != null) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(repositoryProvider)
          .recordInvoicePayment(
            widget.invoice.id,
            valMinor,
            note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showGallaSnackBar(
        ScaffoldMessenger.of(context),
        widget.s.saveFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final inv = widget.invoice;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(
          color: GallaColors.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(GallaRadius.bottomSheet),
          ),
        ),
        padding: const EdgeInsets.all(GallaSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.s.recordInvoicePayment, style: GallaType.numberMd),
            const SizedBox(height: GallaSpacing.xs),
            Text(
              'Due: ${Money(inv.dueAmountMinor, currency: widget.currency).format()}',
              style: GallaType.body.copyWith(color: GallaColors.muted),
            ),
            const SizedBox(height: GallaSpacing.base),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              autofocus: true,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                labelText: '${widget.s.amount} (${widget.currency})',
                errorText: _error,
              ),
            ),
            const SizedBox(height: GallaSpacing.md),
            TextField(
              controller: _noteCtrl,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: widget.s.noteHint,
                hintText: 'Cash / Bank Transfer / Digital Pay',
              ),
            ),
            const SizedBox(height: GallaSpacing.base),
            FilledButton.icon(
              style: GallaButtonStyles.semantic(GallaColors.moneyIn),
              onPressed: _saving ? null : () => _submit(),
              icon: _saving
                  ? SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        color: GallaColors.onSemantic,
                      ),
                    )
                  : const Icon(Icons.payments_outlined, size: 18),
              label: Text(widget.s.save),
            ),
          ],
        ),
      ),
    );
  }
}
