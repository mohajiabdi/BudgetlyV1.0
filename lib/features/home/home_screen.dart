import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/app_drawer.dart';
import '../../core/widgets/gradient_header.dart';
import '../../providers/nav_provider.dart';

import '../books/models/book_model.dart';
import '../books/providers/books_provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // ===== Firestore paths =====
  String get _uid {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) throw Exception("User not logged in");
    return u.uid;
  }

  CollectionReference<Map<String, dynamic>> _booksCol() => FirebaseFirestore
      .instance
      .collection("users")
      .doc(_uid)
      .collection("books");

  CollectionReference<Map<String, dynamic>> _entriesCol(String bookId) =>
      _booksCol().doc(bookId).collection("entries");

  // ===== helpers =====
  bool _isRecurring(BookModel b) => (b.type ?? "").toLowerCase() == "recurring";

  bool _isLedger(BookModel b) {
    final t = (b.type ?? "").toLowerCase();
    return t == "personal" || t == "fee" || t == "debt";
  }

  double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  bool _isIncome(Map<String, dynamic> r) {
    final raw =
        (r["entryType"] ?? r["type"] ?? r["kind"] ?? r["direction"] ?? "")
            .toString()
            .toLowerCase()
            .trim();

    const inKeys = [
      "in",
      "income",
      "credit",
      "receive",
      "received",
      "deposit",
      "add",
    ];
    const outKeys = [
      "out",
      "expense",
      "debit",
      "pay",
      "paid",
      "give",
      "gave",
      "sent",
      "send",
    ];

    if (inKeys.any((k) => raw == k || raw.contains(k))) return true;
    if (outKeys.any((k) => raw == k || raw.contains(k))) return false;

    final amt = _toDouble(r["amount"]);
    return amt >= 0;
  }

  DateTime _readCreatedAt(Map<String, dynamic> r) {
    final ts = r["createdAt"];
    if (ts is Timestamp) return ts.toDate();
    return DateTime(1970);
  }

  String _money(BookModel book, double v) =>
      "${book.currency} ${v.toStringAsFixed(2)}";

  // ===== aggregation models =====
  Future<_Agg> _loadAggForBook({
    required BookModel book,
    required DateTimeRange range,
  }) async {
    if (!_isLedger(book)) return const _Agg.zero();

    // Firestore query by createdAt
    Query<Map<String, dynamic>> q = _entriesCol(book.id)
        .where(
          "createdAt",
          isGreaterThanOrEqualTo: Timestamp.fromDate(range.start),
        )
        .where("createdAt", isLessThanOrEqualTo: Timestamp.fromDate(range.end))
        .orderBy("createdAt", descending: true);

    final snap = await q.get();
    final rows = snap.docs.map((d) => d.data()).toList();

    double income = 0;
    double expense = 0;

    for (final r in rows) {
      final amtAbs = _toDouble(r["amount"]).abs();
      if (_isIncome(r)) {
        income += amtAbs;
      } else {
        expense += amtAbs;
      }
    }

    return _Agg(income: income, expense: expense, count: rows.length);
  }

  Future<List<_MonthAgg>> _loadPersonal6Months(BookModel personalBook) async {
    // 6 months (including current)
    final now = DateTime.now();
    final months = List.generate(6, (i) {
      final d = DateTime(now.year, now.month - (5 - i), 1);
      final start = DateTime(d.year, d.month, 1);
      final end = DateTime(d.year, d.month + 1, 0, 23, 59, 59);
      return DateTimeRange(start: start, end: end);
    });

    // We’ll fetch each month separately to keep it simple + reliable
    final out = <_MonthAgg>[];
    for (final r in months) {
      final agg = await _loadAggForBook(book: personalBook, range: r);
      out.add(
        _MonthAgg(
          label: _monthShort(r.start.month),
          income: agg.income,
          expense: agg.expense,
        ),
      );
    }
    return out;
  }

  String _monthShort(int m) {
    const ms = [
      "Jan",
      "Feb",
      "Mar",
      "Apr",
      "May",
      "Jun",
      "Jul",
      "Aug",
      "Sep",
      "Oct",
      "Nov",
      "Dec",
    ];
    return ms[(m - 1).clamp(0, 11)];
  }

  DateTimeRange _last30Days() {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final start = end.subtract(const Duration(days: 30));
    return DateTimeRange(start: start, end: end);
  }

  // ===== book sorting helpers =====
  List<BookModel> _pinPersonalFirst(List<BookModel> books) {
    final list = [...books];
    list.sort((a, b) {
      final aIs = a.id == "personal";
      final bIs = b.id == "personal";
      if (aIs && !bIs) return -1;
      if (!aIs && bIs) return 1;
      return 0;
    });
    return list;
  }

  // If your BookModel has createdAt/updatedAt, great.
  // If not, this still works (just keeps original order).
  List<BookModel> _recentBooks(List<BookModel> books) {
    final list = [...books];
    list.sort((a, b) {
      final aDt = (a.updatedAt ?? a.createdAt ?? DateTime(1970));
      final bDt = (b.updatedAt ?? b.createdAt ?? DateTime(1970));
      return bDt.compareTo(aDt);
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final scaffoldKey = GlobalKey<ScaffoldState>();

    // make sure default books exist
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<BooksProvider>().ensureDefaultBooks();
    });

    return Scaffold(
      key: scaffoldKey,
      backgroundColor: AppColors.bg,
      drawer: AppDrawer(
        items: [
          DrawerItem(
            icon: Icons.home_rounded,
            title: "Dashboard",
            selected: true,
            onTap: () {
              Navigator.pop(context);
              context.read<NavProvider>().setIndex(0);
            },
          ),
          DrawerItem(
            icon: Icons.book_rounded,
            title: "Books",
            selected: false,
            onTap: () {
              Navigator.pop(context);
              context.read<NavProvider>().setIndex(1);
            },
          ),
          DrawerItem(
            icon: Icons.settings_rounded,
            title: "Settings",
            selected: false,
            onTap: () {
              Navigator.pop(context);
              context.read<NavProvider>().setIndex(3);
            },
          ),
        ],
        quickActions: [
          QuickActionItem(
            icon: Icons.bar_chart_rounded,
            iconBg: const Color(0xFFDCFCE7),
            iconColor: const Color(0xFF16A34A),
            title: "Reports",
            onTap: () {
              Navigator.pop(context);
              context.read<NavProvider>().setIndex(2);
            },
          ),
        ],
      ),
      body: StreamBuilder<List<BookModel>>(
        stream: context.watch<BooksProvider>().watchBooks(),
        builder: (context, snap) {
          final books = snap.data ?? [];
          final pinned = _pinPersonalFirst(books);

          final personal = pinned.where((b) => b.id == "personal").toList();
          final personalBook = personal.isNotEmpty ? personal.first : null;

          final ledgerNonPersonal = pinned
              .where((b) => _isLedger(b) && b.id != "personal")
              .toList();

          final nonRecurring = pinned.where((b) => !_isRecurring(b)).toList();
          final recent = _recentBooks(nonRecurring).take(6).toList();

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              GradientHeader(
                title: "Dashboard",
                leading: HeaderLeading.menu,
                onLeading: () => scaffoldKey.currentState?.openDrawer(),
                onProfile: () {},
                child: personalBook == null
                    ? _infoCard(
                        subtitle:
                            "Create your Personal book to see dashboard summary.",
                      )
                    : FutureBuilder<_Agg>(
                        future: _loadAggForBook(
                          book: personalBook,
                          range: _last30Days(),
                        ),
                        builder: (context, s) {
                          final agg = s.data ?? const _Agg.zero();
                          final balance = agg.income - agg.expense;

                          return _TopBalanceCard(
                            title: "Personal (Last 30 Days)",
                            balanceText: _money(personalBook, balance),
                            incomeText: _money(personalBook, agg.income),
                            expenseText: _money(personalBook, agg.expense),
                            count: agg.count,
                          );
                        },
                      ),
              ),

              const SizedBox(height: 14),

              // ===== Personal graph =====
              if (personalBook != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _sectionHeader(
                    left: "Personal Trend",
                    right: "Last 6 months",
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _card(
                    child: FutureBuilder<List<_MonthAgg>>(
                      future: _loadPersonal6Months(personalBook),
                      builder: (context, s) {
                        if (s.connectionState == ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.all(12),
                            child: LinearProgressIndicator(),
                          );
                        }
                        final data = s.data ?? [];
                        if (data.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.all(12),
                            child: Text(
                              "No data yet. Add entries to see your trend.",
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        }

                        // scale bars
                        double maxV = 1;
                        for (final m in data) {
                          maxV = [
                            maxV,
                            m.income,
                            m.expense,
                          ].reduce((a, b) => a > b ? a : b);
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Income vs Expense",
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _DualBarChart(
                              items: data,
                              maxValue: maxV,
                              leftLabel: "IN",
                              rightLabel: "OUT",
                            ),
                            const SizedBox(height: 12),
                            _legendRow(),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],

              // ===== Other books (bar charts) =====
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _sectionHeader(
                  left: "Books Overview",
                  right: "Last 30 days",
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: ledgerNonPersonal.isEmpty
                      ? [
                          _card(
                            child: const Text(
                              "No other ledger books yet. Create Fee/Debt books to see them here.",
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ]
                      : ledgerNonPersonal.take(3).map((b) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _BookAggCard(
                              book: b,
                              range: _last30Days(),
                              loader: _loadAggForBook,
                              money: _money,
                            ),
                          );
                        }).toList(),
                ),
              ),

              const SizedBox(height: 18),

              // ===== Recent / visited books =====
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        "Recent Books",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.read<NavProvider>().setIndex(1),
                      child: Text(
                        "See All",
                        style: TextStyle(
                          color: AppColors.purple,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 110,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemBuilder: (_, i) => _RecentBookCard(book: recent[i]),
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemCount: recent.length,
                ),
              ),

              const SizedBox(height: 22),
            ],
          );
        },
      ),
    );
  }

  // ===== UI helpers =====
  Widget _infoCard({required String subtitle}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.20),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        subtitle,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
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
      child: child,
    );
  }

  Widget _sectionHeader({required String left, required String right}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            left,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
        ),
        Text(
          right,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _legendRow() {
    return Row(
      children: [
        _legendDot(color: AppColors.purple, text: "Income"),
        const SizedBox(width: 14),
        _legendDot(color: AppColors.pink, text: "Expense"),
      ],
    );
  }

  Widget _legendDot({required Color color, required String text}) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

// ===================== DATA MODELS =====================

class _Agg {
  final double income;
  final double expense;
  final int count;
  const _Agg({
    required this.income,
    required this.expense,
    required this.count,
  });
  const _Agg.zero() : income = 0, expense = 0, count = 0;
}

class _MonthAgg {
  final String label;
  final double income;
  final double expense;
  const _MonthAgg({
    required this.label,
    required this.income,
    required this.expense,
  });
}

// ===================== TOP CARD =====================

class _TopBalanceCard extends StatelessWidget {
  final String title;
  final String balanceText;
  final String incomeText;
  final String expenseText;
  final int count;

  const _TopBalanceCard({
    required this.title,
    required this.balanceText,
    required this.incomeText,
    required this.expenseText,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.20),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            balanceText,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            "Entries: $count",
            style: const TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MiniMetric(
                  label: "Income",
                  valueText: incomeText,
                  icon: Icons.trending_up_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MiniMetric(
                  label: "Expenses",
                  valueText: expenseText,
                  icon: Icons.trending_down_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final String valueText;
  final IconData icon;

  const _MiniMetric({
    required this.label,
    required this.valueText,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  valueText,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ===================== CHARTS =====================

class _DualBarChart extends StatelessWidget {
  final List<_MonthAgg> items;
  final double maxValue;
  final String leftLabel;
  final String rightLabel;

  const _DualBarChart({
    required this.items,
    required this.maxValue,
    required this.leftLabel,
    required this.rightLabel,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 160,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: items.map((m) {
          final inH = (m.income / maxValue).clamp(0.0, 1.0);
          final outH = (m.expense / maxValue).clamp(0.0, 1.0);

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: _bar(heightPct: inH, color: AppColors.purple),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _bar(heightPct: outH, color: AppColors.pink),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    m.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _bar({required double heightPct, required Color color}) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: FractionallySizedBox(
        heightFactor: heightPct,
        child: Container(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}

// ===================== BOOK OVERVIEW CARD =====================

class _BookAggCard extends StatelessWidget {
  final BookModel book;
  final DateTimeRange range;
  final Future<_Agg> Function({
    required BookModel book,
    required DateTimeRange range,
  })
  loader;
  final String Function(BookModel book, double v) money;

  const _BookAggCard({
    required this.book,
    required this.range,
    required this.loader,
    required this.money,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Agg>(
      future: loader(book: book, range: range),
      builder: (context, s) {
        final agg = s.data ?? const _Agg.zero();
        final net = agg.income - agg.expense;

        final maxV = [
          1.0,
          agg.income,
          agg.expense,
        ].reduce((a, b) => a > b ? a : b);

        final inH = (agg.income / maxV).clamp(0.0, 1.0);
        final outH = (agg.expense / maxV).clamp(0.0, 1.0);

        return Container(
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
              // mini bars
              SizedBox(
                width: 46,
                height: 56,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: _miniBar(inH, AppColors.purple)),
                    const SizedBox(width: 6),
                    Expanded(child: _miniBar(outH, AppColors.pink)),
                  ],
                ),
              ),
              const SizedBox(width: 12),

              // text
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: AppColors.textDark,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      (book.type ?? "").toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            "IN  ${money(book, agg.income)}",
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            "OUT  ${money(book, agg.expense)}",
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 12),

              // net
              Text(
                money(book, net),
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: net >= 0
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFDC2626),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _miniBar(double h, Color c) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: FractionallySizedBox(
        heightFactor: h,
        child: Container(
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }
}

// ===================== RECENT BOOK CARD =====================

class _RecentBookCard extends StatelessWidget {
  final BookModel book;
  const _RecentBookCard({required this.book});

  @override
  Widget build(BuildContext context) {
    final t = (book.type ?? "").toLowerCase();
    final badge = t.isEmpty ? "BOOK" : t.toUpperCase();

    return Container(
      width: 220,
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
          Text(
            book.name,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 16,
              color: AppColors.textDark,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.purple.withOpacity(0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.purple.withOpacity(0.35)),
            ),
            child: Text(
              badge,
              style: TextStyle(
                color: AppColors.purple,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
          ),
          const Spacer(),
          Row(
            children: [
              Icon(Icons.history_rounded, size: 16, color: AppColors.textMuted),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  "Recently used",
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
