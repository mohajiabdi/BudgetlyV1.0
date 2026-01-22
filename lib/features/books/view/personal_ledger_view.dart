import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../models/book_model.dart';

// Ledger layer
import '../ledgers/providers/ledger_provider.dart';
import '../ledgers/models/ledger_entry_model.dart';
import '../ledgers/widgets/add_ledger_entry_sheet.dart';

class PersonalLedgerView extends StatefulWidget {
  final BookModel book;
  const PersonalLedgerView({super.key, required this.book});

  @override
  State<PersonalLedgerView> createState() => _PersonalLedgerViewState();
}

class _PersonalLedgerViewState extends State<PersonalLedgerView> {
  int _selectedYear = DateTime.now().year;
  late String monthKey;
  bool _monthManuallySelected = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    monthKey = _mk(now.year, now.month);
    _selectedYear = now.year;
  }

  static String _mk(int y, int m) => "$y-${m.toString().padLeft(2, '0')}";

  void _goToCurrentMonth() {
    setState(() {
      _monthManuallySelected = false;
      final now = DateTime.now();
      monthKey = _mk(now.year, now.month);
      _selectedYear = now.year;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_monthManuallySelected) {
      final now = DateTime.now();
      final nowKey = _mk(now.year, now.month);
      if (monthKey != nowKey) {
        monthKey = nowKey;
        _selectedYear = now.year;
      }
    }
  }

  void _openAdd({LedgerEntryModel? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => AddLedgerEntrySheet(
        bookId: widget.book.id,
        existing:
            existing, // ✅ you add this param in sheet (small change below)
      ),
    );
  }

  Future<void> _deleteEntry(LedgerEntryModel e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Delete Entry?"),
        content: Text("Delete “${e.title}”? This will update your balance."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await context.read<LedgerProvider>().deleteEntry(
        bookId: widget.book.id,
        entry: e,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Entry deleted ✅")));
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Failed: $err")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
      children: [
        // ✅ Top card (same look as recurring)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 16,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: StreamBuilder<List<LedgerEntryModel>>(
            stream: context.watch<LedgerProvider>().watchEntries(book.id),
            builder: (context, snap) {
              final all = snap.data ?? [];
              final monthItems = all
                  .where((e) => e.monthKey == monthKey)
                  .toList();

              final incomeItems = monthItems
                  .where((e) => e.entryType == "in")
                  .toList();
              final expenseItems = monthItems
                  .where((e) => e.entryType == "out")
                  .toList();

              final incomeTotal = incomeItems.fold<double>(
                0,
                (s, e) => s + e.amount,
              );
              final expenseTotal = expenseItems.fold<double>(
                0,
                (s, e) => s + e.amount,
              );

              final monthIn = monthItems
                  .where((e) => e.entryType == "in")
                  .fold<double>(0, (s, e) => s + e.amount);

              final monthOut = monthItems
                  .where((e) => e.entryType == "out")
                  .fold<double>(0, (s, e) => s + e.amount);

              final monthBalance = monthIn - monthOut;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "PERSNAL LEDGER",
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "BALANCE ($monthKey)", // ✅ show month
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "${book.currency} ${monthBalance.toStringAsFixed(2)}", // ✅ monthly
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => _openAdd(),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: AppColors.gradient,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    "Month",
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    monthKey,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: AppColors.textDark,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ✅ Income/Expense summary (count + total)
                  Row(
                    children: [
                      Expanded(
                        child: _miniStat(
                          title: "INCOME (${incomeItems.length})",
                          value:
                              "${book.currency} ${incomeTotal.toStringAsFixed(0)}",
                          color: const Color(0xFF16A34A),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _miniStat(
                          title: "EXPENSE (${expenseItems.length})",
                          value:
                              "${book.currency} ${expenseTotal.toStringAsFixed(0)}",
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),

        const SizedBox(height: 12),

        // ✅ Year + 12 months (like recurring)
        _YearMonthSelector(
          selected: monthKey,
          year: _selectedYear,
          onToday: _goToCurrentMonth,
          onYearChanged: (y) => setState(() => _selectedYear = y),
          onChanged: (mk) => setState(() {
            _monthManuallySelected = true;
            monthKey = mk;
          }),
        ),

        const SizedBox(height: 14),

        const Text(
          "Entries",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        StreamBuilder<List<LedgerEntryModel>>(
          stream: context.watch<LedgerProvider>().watchEntries(book.id),
          builder: (context, snap) {
            final loading = snap.connectionState == ConnectionState.waiting;
            final all = snap.data ?? [];

            if (loading) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final items = all.where((e) => e.monthKey == monthKey).toList();

            if (items.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  "No entries for this month.",
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            }

            return Column(children: items.map((e) => _entryTile(e)).toList());
          },
        ),
      ],
    );
  }

  Widget _entryTile(LedgerEntryModel e) {
    final isIn = e.entryType == "in";
    final sign = isIn ? "+" : "-";
    final amountText =
        "$sign ${widget.book.currency} ${e.amount.toStringAsFixed(2)}";

    final color = isIn ? const Color(0xFF16A34A) : const Color(0xFFDC2626);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              isIn ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
              color: color,
            ),
          ),
          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.title.isEmpty ? "Entry" : e.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  "${e.category} • ${e.monthKey}",
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (e.note.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    e.note,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(width: 10),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                amountText,
                style: TextStyle(fontWeight: FontWeight.w900, color: color),
              ),
              const SizedBox(height: 6),

              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () => _openAdd(existing: e),
                    borderRadius: BorderRadius.circular(12),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.edit_rounded,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => _deleteEntry(e),
                    borderRadius: BorderRadius.circular(12),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniStat({
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: color,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: color,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}

class _YearMonthSelector extends StatelessWidget {
  final String selected;
  final int year;
  final ValueChanged<int> onYearChanged;
  final ValueChanged<String> onChanged;
  final VoidCallback onToday;

  const _YearMonthSelector({
    required this.selected,
    required this.year,
    required this.onYearChanged,
    required this.onChanged,
    required this.onToday,
  });

  @override
  Widget build(BuildContext context) {
    final months = List.generate(12, (i) {
      final mm = (i + 1).toString().padLeft(2, '0');
      return "$year-$mm";
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(onTap: onToday, child: const Text("Today")),
        Row(
          children: [
            InkWell(
              onTap: () => onYearChanged(year - 1),
              borderRadius: BorderRadius.circular(12),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.chevron_left_rounded),
              ),
            ),
            Expanded(
              child: Center(
                child: Text(
                  "$year",
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
            InkWell(
              onTap: () => onYearChanged(year + 1),
              borderRadius: BorderRadius.circular(12),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.chevron_right_rounded),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: months.map((mk) {
            final active = mk == selected;
            return InkWell(
              onTap: () => onChanged(mk),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: active
                      ? AppColors.purple.withOpacity(0.12)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: active ? AppColors.purple : AppColors.border,
                  ),
                ),
                child: Text(
                  mk.split("-")[1], // MM only
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    color: active ? AppColors.purple : AppColors.textMuted,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
