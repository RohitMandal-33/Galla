import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/providers.dart';
import '../../../core/theme/galla_theme.dart';
import '../../../data/galla_repository.dart';
import '../../../domain/models.dart';
import '../../../shared/widgets/galla_components.dart';

class ReconciliationScreen extends ConsumerStatefulWidget {
  const ReconciliationScreen({super.key});

  @override
  ConsumerState<ReconciliationScreen> createState() =>
      _ReconciliationScreenState();
}

class _ReconciliationScreenState extends ConsumerState<ReconciliationScreen> {
  final _cashController = TextEditingController();
  final _bankController = TextEditingController();
  final _noteController = TextEditingController();
  DailySummary? _todaySummary;
  bool _loading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  @override
  void dispose() {
    _cashController.dispose();
    _bankController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadSummary() async {
    final repo = ref.read(repositoryProvider);
    final branchId = ref.read(selectedBranchIdProvider);
    final summary = await repo.summaryFor(DateTime.now(), branchId: branchId);
    if (mounted) {
      setState(() {
        _todaySummary = summary;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings =
        ref.watch(settingsProvider).valueOrNull ?? const AppSettings();
    final s = S(settings.locale);
    final currency = settings.currency;
    final historyAsync = ref.watch(reconciliationsProvider);

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(s.reconciliation)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final expectedCashMinor = _todaySummary?.cashOnHandMinor ?? 0;
    final cashText = _cashController.text.trim();
    final countedCashMinor = cashText.isNotEmpty
        ? Money.parseToMinor(cashText)
        : null;
    final discrepancyMinor = countedCashMinor != null
        ? countedCashMinor - expectedCashMinor
        : null;

    return Scaffold(
      backgroundColor: GallaColors.canvas,
      appBar: AppBar(
        backgroundColor: GallaColors.canvas,
        title: Text(s.reconciliation),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          GallaSpacing.base,
          GallaSpacing.xs,
          GallaSpacing.base,
          120,
        ),
        children: [
          // ── Intro / Purpose Card ───────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(GallaSpacing.cardPadding),
            decoration: BoxDecoration(
              color: GallaColors.brandSoft,
              borderRadius: BorderRadius.circular(GallaRadius.xl),
              border: Border.all(
                color: GallaColors.brand.withValues(alpha: 0.15),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: GallaColors.brand.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(GallaRadius.md),
                  ),
                  child: Icon(
                    Icons.account_balance_wallet_outlined,
                    color: GallaColors.brand,
                    size: 22,
                  ),
                ),
                const SizedBox(width: GallaSpacing.md),
                Expanded(
                  child: Text(
                    s.reconcileIntro,
                    style: GallaType.bodyStrong.copyWith(
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                      color: GallaColors.brand,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: GallaSpacing.md),

          // ── System Expected Cash ───────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(GallaSpacing.cardPadding),
            decoration: BoxDecoration(
              color: GallaColors.surface,
              borderRadius: BorderRadius.circular(GallaRadius.xl),
              border: Border.all(color: GallaColors.line),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.systemExpected, style: GallaType.caption),
                    const SizedBox(height: 3),
                    Text(
                      Money(expectedCashMinor, currency: currency).format(),
                      style: GallaType.numberXl.copyWith(
                        color: GallaColors.brand,
                      ),
                    ),
                  ],
                ),
                IconButton.filledTonal(
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    _loadSummary();
                  },
                  tooltip: 'Recalculate',
                ),
              ],
            ),
          ),
          const SizedBox(height: GallaSpacing.lg),

          // ── Physical Count Inputs ──────────────────────────────────────
          GallaSectionHeader(
            title: 'Physical Count Verification',
            topPadding: 0,
            bottomPadding: GallaSpacing.sm,
          ),

          TextField(
            controller: _cashController,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: InputDecoration(
              labelText: '${s.countedCash} * ($currency)',
              hintText: 'Enter total cash counted in till',
              prefixIcon: const Icon(Icons.payments_outlined),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: GallaSpacing.md),

          TextField(
            controller: _bankController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: '${s.bankBalance} (Optional) ($currency)',
              hintText: 'Current bank account balance',
              prefixIcon: const Icon(Icons.account_balance_outlined),
            ),
          ),
          const SizedBox(height: GallaSpacing.md),

          // ── Live Discrepancy Breakdown ──────────────────────────────────
          if (discrepancyMinor != null && countedCashMinor != null) ...[
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(GallaSpacing.cardPadding),
              decoration: BoxDecoration(
                color: discrepancyMinor == 0
                    ? GallaColors.moneyInSoft
                    : GallaColors.moneyOutSoft,
                borderRadius: BorderRadius.circular(GallaRadius.xl),
                border: Border.all(
                  color: discrepancyMinor == 0
                      ? GallaColors.moneyIn.withValues(alpha: 0.4)
                      : GallaColors.moneyOut.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(s.discrepancy, style: GallaType.subtitle),
                      Text(
                        discrepancyMinor == 0
                            ? s.noDiscrepancy
                            : (discrepancyMinor > 0
                                  ? '+${Money(discrepancyMinor, currency: currency).format()} (Surplus)'
                                  : '-${Money(discrepancyMinor.abs(), currency: currency).format()} (Shortage)'),
                        style: GallaType.number.copyWith(
                          color: discrepancyMinor == 0
                              ? GallaColors.moneyIn
                              : GallaColors.moneyOut,
                        ),
                      ),
                    ],
                  ),
                  if (discrepancyMinor != 0) ...[
                    const SizedBox(height: GallaSpacing.sm),
                    const Divider(),
                    const SizedBox(height: GallaSpacing.sm),
                    Text(
                      'Common Causes Checklist:',
                      style: GallaType.chipLabel.copyWith(
                        color: GallaColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      discrepancyMinor < 0
                          ? '• Unrecorded cash expense / supplier payment\n• Unrecorded cash withdrawal or change given\n• Calculation / counting error'
                          : '• Unrecorded cash sale or customer payment\n• Cash received from customer credit (udhaar)',
                      style: GallaType.caption.copyWith(height: 1.45),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: GallaSpacing.md),

            TextField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Reconciliation Note (Optional)',
                hintText: 'e.g. End of day till audit by Ramesh',
                prefixIcon: Icon(Icons.edit_note_rounded),
              ),
            ),
            const SizedBox(height: GallaSpacing.base),

            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: GallaColors.brand,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(GallaRadius.button),
                ),
              ),
              onPressed: _submitting
                  ? null
                  : () async {
                      HapticFeedback.mediumImpact();
                      final messenger = ScaffoldMessenger.of(context);

                      // A reconciliation writes a real adjustment entry into
                      // the books — always show exactly what will change
                      // before it happens.
                      if (discrepancyMinor != 0) {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text(s.acceptAdjustment),
                            content: Text(
                              'Counted cash differs from Galla by '
                              '${discrepancyMinor > 0 ? '+' : '−'}'
                              '${Money(discrepancyMinor.abs(), currency: currency).format()}.\n\n'
                              'Saving will ${discrepancyMinor > 0 ? 'add a surplus' : 'record a shortage'} '
                              'entry of ${Money(discrepancyMinor.abs(), currency: currency).format()} '
                              'so your cash balance matches reality.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Review again'),
                              ),
                              FilledButton(
                                style: GallaButtonStyles.dialog,
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Post adjustment'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true || !mounted) return;
                      }

                      setState(() => _submitting = true);
                      final repo = ref.read(repositoryProvider);
                      final branchId = ref.read(selectedBranchIdProvider);
                      final bankText = _bankController.text.trim();
                      final bankMinor = bankText.isNotEmpty
                          ? Money.parseToMinor(bankText)
                          : null;

                      await repo.performReconciliation(
                        countedCashMinor: countedCashMinor,
                        bankBalanceMinor: bankMinor != null && bankMinor >= 0
                            ? bankMinor
                            : null,
                        expectedCashMinor: expectedCashMinor,
                        note: _noteController.text.trim().isEmpty
                            ? null
                            : _noteController.text.trim(),
                        createAdjustmentEntry: discrepancyMinor != 0,
                        branchId: branchId,
                      );

                      if (mounted) {
                        showGallaSnackBar(
                          messenger,
                          discrepancyMinor != 0
                              ? 'Reconciliation completed & adjustment entry created.'
                              : 'Reconciliation completed — books match your till.',
                        );
                        _cashController.clear();
                        _bankController.clear();
                        _noteController.clear();
                        await _loadSummary();
                        setState(() => _submitting = false);
                      }
                    },
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Text(
                      discrepancyMinor == 0
                          ? 'Save Reconciliation Record'
                          : s.acceptAdjustment,
                      style: GallaType.tileTitle,
                    ),
            ),
            const SizedBox(height: GallaSpacing.xl),
          ],

