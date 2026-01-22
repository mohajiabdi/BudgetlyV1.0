import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../providers/ledger_provider.dart';
import '../models/ledger_entry_model.dart';

class AddLedgerEntrySheet extends StatefulWidget {
  final String bookId;
  final LedgerEntryModel? existing;

  // ✅ NEW labels
  final String inLabel; // entryType == "in"
  final String outLabel; // entryType == "out"

  const AddLedgerEntrySheet({
    super.key,
    required this.bookId,
    this.existing,
    this.inLabel = "INCOME",
    this.outLabel = "EXPENSE",
  });

  @override
  State<AddLedgerEntrySheet> createState() => _AddLedgerEntrySheetState();
}

class _AddLedgerEntrySheetState extends State<AddLedgerEntrySheet> {
  final titleCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  final categoryCtrl = TextEditingController(text: "General");
  final amountCtrl = TextEditingController();

  String entryType = "in"; // in/out
  DateTime entryDate = DateTime.now();

  String? titleErr;
  String? amountErr;
  bool saving = false;

  bool get isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();

    // ✅ Prefill if editing
    final e = widget.existing;
    if (e != null) {
      titleCtrl.text = e.title;
      noteCtrl.text = e.note;
      categoryCtrl.text = e.category.isEmpty ? "General" : e.category;
      amountCtrl.text = e.amount.toStringAsFixed(0); // or toStringAsFixed(2)
      entryType = e.entryType;

      // if your model has entryDate as DateTime, use it:
      // entryDate = e.entryDate;
      //
      // If your LedgerEntryModel stores timestamp/string, adapt here.
      // For now we keep today unless your model provides a date.
      // (You can paste LedgerEntryModel and I’ll wire it exactly.)
    }
  }

  @override
  void dispose() {
    titleCtrl.dispose();
    noteCtrl.dispose();
    categoryCtrl.dispose();
    amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
      initialDate: entryDate,
    );
    if (picked != null) setState(() => entryDate = picked);
  }

  double? _parseAmount(String s) {
    final v = s.trim();
    if (v.isEmpty) return null;

    // allow 10 or 10.50
    final ok = RegExp(r"^\d+(\.\d{0,2})?$").hasMatch(v);
    if (!ok) return null;

    final n = double.tryParse(v);
    if (n == null || n.isNaN || n.isInfinite) return null;
    if (n <= 0) return null;
    return n;
  }

  Future<void> _submit() async {
    final title = titleCtrl.text.trim();
    final amountParsed = _parseAmount(amountCtrl.text);

    setState(() {
      titleErr = title.isEmpty ? "Required" : null;
      amountErr = amountParsed == null ? "Enter valid amount" : null;
    });
    if (titleErr != null || amountErr != null) return;

    final amount = amountParsed!;
    final category = categoryCtrl.text.trim().isEmpty
        ? "General"
        : categoryCtrl.text.trim();

    setState(() => saving = true);

    try {
      final provider = context.read<LedgerProvider>();

      if (!isEdit) {
        await provider.addEntry(
          bookId: widget.bookId,
          title: title,
          note: noteCtrl.text.trim(),
          category: category,
          entryType: entryType,
          amount: amount,
          entryDate: entryDate,
        );
      } else {
        // ✅ EDIT MODE: update existing entry
        final e = widget.existing!;
        await provider.updateEntry(
          bookId: widget.bookId,
          entryId: e.id, // ✅ make sure your model has id
          title: title,
          note: noteCtrl.text.trim(),
          category: category,
          entryType: entryType,
          amount: amount,
          entryDate: entryDate,
        );
      }

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isEdit ? "Entry updated ✅" : "Entry added ✅")),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Failed: $e")));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isEdit ? "Edit Ledger Entry" : "Add Ledger Entry",
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // IN/OUT
          Row(
            children: [
              Expanded(child: _typeChip(widget.inLabel, "in")),
              const SizedBox(width: 10),
              Expanded(child: _typeChip(widget.outLabel, "out")),
            ],
          ),

          const SizedBox(height: 12),

          TextField(
            controller: titleCtrl,
            decoration: InputDecoration(
              labelText: "Title",
              errorText: titleErr,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.purple, width: 1.4),
              ),
            ),
          ),

          const SizedBox(height: 10),

          TextField(
            controller: noteCtrl,
            decoration: InputDecoration(
              labelText: "Note (optional)",
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.purple, width: 1.4),
              ),
            ),
          ),

          const SizedBox(height: 10),

          TextField(
            controller: categoryCtrl,
            decoration: InputDecoration(
              labelText: "Category",
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.purple, width: 1.4),
              ),
            ),
          ),

          const SizedBox(height: 10),

          TextField(
            controller: amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: "Amount",
              errorText: amountErr,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.purple, width: 1.4),
              ),
            ),
          ),

          const SizedBox(height: 12),

          InkWell(
            onTap: _pickDate,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.event_rounded, color: AppColors.textMuted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      "${entryDate.year}-${entryDate.month.toString().padLeft(2, '0')}-${entryDate.day.toString().padLeft(2, '0')}",
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,
            height: 54,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: AppColors.gradient,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: saving ? null : _submit,
                  child: Center(
                    child: saving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.6,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            isEdit ? "Save Changes" : "Add Entry",
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _typeChip(String label, String value) {
    final selected = entryType == value;
    return InkWell(
      onTap: () => setState(() => entryType = value),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.purple.withOpacity(0.10) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.purple : AppColors.border,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: selected ? AppColors.purple : AppColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
