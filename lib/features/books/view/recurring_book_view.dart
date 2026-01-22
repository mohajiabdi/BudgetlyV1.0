// recurring_book_view.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../models/book_model.dart';

class RecurringBookView extends StatefulWidget {
  final BookModel book;
  const RecurringBookView({super.key, required this.book});

  @override
  State<RecurringBookView> createState() => _RecurringBookViewState();
}

class _RecurringBookViewState extends State<RecurringBookView> {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  int _selectedYear = DateTime.now().year;
  late final String _currentMonthKey;
  bool _monthManuallySelected = false;

  late String monthKey;
  bool _showTotalIncome = false;

  String get _uid {
    final u = _auth.currentUser;
    if (u == null) throw Exception("User not logged in");
    return u.uid;
  }

  void _goToCurrentMonth() {
    setState(() {
      _monthManuallySelected = false;
      final now = DateTime.now();
      monthKey = _mk(now.year, now.month);
      _selectedYear = now.year;
    });
  }

  CollectionReference<Map<String, dynamic>> get _booksCol =>
      _db.collection("users").doc(_uid).collection("books");

  CollectionReference<Map<String, dynamic>> _membersCol(String bookId) =>
      _booksCol.doc(bookId).collection("members");

  CollectionReference<Map<String, dynamic>> _paymentsCol(String bookId) =>
      _booksCol.doc(bookId).collection("payments");

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    monthKey = _mk(now.year, now.month);
    _currentMonthKey = monthKey;
    _selectedYear = now.year;
  }

  // ====== Helpers ======
  static String _mk(int y, int m) => "$y-${m.toString().padLeft(2, '0')}";

  static DateTime _mkToDate(String mk) {
    final parts = mk.split("-");
    final y = int.tryParse(parts[0]) ?? 2000;
    final m = int.tryParse(parts.length > 1 ? parts[1] : "1") ?? 1;
    return DateTime(y, m, 1);
  }

  static String _addMonths(String mk, int add) {
    final d = _mkToDate(mk);
    final nd = DateTime(d.year, d.month + add, 1);
    return _mk(nd.year, nd.month);
  }

  static bool _isBeforeMonth(String a, String b) {
    final da = _mkToDate(a);
    final db = _mkToDate(b);
    return da.isBefore(db);
  }

  double get _defaultDue {
    final rec = widget.book.recurrence ?? {};
    final v = rec["defaultAmount"];
    if (v is num) return v.toDouble();
    return 0.0;
  }

  // ====== Streams ======
  Stream<List<_Member>> _watchActiveMembers() {
    // We do NOT rely on where("isActive"==true) because older docs may miss the field.
    // Missing isActive => treat as active.
    return _membersCol(widget.book.id).snapshots().map((s) {
      final list = s.docs.map((d) => _Member.fromDoc(d)).toList();
      final active = list.where((m) => m.isActive != false).toList();
      active.sort((a, b) {
        final at = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final bt = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return at.compareTo(bt);
      });
      return active;
    });
  }

  Stream<List<_Member>> _watchRemovedMembers() {
    return _membersCol(widget.book.id).snapshots().map((s) {
      final list = s.docs.map((d) => _Member.fromDoc(d)).toList();
      final removed = list.where((m) => m.isActive == false).toList();

      removed.sort((a, b) {
        final at = a.removedAt?.millisecondsSinceEpoch ?? 0;
        final bt = b.removedAt?.millisecondsSinceEpoch ?? 0;
        return bt.compareTo(at); // newest first
      });

      return removed;
    });
  }

  Stream<Map<String, _Payment>> _watchPaymentsForMonth() {
    return _paymentsCol(
      widget.book.id,
    ).where("monthKey", isEqualTo: monthKey).snapshots().map((s) {
      final map = <String, _Payment>{};
      for (final d in s.docs) {
        final p = _Payment.fromDoc(d);
        map[p.memberId] = p;
      }
      return map;
    });
  }

  Stream<double> _watchMonthIncome() {
    // Sum what was actually paid (amount), regardless of status (UNPAID is always 0 by our rules)
    return _paymentsCol(
      widget.book.id,
    ).where("monthKey", isEqualTo: monthKey).snapshots().map((s) {
      double sum = 0;
      for (final d in s.docs) {
        final data = d.data();
        final v = data["amount"];
        if (v is num) sum += v.toDouble();
      }
      return sum;
    });
  }

  Stream<double> _watchTotalIncome() {
    return _paymentsCol(widget.book.id).snapshots().map((s) {
      double sum = 0;
      for (final d in s.docs) {
        final data = d.data();
        final v = data["amount"];
        if (v is num) sum += v.toDouble();
      }
      return sum;
    });
  }

  Future<_Payment?> _getPaymentForMemberMonth(
    String memberId,
    String mk,
  ) async {
    final paymentId = "${mk}__${memberId}";
    final doc = await _paymentsCol(widget.book.id).doc(paymentId).get();
    if (!doc.exists) return null;
    return _Payment.fromDocSnap(doc);
  }

  // ====== UI Actions ======
  Future<void> _openAddMember() async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _AddMemberSheet(
        onAdd: (name, phone) async {
          await _membersCol(widget.book.id).add({
            "name": name,
            "phone": phone,
            "createdAt": FieldValue.serverTimestamp(),
            "isActive": true,
          });
        },
      ),
    );
  }

  Future<void> _openRemovedMembers() async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _RemovedMembersSheet(
        stream: _watchRemovedMembers(),
        onRestore: (m) async {
          await _membersCol(widget.book.id).doc(m.id).set({
            "isActive": true,
            "removedAt": null,
            "restoredAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        },
      ),
    );
  }

  Future<void> _openPaySheet(_Member m, _Payment? existing) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _PayMemberSheet(
        member: m,
        monthKey: monthKey,
        existing: existing,
        currency: widget.book.currency,
        defaultDueForNew: _defaultDue,
        onSave: (paidInput, chosenStatus) async {
          // Business rules (your requirements):
          // - UNPAID => paid=0
          // - PARTIAL/DISCOUNTED => focus amount, validate numeric and non-negative
          // - DISCOUNTED paid max is half of due (can be less)
          // - If paid >= due => status becomes PAID (even if user chose partial/discount)
          // - If paid > due => allocate extra into future months as PAID automatically
          // - Existing future auto-payments must remain as they were generated:
          //   -> we never change dueAmount on existing future docs; we only mark paid for them.
          final now = DateTime.now();
          final currentMk = _mk(now.year, now.month);

          final existingForThisMonth =
              existing ?? await _getPaymentForMemberMonth(m.id, monthKey);

          final due = (existingForThisMonth?.dueAmount ?? _defaultDue).clamp(
            0,
            double.infinity,
          );

          double paid = paidInput;
          String status = chosenStatus;

          if (status == "UNPAID") {
            paid = 0;
          }

          if (paid.isNaN || paid.isInfinite) paid = 0;
          if (paid < 0) paid = 0;

          // If paid >= due => PAID
          if (paid >= due && due > 0) {
            status = "PAID";
          } else {
            // otherwise, keep the user's selection (PARTIAL or DISCOUNTED),
            // but if they selected PAID while paying less, treat as PARTIAL.
            if (status == "PAID" && paid < due) status = "PARTIAL";
            if (status != "UNPAID" && paid == 0) status = "UNPAID";
          }

          // Write this month payment
          final paymentId = "${monthKey}__${m.id}";
          final ref = _paymentsCol(widget.book.id).doc(paymentId);

          final shouldHavePaidAt = (status != "UNPAID");

          await ref.set({
            "memberId": m.id,
            "memberName": m.name,
            "monthKey": monthKey,

            // Store due snapshot inside the payment doc so future due changes
            // affect ONLY new months (not existing docs).
            "dueAmount": due,

            // What they actually paid for THIS month record
            "amount": status == "PAID" ? due : paid,
            "status": status,

            "paidAt": shouldHavePaidAt ? Timestamp.fromDate(now) : null,
            "updatedAt": Timestamp.fromDate(now),
            "createdAt": FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

          // Prepay allocation
          // If paidInput is bigger than due and status==PAID => allocate extra to future months
          final extra = (paidInput - due);
          if (extra > 0 && due > 0) {
            await _allocatePrepay(
              member: m,
              extraAmount: extra,
              startFromNextMonth: _addMonths(monthKey, 1),
              // safeguard: don't loop forever
              maxMonths: 36,
            );
          }

          // NOTE: We do NOT auto-hide. Hiding is done manually with Remove,
          // and allowed once their active range ends (see _tryRemoveMember below).
          // Also, prepaid months remain PAID even if the member is hidden.
        },
      ),
    );
  }

  Future<void> _allocatePrepay({
    required _Member member,
    required double extraAmount,
    required String startFromNextMonth,
    required int maxMonths,
  }) async {
    double remaining = extraAmount;
    String mk = startFromNextMonth;

    for (int i = 0; i < maxMonths && remaining > 0; i++) {
      final pid = "${mk}__${member.id}";
      final ref = _paymentsCol(widget.book.id).doc(pid);

      final snap = await ref.get();
      final now = DateTime.now();

      double due;
      String status;
      double amount;

      if (snap.exists) {
        final existing = _Payment.fromDocSnap(snap);
        due = existing.dueAmount > 0 ? existing.dueAmount : _defaultDue;
        // Respect existing due snapshot: do not overwrite dueAmount if it exists.
        if (due <= 0) {
          mk = _addMonths(mk, 1);
          continue;
        }
        // If already PAID, skip (do not consume remaining)
        if (existing.status == "PAID") {
          mk = _addMonths(mk, 1);
          continue;
        }
      } else {
        // New month record: uses current default due snapshot at creation time
        due = _defaultDue;
        if (due <= 0) {
          mk = _addMonths(mk, 1);
          continue;
        }
      }

      if (remaining >= due) {
        status = "PAID";
        amount = due;
        remaining -= due;
      } else {
        // Not enough to fully pay next month: treat as PARTIAL
        status = "PARTIAL";
        amount = remaining;
        remaining = 0;
      }

      final data = <String, dynamic>{
        "memberId": member.id,
        "memberName": member.name,
        "monthKey": mk,
        "amount": amount,
        "status": status,
        "paidAt": status == "UNPAID" ? null : Timestamp.fromDate(now),
        "updatedAt": Timestamp.fromDate(now),
        "createdAt": FieldValue.serverTimestamp(),
      };

      // Only set dueAmount if doc is new OR dueAmount missing.
      if (!snap.exists) {
        data["dueAmount"] = due;
      } else {
        final ex = snap.data() as Map<String, dynamic>? ?? {};
        if (ex["dueAmount"] == null) data["dueAmount"] = due;
      }

      await ref.set(data, SetOptions(merge: true));

      mk = _addMonths(mk, 1);
    }
  }

  Future<void> _openMemberActions(_Member m, _Payment? payment) async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 12),
              _actionTile(
                icon: Icons.edit_rounded,
                title: "Edit member",
                onTap: () {
                  Navigator.pop(context);
                  _openEditMember(m);
                },
              ),
              _actionTile(
                icon: Icons.person_remove_alt_1_rounded,
                title: "Remove (hide) member",
                danger: true,
                onTap: () async {
                  Navigator.pop(context);
                  await _tryRemoveMember(m);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openEditMember(_Member m) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _EditMemberSheet(
        member: m,
        onSave: (name, phone) async {
          await _membersCol(widget.book.id).doc(m.id).set({
            "name": name,
            "phone": phone,
            "updatedAt": FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        },
      ),
    );
  }

  Future<void> _tryRemoveMember(_Member m) async {
    // Your rule:
    // - If member paid this month and the month is already ended (past month), you can hide them.
    // - If it is the CURRENT month and they have a payment record (PAID/PARTIAL/DISCOUNTED), block hide (try next month).
    // - If they are UNPAID in current month, allow hiding (optional, but most apps allow it).
    final now = DateTime.now();
    final currentMk = _mk(now.year, now.month);

    final p = await _getPaymentForMemberMonth(m.id, monthKey);

    final hasAnyRecordThisSelectedMonth = p != null;
    final hasNonUnpaidThisSelectedMonth =
        (p != null) && (p.status != "UNPAID") && (p.amount > 0);

    // If trying to hide in the current month and they already paid/partial/discounted => block
    final selectedIsCurrent = monthKey == currentMk;
    if (selectedIsCurrent && hasNonUnpaidThisSelectedMonth) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Can’t remove this month: member has a payment record. Try next month.",
          ),
        ),
      );
      return;
    }

    // If selected month is future, don't hide (prevents confusing states)
    if (_isBeforeMonth(currentMk, monthKey)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("You can’t remove members in a future month."),
        ),
      );
      return;
    }

    // Confirm
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Remove member?"),
        content: Text(
          "This will hide “${m.name}” from active members. Payments history stays.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              "Remove",
              style: TextStyle(
                color: Color(0xFFDC2626),
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );

    if (ok != true) return;

    await _membersCol(widget.book.id).doc(m.id).set({
      "isActive": false,
      "removedAt": FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    if (!mounted) return;

    // helpful extra info
    final msg = hasAnyRecordThisSelectedMonth
        ? "Member hidden ✅ (payments kept)"
        : "Member hidden ✅";
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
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

  // ====== Build ======
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
      children: [
        // Top card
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "RECURRING MEMBERS",
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 10),

              // Income (Month/Total toggle)
              StreamBuilder<double>(
                key: ValueKey(_showTotalIncome ? "tot" : "mon_$monthKey"),
                stream: _showTotalIncome
                    ? _watchTotalIncome()
                    : _watchMonthIncome(),
                builder: (context, snap) {
                  final income = snap.data ?? 0.0;
                  final label = _showTotalIncome
                      ? "TOTAL INCOME"
                      : "INCOME ($monthKey)";

                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "${widget.book.currency} ${income.toStringAsFixed(0)}",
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
                        onTap: () => setState(
                          () => _showTotalIncome = !_showTotalIncome,
                        ),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.purple.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            _showTotalIncome ? "Total" : "Month",
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: AppColors.purple,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 10),
              Text(
                "Month",
                style: const TextStyle(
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
              const SizedBox(height: 6),
              Text(
                "Default Due: ${widget.book.currency} ${_defaultDue.toStringAsFixed(0)}",
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                ),
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  InkWell(
                    onTap: _openAddMember,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: AppColors.gradient,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.person_add_alt_1_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: _openRemovedMembers,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Icon(
                        Icons.history_rounded,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        _MonthSelector(
          selected: monthKey,
          year: _selectedYear,
          onToday: _goToCurrentMonth, // ✅ CORRECT
          onYearChanged: (y) => setState(() => _selectedYear = y),
          onChanged: (mk) => setState(() {
            _monthManuallySelected = true;
            monthKey = mk;
          }),
        ),

        const SizedBox(height: 14),

        const Text(
          "Members",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),

        StreamBuilder<List<_Member>>(
          stream: _watchActiveMembers(),
          builder: (context, memSnap) {
            final members = memSnap.data ?? [];
            final loadingM = memSnap.connectionState == ConnectionState.waiting;

            if (loadingM) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            if (members.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  "No members yet. Tap add member.",
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            }

            return StreamBuilder<Map<String, _Payment>>(
              key: ValueKey("pay_$monthKey"),
              stream: _watchPaymentsForMonth(),
              builder: (context, paySnap) {
                final payMap = paySnap.data ?? {};

                int paid = 0, unpaid = 0, partial = 0, discounted = 0;
                for (final m in members) {
                  final p = payMap[m.id];
                  final st = p?.status ?? "UNPAID";
                  if (st == "PAID")
                    paid++;
                  else if (st == "PARTIAL")
                    partial++;
                  else if (st == "DISCOUNTED")
                    discounted++;
                  else
                    unpaid++;
                }

                return Column(
                  children: [
                    _RecurringSummary(
                      paid: paid,
                      unpaid: unpaid,
                      partial: partial,
                      discounted: discounted,
                    ),
                    const SizedBox(height: 12),
                    ...members.map((m) {
                      final existing = payMap[m.id];
                      return _memberTile(
                        m: m,
                        payment: existing,
                        currency: widget.book.currency,
                        onTapPay: () => _openPaySheet(m, existing),
                        onTapMenu: () => _openMemberActions(m, existing),
                      );
                    }),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _memberTile({
    required _Member m,
    required _Payment? payment,
    required String currency,
    required VoidCallback onTapPay,
    required VoidCallback onTapMenu,
  }) {
    final status = payment?.status ?? "UNPAID";
    final amount = payment?.amount;

    final statusColor = switch (status) {
      "PAID" => const Color(0xFF16A34A),
      "PARTIAL" => const Color(0xFFF59E0B),
      "DISCOUNTED" => const Color(0xFF2563EB),
      _ => const Color(0xFFDC2626),
    };

    return InkWell(
      onTap: onTapPay,
      borderRadius: BorderRadius.circular(18),
      child: Container(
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
                color: statusColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.person_rounded, color: statusColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    m.phone.isEmpty ? "—" : m.phone,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _statusChip(status, statusColor),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amount == null
                      ? "—"
                      : "$currency ${amount.toStringAsFixed(0)}",
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: onTapMenu,
                      borderRadius: BorderRadius.circular(12),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(
                          Icons.more_vert_rounded,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String status, Color c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status,
        style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 11),
      ),
    );
  }
}

// ===================== Models =====================
class _Member {
  final String id;
  final String name;
  final String phone;
  final bool? isActive; // nullable to support old docs
  final Timestamp? createdAt;
  final Timestamp? removedAt;

  _Member({
    required this.id,
    required this.name,
    required this.phone,
    required this.isActive,
    required this.createdAt,
    required this.removedAt,
  });

  factory _Member.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    return _Member(
      id: d.id,
      name: (data["name"] ?? "").toString(),
      phone: (data["phone"] ?? "").toString(),
      isActive: data["isActive"] as bool?,
      createdAt: data["createdAt"] as Timestamp?,
      removedAt: data["removedAt"] as Timestamp?,
    );
  }
}

class _Payment {
  final String id;
  final String memberId;
  final String monthKey;
  final double dueAmount; // snapshot due for that month
  final double amount; // paid
  final String status;

  _Payment({
    required this.id,
    required this.memberId,
    required this.monthKey,
    required this.dueAmount,
    required this.amount,
    required this.status,
  });

  factory _Payment.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    return _Payment(
      id: d.id,
      memberId: (data["memberId"] ?? "").toString(),
      monthKey: (data["monthKey"] ?? "").toString(),
      dueAmount: (data["dueAmount"] is num)
          ? (data["dueAmount"] as num).toDouble()
          : 0,
      amount: (data["amount"] is num) ? (data["amount"] as num).toDouble() : 0,
      status: (data["status"] ?? "UNPAID").toString(),
    );
  }

  factory _Payment.fromDocSnap(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data() ?? {};
    return _Payment(
      id: d.id,
      memberId: (data["memberId"] ?? "").toString(),
      monthKey: (data["monthKey"] ?? "").toString(),
      dueAmount: (data["dueAmount"] is num)
          ? (data["dueAmount"] as num).toDouble()
          : 0,
      amount: (data["amount"] is num) ? (data["amount"] as num).toDouble() : 0,
      status: (data["status"] ?? "UNPAID").toString(),
    );
  }
}

// ===================== Summary =====================
class _RecurringSummary extends StatelessWidget {
  final int paid;
  final int unpaid;
  final int partial;
  final int discounted;

  const _RecurringSummary({
    required this.paid,
    required this.unpaid,
    required this.partial,
    required this.discounted,
  });

  @override
  Widget build(BuildContext context) {
    Widget pill(String label, int value, Color c) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: c.withOpacity(0.10),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Text(
                "$value",
                style: TextStyle(fontWeight: FontWeight.w900, color: c),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: c,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        pill("PAID", paid, const Color(0xFF16A34A)),
        const SizedBox(width: 10),
        pill("PARTIAL", partial, const Color(0xFFF59E0B)),
        const SizedBox(width: 10),
        pill("DISCOUNT", discounted, const Color(0xFF2563EB)),
        const SizedBox(width: 10),
        pill("UNPAID", unpaid, const Color(0xFFDC2626)),
      ],
    );
  }
}

// ===================== Add/Edit =====================
class _AddMemberSheet extends StatefulWidget {
  final Future<void> Function(String name, String phone) onAdd;
  const _AddMemberSheet({required this.onAdd});

  @override
  State<_AddMemberSheet> createState() => _AddMemberSheetState();
}

class _AddMemberSheetState extends State<_AddMemberSheet> {
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();

  String? err;
  bool saving = false;

  bool _isValidName(String s) {
    final v = s.trim();
    if (v.isEmpty) return false;
    final reg = RegExp(
      r"^[\p{L} ]+$",
      unicode: true,
    ); // letters + spaces (Somali/Arabic OK)
    return reg.hasMatch(v);
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final name = nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => err = "Name is required");
      return;
    }
    if (!_isValidName(name)) {
      setState(() => err = "Name can contain letters and spaces only");
      return;
    }

    setState(() {
      err = null;
      saving = true;
    });

    try {
      await widget.onAdd(name, phoneCtrl.text.trim());
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Member added ✅")));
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
              const Expanded(
                child: Text(
                  "Add Member",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: nameCtrl,
            decoration: InputDecoration(
              labelText: "Name",
              errorText: err,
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
            controller: phoneCtrl,
            decoration: InputDecoration(
              labelText: "Phone (optional)",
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
                  onTap: saving ? null : submit,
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
                        : const Text(
                            "Add",
                            style: TextStyle(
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
}

class _EditMemberSheet extends StatefulWidget {
  final _Member member;
  final Future<void> Function(String name, String phone) onSave;

  const _EditMemberSheet({required this.member, required this.onSave});

  @override
  State<_EditMemberSheet> createState() => _EditMemberSheetState();
}

class _EditMemberSheetState extends State<_EditMemberSheet> {
  late final TextEditingController nameCtrl;
  late final TextEditingController phoneCtrl;

  String? err;
  bool saving = false;

  bool _isValidName(String s) {
    final v = s.trim();
    if (v.isEmpty) return false;
    final reg = RegExp(r"^[\p{L} ]+$", unicode: true);
    return reg.hasMatch(v);
  }

  @override
  void initState() {
    super.initState();
    nameCtrl = TextEditingController(text: widget.member.name);
    phoneCtrl = TextEditingController(text: widget.member.phone);
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final name = nameCtrl.text.trim();

    if (name.isEmpty) {
      setState(() => err = "Name is required");
      return;
    }
    if (!_isValidName(name)) {
      setState(() => err = "Name can contain letters and spaces only");
      return;
    }

    setState(() {
      err = null;
      saving = true;
    });

    try {
      await widget.onSave(name, phoneCtrl.text.trim());
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Member updated ✅")));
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
              const Expanded(
                child: Text(
                  "Edit Member",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: nameCtrl,
            decoration: InputDecoration(
              labelText: "Name",
              errorText: err,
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
            controller: phoneCtrl,
            decoration: InputDecoration(
              labelText: "Phone",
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
                  onTap: saving ? null : submit,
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
                        : const Text(
                            "Save",
                            style: TextStyle(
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
}

// ===================== Pay Sheet =====================
class _PayMemberSheet extends StatefulWidget {
  final _Member member;
  final String monthKey;
  final _Payment? existing;
  final String currency;
  final double defaultDueForNew;
  final Future<void> Function(double paidAmount, String status) onSave;

  const _PayMemberSheet({
    required this.member,
    required this.monthKey,
    required this.existing,
    required this.currency,
    required this.defaultDueForNew,
    required this.onSave,
  });

  @override
  State<_PayMemberSheet> createState() => _PayMemberSheetState();
}

class _PayMemberSheetState extends State<_PayMemberSheet> {
  late final TextEditingController dueCtrl;
  late final TextEditingController paidCtrl;

  final _paidFocus = FocusNode();

  late String status;
  bool saving = false;
  String? err;

  double get _due {
    final due = widget.existing?.dueAmount ?? widget.defaultDueForNew;
    return due < 0 ? 0 : due;
  }

  @override
  void initState() {
    super.initState();

    final due = _due;

    // show paid as existing amount, else default:
    final startPaid = widget.existing?.amount ?? 0;

    dueCtrl = TextEditingController(text: due.toStringAsFixed(0));
    paidCtrl = TextEditingController(text: startPaid.toStringAsFixed(0));
    status = widget.existing?.status ?? "UNPAID";

    if (status == "UNPAID") {
      paidCtrl.text = "0";
    }
  }

  @override
  void dispose() {
    dueCtrl.dispose();
    paidCtrl.dispose();
    _paidFocus.dispose();
    super.dispose();
  }

  double? _parseMoney(String s) {
    final v = s.trim();
    if (v.isEmpty) return 0;
    // only digits with optional decimal part
    final ok = RegExp(r"^\d+(\.\d{0,2})?$").hasMatch(v);
    if (!ok) return null;
    final n = double.tryParse(v);
    if (n == null || n.isNaN || n.isInfinite) return null;
    if (n < 0) return null;
    return n;
  }

  Future<void> submit() async {
    setState(() => err = null);

    final due = _parseMoney(dueCtrl.text) ?? _due; // due is readonly anyway
    final paidParsed = _parseMoney(paidCtrl.text);

    if (paidParsed == null) {
      setState(() => err = "Enter a valid money amount (e.g. 10 or 10.50)");
      return;
    }

    double paid = paidParsed;

    // Apply quick rules for UNPAID/PAID toggles:
    if (status == "UNPAID") paid = 0;

    // Discount cap (up to half)
    if (status == "DISCOUNTED") {
      final discount = paid; // what user typed
      final maxDiscount = due / 2;

      if (discount > maxDiscount) {
        setState(() => err = "Discount cannot exceed half of due");
        return;
      }

      // 🔥 KEY CHANGE
      paid = due - discount; // what is actually paid
    }

    setState(() => saving = true);
    try {
      await widget.onSave(paid, status);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Payment saved ✅")));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Save failed: $e")));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void _setStatus(String v) {
    setState(() {
      status = v;
      final due = _due;

      if (status == "UNPAID") {
        paidCtrl.text = "0";
      } else if (status == "PAID") {
        paidCtrl.text = due.toStringAsFixed(0);
      } else {
        // PARTIAL/DISCOUNTED => focus paid field (your requirement)
        Future.microtask(() => _paidFocus.requestFocus());
        if (paidCtrl.text.trim().isEmpty) paidCtrl.text = "0";
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.62,
      minChildSize: 0.45,
      maxChildSize: 0.90,
      builder: (context, scrollCtrl) {
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottom),
          child: ListView(
            controller: scrollCtrl,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      "${widget.member.name} • ${widget.monthKey}",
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

              // Due (readonly)
              TextField(
                controller: dueCtrl,
                readOnly: true,
                decoration: InputDecoration(
                  labelText: "Due Amount (${widget.currency})",
                  filled: true,
                  fillColor: const Color(0xFFF3F4F6),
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

              // Paid (editable)
              TextField(
                controller: paidCtrl,
                focusNode: _paidFocus,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: status == "DISCOUNTED"
                      ? "Discount Amount (${widget.currency})"
                      : "Paid Amount (${widget.currency})",

                  errorText: err,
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

              _StatusPicker(value: status, onChanged: _setStatus),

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
                      onTap: saving ? null : submit,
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
                            : const Text(
                                "Save Payment",
                                style: TextStyle(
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

              if (status == "DISCOUNTED")
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    "Discount rule: paid amount is capped at half of due.\nE.g. if due is 100, max discount is 50, so paid can be at most 50.\nThe actual paid amount will be calculated as due - discount.",
                    style: TextStyle(
                      color: AppColors.textMuted.withOpacity(0.9),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ===================== Pickers =====================
class _StatusPicker extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _StatusPicker({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget chip(String v, Color c) {
      final selected = value == v;
      return InkWell(
        onTap: () => onChanged(v),
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? c.withOpacity(0.12) : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? c : AppColors.border),
          ),
          child: Text(
            v,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 12,
              color: selected ? c : AppColors.textMuted,
            ),
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          chip("PAID", const Color(0xFF16A34A)),
          chip("PARTIAL", const Color(0xFFF59E0B)),
          chip("DISCOUNTED", const Color(0xFF2563EB)),
          chip("UNPAID", const Color(0xFFDC2626)),
        ],
      ),
    );
  }
}

class _MonthSelector extends StatelessWidget {
  final String selected;
  final int year;
  final ValueChanged<int> onYearChanged;
  final ValueChanged<String> onChanged;
  final VoidCallback onToday; // ✅ ADD

  const _MonthSelector({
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
                  mk.split("-")[1], // show only MM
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

// ===================== Removed Members =====================
class _RemovedMembersSheet extends StatelessWidget {
  final Stream<List<_Member>> stream;
  final Future<void> Function(_Member member) onRestore;

  const _RemovedMembersSheet({required this.stream, required this.onRestore});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollCtrl) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      "Removed Members",
                      style: TextStyle(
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
              Expanded(
                child: StreamBuilder<List<_Member>>(
                  stream: stream,
                  builder: (context, snap) {
                    final list = snap.data ?? [];

                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (list.isEmpty) {
                      return const Center(
                        child: Text(
                          "No removed members yet.",
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      );
                    }

                    return ListView.builder(
                      controller: scrollCtrl,
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final m = list[i];

                        return ListTile(
                          leading: const Icon(Icons.person_off_rounded),
                          title: Text(
                            m.name,
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          subtitle: Text(m.phone.isEmpty ? "—" : m.phone),
                          trailing: TextButton(
                            onPressed: () async {
                              // confirm
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (_) => AlertDialog(
                                  title: const Text("Restore member?"),
                                  content: Text(
                                    "Bring “${m.name}” back to active members?",
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text("Cancel"),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: const Text(
                                        "Restore",
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );

                              if (ok != true) return;

                              await onRestore(m);

                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text("Member restored ✅"),
                                  ),
                                );
                              }
                            },
                            child: const Text(
                              "Restore",
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ===================== Action Tile =====================
Widget _actionTile({
  required IconData icon,
  required String title,
  required VoidCallback onTap,
  bool danger = false,
}) {
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: Container(
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: danger ? const Color(0xFFFEE2E2) : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: danger ? const Color(0xFFDC2626) : AppColors.textDark,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: danger ? const Color(0xFFDC2626) : AppColors.textDark,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