          // ── Past History Section ───────────────────────────────────────
          GallaSectionHeader(
            title: 'Past Reconciliation History',
            topPadding: GallaSpacing.base,
            bottomPadding: GallaSpacing.sm,
          ),

          historyAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('$e'),
            data: (history) {
              if (history.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(GallaSpacing.xl),
                  decoration: BoxDecoration(
                    color: GallaColors.surface,
                    borderRadius: BorderRadius.circular(GallaRadius.card),
                    border: Border.all(color: GallaColors.line),
                  ),
                  child: Center(
                    child: Text(
                      'No previous reconciliations recorded yet.',
                      style: GallaType.body.copyWith(color: GallaColors.muted),
                    ),
                  ),
                );
              }

              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: history.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: GallaSpacing.sm),
                itemBuilder: (context, idx) {
                  final rec = history[idx];
                  final isZero = rec.discrepancyMinor == 0;
                  return Container(
                    padding: const EdgeInsets.all(GallaSpacing.cardPadding),
                    decoration: BoxDecoration(
                      color: GallaColors.surface,
                      borderRadius: BorderRadius.circular(GallaRadius.card),
                      border: Border.all(color: GallaColors.line),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: isZero
                                ? GallaColors.moneyInSoft
                                : GallaColors.moneyOutSoft,
                            borderRadius: BorderRadius.circular(GallaRadius.md),
                          ),
                          child: Icon(
                            isZero
                                ? Icons.check_circle_outline_rounded
                                : Icons.tune_rounded,
                            color: isZero
                                ? GallaColors.moneyIn
                                : GallaColors.moneyOut,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: GallaSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateFormat.yMMMd().add_jm().format(
                                  rec.occurredAt,
                                ),
                                style: GallaType.subtitleSm,
                              ),
                              if (rec.note != null && rec.note!.isNotEmpty)
                                Text(rec.note!, style: GallaType.caption),
                              const SizedBox(height: 2),
                              Text(
                                'Counted: ${Money(rec.countedCashMinor, currency: currency).format()} (Expected: ${Money(rec.expectedCashMinor, currency: currency).format()})',
                                style: GallaType.captionSm,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          isZero
                              ? '0 Diff'
                              : Money(
                                  rec.discrepancyMinor,
                                  currency: currency,
                                ).format(),
                          style: GallaType.numberSm.copyWith(
                            fontSize: 14,
                            color: isZero
                                ? GallaColors.moneyIn
                                : GallaColors.moneyOut,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
