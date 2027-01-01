import 'package:flutter/material.dart';

import '../models/client.dart';
import '../services/payments.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// Ιστορικό πληρωμών ενός πελάτη. Επιστρέφει true αν άλλαξε κάτι.
class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key, required this.client});
  final Client client;

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  late Future<List<PaymentMonth>> _future = loadPaymentMonths(widget.client);
  bool _changed = false;
  DateTime? _busy; // μήνας που ενημερώνεται

  Future<void> _reload() async {
    final f = loadPaymentMonths(widget.client);
    setState(() {
      _future = f;
    });
    await f;
  }

  Future<void> _run(PaymentMonth pm, Future<void> Function() action, String done) async {
    setState(() {
      _busy = pm.month;
    });
    try {
      await action();
      _changed = true;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
      await _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) {
        setState(() {
          _busy = null;
        });
      }
    }
  }

  Future<void> _pay(PaymentMonth pm) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      helpText: 'Ημερομηνία πληρωμής',
      initialDate: now,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
    );
    if (date == null) return;
    await _run(pm, () => markPaid(widget.client.id, pm, date),
        '${monthNames[pm.month.month - 1]} ${pm.month.year}: πληρώθηκε');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.client;
    return PopScope(
      canPop: false,
      // Στο «πίσω» επιστρέφουμε αν άλλαξε κάτι, ώστε να ανανεωθεί η σελίδα πελάτη.
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Πληρωμές')),
        body: FutureBuilder<List<PaymentMonth>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done && !snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) return ErrorView(error: snap.error, onRetry: _reload);
            final months = snap.data!;
            final unpaid = months.where((m) => !m.paid).toList();
            final owed = (c.subscription ?? 0) * unpaid.length;

            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(c.fullName, style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
                  const SizedBox(height: 12),
                  _Summary(unpaidCount: unpaid.length, owed: owed, hasSubscription: c.subscription != null),
                  const SizedBox(height: 20),
                  const Text('ΙΣΤΟΡΙΚΟ',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.8, color: AppColors.textMuted)),
                  const SizedBox(height: 10),
                  for (final pm in months)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _MonthCard(
                        pm: pm,
                        amount: c.subscriptionLabel,
                        busy: _busy == pm.month,
                        onPay: () => _pay(pm),
                        onUndo: () => _run(pm, () => markUnpaid(pm),
                            '${monthNames[pm.month.month - 1]} ${pm.month.year}: έγινε απλήρωτος'),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.unpaidCount, required this.owed, required this.hasSubscription});
  final int unpaidCount;
  final num owed;
  final bool hasSubscription;

  @override
  Widget build(BuildContext context) {
    final allPaid = unpaidCount == 0;
    final amount = owed == owed.roundToDouble() ? owed.toInt().toString() : owed.toStringAsFixed(2);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: allPaid ? AppColors.greenSoft : const Color(0xFFFDECEA),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(allPaid ? Icons.check_circle_outline : Icons.error_outline,
              color: allPaid ? AppColors.green : AppColors.danger),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              allPaid
                  ? 'Όλοι οι μήνες είναι πληρωμένοι'
                  : '$unpaidCount ${unpaidCount == 1 ? 'απλήρωτος μήνας' : 'απλήρωτοι μήνες'}'
                      '${hasSubscription ? ' · οφειλή €$amount' : ''}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: allPaid ? AppColors.green : AppColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.pm,
    required this.amount,
    required this.busy,
    required this.onPay,
    required this.onUndo,
  });

  final PaymentMonth pm;
  final String amount;
  final bool busy;
  final VoidCallback onPay;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final title = '${monthNames[pm.month.month - 1]} ${pm.month.year}';
    final status = pm.paid
        ? 'Πληρώθηκε${pm.paymentDate == null ? '' : ' στις ${pm.paymentDate}'}'
        : (pm.isCurrent ? 'Εκκρεμεί' : 'Απλήρωτος');

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: pm.paid ? AppColors.border : const Color(0xFFF1C9C9)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Wrap: σε στενό κινητό το «Τρέχων» πάει από κάτω αντί να μπαίνει κάτω από το κουμπί.
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    if (pm.isCurrent) const Pill('Τρέχων'),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '$status · $amount',
                  style: TextStyle(
                    fontSize: 13,
                    color: pm.paid ? AppColors.textMuted : AppColors.danger,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (busy)
            const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
          else if (pm.paid)
            TextButton(onPressed: onUndo, child: const Text('Αναίρεση'))
          else
            FilledButton(
              onPressed: onPay,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 42),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              child: const Text('Πληρώθηκε'),
            ),
        ],
      ),
    );
  }
}
