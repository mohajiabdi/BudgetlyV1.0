import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/gradient_header.dart';
import '../../core/widgets/app_drawer.dart';
import '../../providers/nav_provider.dart';

// Firebase layer
import './providers/books_provider.dart';
import './models/book_model.dart';
import './book_detail_screen.dart';

class BooksScreen extends StatefulWidget {
  const BooksScreen({super.key});

  @override
  State<BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends State<BooksScreen> {
  final _searchCtrl = TextEditingController();

  String _query = "";

  // filter options
  String _sortBy = "date_desc"; // date_desc, date_asc, name_az, name_za
  String _category =
      "all"; // all, personal, debt, fee, recurring (or any custom type)

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<BooksProvider>().ensureDefaultPersonalBook();
    });

    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scaffoldKey = GlobalKey<ScaffoldState>();

    // ✅ Ensure default Personal book exists once (safe + no duplicates)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<BooksProvider>().ensureDefaultBooks();
    });

    return StreamBuilder<List<BookModel>>(
      stream: context.watch<BooksProvider>().watchBooks(),
      builder: (context, snap) {
        final books = snap.data ?? [];
        final isLoading = snap.connectionState == ConnectionState.waiting;

        // ✅ Apply search + filter + sort
        final viewBooks = _pinPersonalFirst(_applySearchAndFilter(books));

        final personalCount = books.where((b) => b.type == "personal").length;
        final recurringCount = books.where((b) => b.type == "recurring").length;

        // ✅ add these
        final debtCount = books.where((b) => b.type == "debt").length;
        final feeCount = books.where((b) => b.type == "fee").length;

        return Scaffold(
          key: scaffoldKey,
          backgroundColor: AppColors.bg,
          drawer: AppDrawer(
            items: [
              DrawerItem(
                icon: Icons.home_rounded,
                title: "Dashboard",
                selected: false,
                onTap: () {
                  Navigator.pop(context);
                  context.read<NavProvider>().setIndex(0);
                },
              ),
              DrawerItem(
                icon: Icons.book_rounded,
                title: "Books",
                selected: true,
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
          body: ListView(
            padding: EdgeInsets.zero,
            children: [
              GradientHeader(
                title: "Books",
                leading: HeaderLeading.menu,
                onLeading: () => scaffoldKey.currentState?.openDrawer(),
                onProfile: () {},
                child: _BooksHeaderCard(
                  totalBooks: books.length,
                  personalCount: personalCount,
                  recurringCount: recurringCount,
                  debtCount: debtCount,
                  feeCount: feeCount,
                  onCreate: () => _openCreateBook(context),
                ),
              ),

              const SizedBox(height: 14),

              // ✅ SEARCH BOX (after header, before "Your Books")
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 14,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (v) => setState(() => _query = v.trim()),
                          decoration: const InputDecoration(
                            hintText: "Search books by title...",
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      if (_query.isNotEmpty)
                        IconButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = "");
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        "Your Books",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _openFilterSheet(books),
                      child: Text(
                        "Filter",
                        style: TextStyle(
                          color: AppColors.purple,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 6),

              if (isLoading)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (viewBooks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  child: Text(
                    "No books found.",
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: viewBooks
                        .map(
                          (b) => _BookTileFirebase(
                            book: b,
                            onTap: () => _openBook(context, b),
                          ),
                        )
                        .toList(),
                  ),
                ),

              const SizedBox(height: 22),
            ],
          ),
        );
      },
    );
  }

  void _openCreateBook(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const _CreateBookSheet(),
    );
  }

  void _openBook(BuildContext context, BookModel book) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => BookDetailScreen(book: book)),
    );
  }

  void _openFilterSheet(List<BookModel> books) {
    final cats = _extractCategories(books);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _BooksFilterSheet(
        currentSortBy: _sortBy,
        currentCategory: _category,
        categories: cats,
        onApply: (sortBy, category) {
          setState(() {
            _sortBy = sortBy;
            _category = category;
          });
          Navigator.pop(context);
        },
      ),
    );
  }

  List<String> _extractCategories(List<BookModel> books) {
    final set = <String>{"all", "personal", "debt", "fee", "recurring"};
    for (final b in books) {
      final t = b.type.trim();
      if (t.isNotEmpty) set.add(t);
    }
    return set.toList();
  }

  List<BookModel> _applySearchAndFilter(List<BookModel> books) {
    final q = _query.toLowerCase();

    // 1) search by name
    var list = books.where((b) {
      final name = b.name.toLowerCase();
      return q.isEmpty || name.contains(q);
    }).toList();

    // 2) category filter
    if (_category != "all") {
      list = list.where((b) => b.type == _category).toList();
    }

    // 3) sort
    // Important: your repo already streams books ordered by createdAt desc.
    // So:
    // - date_desc => keep current order
    // - date_asc  => reverse current order
    // - name_az / name_za => sort by name
    switch (_sortBy) {
      case "date_asc":
        list = list.reversed.toList();
        break;
      case "date_desc":
        // keep as is
        break;
      case "name_az":
        list.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        break;
      case "name_za":
        list.sort(
          (a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()),
        );
        break;
    }

    return list;
  }
}

// ✅ ADD IT HERE
List<BookModel> _pinPersonalFirst(List<BookModel> books) {
  final list = [...books];

  list.sort((a, b) {
    final aIsPersonal = a.id == "personal";
    final bIsPersonal = b.id == "personal";
    if (aIsPersonal && !bIsPersonal) return -1;
    if (!aIsPersonal && bIsPersonal) return 1;
    return 0;
  });

  return list;
}

/// --- Header card inside the gradient header (like Home) ---
class _BooksHeaderCard extends StatelessWidget {
  final int totalBooks;
  final int personalCount;
  final int recurringCount;
  final int debtCount;
  final int feeCount;
  final VoidCallback onCreate;

  const _BooksHeaderCard({
    required this.totalBooks,
    required this.personalCount,
    required this.recurringCount,
    required this.debtCount,
    required this.feeCount,
    required this.onCreate,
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
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Quick Summary",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _miniPill("Total", "$totalBooks", highlight: true),
                    _miniPill("Personal", "$personalCount"),
                    _miniPill("Recurring", "$recurringCount"),
                    _miniPill("Fee", "$debtCount"),
                    _miniPill("Debt", "$debtCount"),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          InkWell(
            onTap: onCreate,
            borderRadius: BorderRadius.circular(16),
            child: Ink(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.25),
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
    );
  }

  static Widget _miniPill(
    String label,
    String value, {
    bool highlight = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: highlight
            ? const Color(0xFF16A34A) // ✅ green standout
            : Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

/// --- Book tile card (Firebase model) ---
class _BookTileFirebase extends StatelessWidget {
  final BookModel book;
  final VoidCallback onTap;

  Widget amountWidget() {
    if (book.type == "recurring" || book.isRecurring) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return const Text("—");

      final q = FirebaseFirestore.instance
          .collection("users")
          .doc(uid)
          .collection("books")
          .doc(book.id)
          .collection("payments"); // ✅ no month filter

      double toDouble(dynamic v) {
        if (v is num) return v.toDouble();
        if (v is String) return double.tryParse(v) ?? 0.0;
        return 0.0;
      }

      return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: q.snapshots(),
        builder: (context, snap) {
          double sum = 0.0;
          for (final d in snap.data?.docs ?? const []) {
            sum += toDouble(d.data()["amount"]);
          }

          return Text(
            "${book.currency} ${sum.toStringAsFixed(0)}",
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: Color(0xFF16A34A),
            ),
          );
        },
      );
    }

    final isNeg = book.balance < 0;
    return Text(
      "${book.currency} ${book.balance.toStringAsFixed(2)}",
      style: TextStyle(
        fontWeight: FontWeight.w900,
        color: isNeg ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
      ),
    );
  }

  const _BookTileFirebase({required this.book, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isNeg = book.balance < 0;

    final icon = switch (book.type) {
      "personal" => Icons.account_balance_wallet_rounded,
      "debt" => Icons.person_rounded,
      "fee" => Icons.school_rounded,
      "recurring" => Icons.repeat_rounded,
      _ => Icons.book_rounded,
    };

    final typeLabel = book.type.toUpperCase();

    return InkWell(
      onTap: onTap,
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
                gradient: AppColors.gradient,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: Colors.white),
            ),
            const SizedBox(width: 12),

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
                  ),
                  const SizedBox(height: 3),
                  Text(
                    book.description,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _chip(typeLabel),
                      if (book.isRecurring) ...[
                        const SizedBox(width: 8),
                        _chip("MONTHLY"),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(width: 10),

            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                amountWidget(),
                const SizedBox(height: 6),

                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openBookActions(context, book),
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

  static Widget _chip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.purple.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.purple,
          fontWeight: FontWeight.w900,
          fontSize: 11,
        ),
      ),
    );
  }

  static void _openBookActions(BuildContext context, BookModel book) {
    final isDefaultPersonal = book.id == "personal";

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) {
        return SafeArea(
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

                if (!isDefaultPersonal)
                  _actionTile(
                    icon: Icons.edit_rounded,
                    title: "Edit",
                    onTap: () {
                      Navigator.pop(context);
                      _openEditBook(context, book);
                    },
                  ),

                if (!isDefaultPersonal)
                  _actionTile(
                    icon: Icons.delete_rounded,
                    title: "Delete",
                    danger: true,
                    onTap: () async {
                      Navigator.pop(context);
                      await _confirmDelete(context, book);
                    },
                  ),

                if (isDefaultPersonal)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text(
                      "This is your default Personal book (locked).",
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _actionTile({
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

  static void _openEditBook(BuildContext context, BookModel book) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _EditBookSheet(book: book),
    );
  }

  static Future<void> _confirmDelete(
    BuildContext context,
    BookModel book,
  ) async {
    // Optional rule: prevent deleting Personal default
    final isPersonalDefault = book.id == "personal";
    if (isPersonalDefault) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("You can't delete the default Personal book."),
        ),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Delete Book?"),
        content: Text(
          "This will delete “${book.name}”. This cannot be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              "Delete",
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

    try {
      // ⚠️ IMPORTANT: Your provider expects bookId (doc id). Make sure BookModel has id.
      await context.read<BooksProvider>().deleteBook(book.id);

      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Book deleted ✅")));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Delete failed: $e")));
      }
    }
  }
}

/// --- Create Book sheet (scrollable + saves to Firestore) ---
class _CreateBookSheet extends StatefulWidget {
  const _CreateBookSheet();

  @override
  State<_CreateBookSheet> createState() => _CreateBookSheetState();
}

class _EditBookSheet extends StatefulWidget {
  final BookModel book;
  const _EditBookSheet({required this.book});

  @override
  State<_EditBookSheet> createState() => _EditBookSheetState();
}

class _EditBookSheetState extends State<_EditBookSheet> {
  late final TextEditingController nameCtrl;
  late final TextEditingController descCtrl;

  late String type; // personal|debt|fee|recurring
  late bool isRecurring;

  // Recurring fields (only amount editable when recurring)
  late final TextEditingController defaultAmountCtrl;
  late String startMonthKey;
  late String frequency;

  String? nameErr;
  bool saving = false;

  bool get _isRecurringBook =>
      (widget.book.type == "recurring") || widget.book.isRecurring;

  @override
  void initState() {
    super.initState();
    nameCtrl = TextEditingController(text: widget.book.name);
    descCtrl = TextEditingController(text: widget.book.description);

    type = widget.book.type;
    isRecurring = widget.book.isRecurring;

    final rec = widget.book.recurrence ?? {};
    final amt = (rec["defaultAmount"] is num)
        ? (rec["defaultAmount"] as num).toDouble()
        : 0.0;

    defaultAmountCtrl = TextEditingController(text: amt.toStringAsFixed(0));
    startMonthKey = (rec["startMonthKey"] ?? "").toString();
    frequency = (rec["frequency"] ?? "monthly").toString();
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    descCtrl.dispose();
    defaultAmountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // ✅ If recurring: only validate amount
    if (_isRecurringBook) {
      final newAmount = double.tryParse(defaultAmountCtrl.text.trim()) ?? 0;

      final newRecurrence = {
        ...(widget.book.recurrence ?? {}),
        "defaultAmount": newAmount,
        // keep others as-is
        "frequency": frequency,
        "startMonthKey": startMonthKey,
      };

      setState(() => saving = true);
      try {
        final name = nameCtrl.text.trim();
        setState(
          () => nameErr = name.isEmpty ? "Please enter book name" : null,
        );
        if (nameErr != null) return;

        await context.read<BooksProvider>().updateBook(
          bookId: widget.book.id,
          name: name, // ✅ editable
          description: descCtrl.text.trim(), // ✅ editable
          type: "recurring", // locked
          isRecurring: true, // locked
          recurrence: newRecurrence,
        );

        if (!mounted) return;
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Recurring updated ✅")));
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Update failed: $e")));
      } finally {
        if (mounted) setState(() => saving = false);
      }
      return;
    }

    // ✅ Non-recurring: name required
    final name = nameCtrl.text.trim();
    setState(() => nameErr = name.isEmpty ? "Please enter book name" : null);
    if (nameErr != null) return;

    // ✅ Non-recurring can NEVER become recurring
    // We only allow personal/debt/fee
    if (type == "recurring") type = widget.book.type; // safety

    setState(() => saving = true);
    try {
      await context.read<BooksProvider>().updateBook(
        bookId: widget.book.id,
        name: name,
        description: descCtrl.text.trim(),
        type: type, // allowed among personal/debt/fee
        isRecurring: false,
        recurrence: null, // remove recurrence if it existed by mistake
      );

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Book updated ✅")));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Update failed: $e")));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recurringLocked = _isRecurringBook;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      builder: (context, scrollCtrl) {
        final bottom = MediaQuery.of(context).viewInsets.bottom;

        return Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottom),
          child: ListView(
            controller: scrollCtrl,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      recurringLocked ? "Edit Recurring Book" : "Edit Book",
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
              const SizedBox(height: 8),

              // ✅ RECURRING EDIT
              if (recurringLocked) ...[
                const Text(
                  "Book Name",
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    hintText: "e.g. Monthly Members",
                    errorText: nameErr,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppColors.purple,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),
                const Text(
                  "Description",
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  decoration: InputDecoration(
                    hintText: "Optional note",
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppColors.purple,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Recurring Settings (Locked)",
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "You can change Name, Description, and Default Amount only.",
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _readonlyRow(
                        "Start Month",
                        startMonthKey.isEmpty ? "—" : startMonthKey,
                      ),
                      _readonlyRow("Frequency", frequency),
                    ],
                  ),
                ),

                const SizedBox(height: 12),
                const Text(
                  "Default Amount",
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: defaultAmountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: "e.g. 10",
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppColors.purple,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
              ]
              // ✅ NORMAL BOOK EDIT
              else ...[
                const Text(
                  "Book Name",
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    hintText: "e.g. Personal, Class Fees, Ali Account",
                    errorText: nameErr,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppColors.purple,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),
                const Text(
                  "Description",
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  decoration: InputDecoration(
                    hintText: "Optional note",
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppColors.purple,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 14),
                const Text(
                  "Book Type",
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),

                _typeTile(
                  "personal",
                  "Personal Ledger",
                  "Income/Expense tracker (+ and -)",
                ),
                _typeTile(
                  "debt",
                  "Debt / Person Book",
                  "Track someone's owed money/Receivables or owe/Payable monthly",
                ),
                _typeTile(
                  "fee",
                  "Fee / Monthly Book",
                  "Track Paid/Unpaid fees monthly",
                ),

                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: const Text(
                    "Note: You can’t change an existing book into Recurring. If you need Recurring, create a new book.",
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),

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
                            : const Text(
                                "Save Changes",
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
      },
    );
  }

  Widget _typeTile(String t, String title, String subtitle) {
    final selected = type == t;

    // Prevent selecting recurring (not even shown, but safety)
    if (t == "recurring") return const SizedBox.shrink();

    return InkWell(
      onTap: () => setState(() => type = t),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.purple.withOpacity(0.08) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.purple : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppColors.purple : AppColors.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _readonlyRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.textDark,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _CreateBookSheetState extends State<_CreateBookSheet> {
  final nameCtrl = TextEditingController();
  final descCtrl = TextEditingController();

  String type = "personal"; // personal|debt|fee|recurring
  bool isRecurring = false;

  final defaultAmountCtrl = TextEditingController(text: "10");
  String startMonthKey = "2026-01";
  String frequency = "monthly";

  String? nameErr;
  bool saving = false;

  @override
  void dispose() {
    nameCtrl.dispose();
    descCtrl.dispose();
    defaultAmountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = nameCtrl.text.trim();
    setState(() => nameErr = name.isEmpty ? "Please enter book name" : null);
    if (nameErr != null) return;

    final recurring =
        (type == "recurring"); // ✅ only recurring type creates recurring

    Map<String, dynamic>? recurrence;
    if (recurring) {
      recurrence = {
        "frequency": "monthly", // 🔒 locked
        "startMonthKey": startMonthKey,
        "defaultAmount": double.tryParse(defaultAmountCtrl.text.trim()) ?? 0,
      };
    }

    setState(() => saving = true);
    try {
      await context.read<BooksProvider>().createBook(
        name: name,
        description: descCtrl.text.trim(),
        type: type,
        currency: "USD",
        isRecurring: recurring,
        recurrence: recurrence,
      );

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Book created ✅")));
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
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      builder: (context, scrollCtrl) {
        final bottom = MediaQuery.of(context).viewInsets.bottom;

        return Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottom),
          child: ListView(
            controller: scrollCtrl,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      "Create Book",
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
              const SizedBox(height: 8),

              const Text(
                "Book Name",
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  hintText: "e.g. Personal, Class Fees, Ali Account",
                  errorText: nameErr,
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
              const Text(
                "Description",
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
                decoration: InputDecoration(
                  hintText: "Optional note",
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
              const Text(
                "Book Type",
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),

              _typeTile(
                "personal",
                "Personal Ledger",
                "Income/Expense tracker (+ and -)",
              ),
              _typeTile(
                "debt",
                "Debt / Person Book",
                "Track someone's owed money/Receivables or owe/Payable monthly",
              ),
              _typeTile(
                "fee",
                "Fee / Monthly Book",
                "Track Paid/Unpaid fees monthly",
              ),
              _typeTile(
                "recurring",
                "Recurring Payments",
                "Members pay fixed amount monthly",
              ),

              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text("Recurring Monthly"),
                subtitle: const Text("Auto month periods + members payments"),
                value:
                    type ==
                    "recurring", // ✅ only true when recurring type selected
                onChanged: null, // ✅ disables switch for all
              ),

              if (isRecurring || type == "recurring") ...[
                const SizedBox(height: 8),
                _recurrenceCard(),
              ],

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
                            : const Text(
                                "Create",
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
      },
    );
  }

  Widget _typeTile(String t, String title, String subtitle) {
    final selected = type == t;
    return InkWell(
      onTap: () {
        setState(() {
          type = t;
          if (type == "recurring") isRecurring = true;
        });
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.purple.withOpacity(0.08) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.purple : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppColors.purple : AppColors.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _recurrenceCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Recurring Settings",
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _smallField(
                  label: "Start MonthKey",
                  hint: "YYYY-MM",
                  value: startMonthKey,
                  onChanged: (v) => setState(() => startMonthKey = v),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Frequency",
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: TextEditingController(text: "monthly"),
                      enabled: false,
                      decoration: InputDecoration(
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        disabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _smallTextField(
            label: "Default Amount",
            controller: defaultAmountCtrl,
            hint: "e.g. 10",
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 6),
          const Text(
            "Members can pay partial, unpaid, or discounted (we track status).",
            style: TextStyle(
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallField({
    required String label,
    required String hint,
    required String value,
    required ValueChanged<String> onChanged,
  }) {
    final ctrl = TextEditingController(text: value);
    ctrl.selection = TextSelection.fromPosition(
      TextPosition(offset: ctrl.text.length),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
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
      ],
    );
  }

  Widget _smallTextField({
    required String label,
    required TextEditingController controller,
    required String hint,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hint,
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
      ],
    );
  }
}

/// --- Book detail placeholder ---

/// ✅ Filter Bottom Sheet
class _BooksFilterSheet extends StatefulWidget {
  final String currentSortBy;
  final String currentCategory;
  final List<String> categories;
  final void Function(String sortBy, String category) onApply;

  const _BooksFilterSheet({
    required this.currentSortBy,
    required this.currentCategory,
    required this.categories,
    required this.onApply,
  });

  @override
  State<_BooksFilterSheet> createState() => _BooksFilterSheetState();
}

class _BooksFilterSheetState extends State<_BooksFilterSheet> {
  late String sortBy;
  late String category;

  @override
  void initState() {
    super.initState();
    sortBy = widget.currentSortBy;
    category = widget.currentCategory;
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
                  "Filter & Sort",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),

          _sectionTitle("Sort by"),
          const SizedBox(height: 8),
          _radioTile("Newest first", "date_desc"),
          _radioTile("Oldest first", "date_asc"),
          _radioTile("Name A → Z", "name_az"),
          _radioTile("Name Z → A", "name_za"),

          const SizedBox(height: 10),

          _sectionTitle("Category"),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: widget.categories.map((c) {
              final selected = category == c;
              return InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => setState(() => category = c),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.purple.withOpacity(0.12)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected ? AppColors.purple : AppColors.border,
                    ),
                  ),
                  child: Text(
                    c.toUpperCase(),
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                      color: selected ? AppColors.purple : AppColors.textMuted,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 16),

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
                  onTap: () => widget.onApply(sortBy, category),
                  child: const Center(
                    child: Text(
                      "Apply",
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

          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _sectionTitle(String t) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        t,
        style: const TextStyle(
          fontWeight: FontWeight.w900,
          color: AppColors.textDark,
        ),
      ),
    );
  }

  Widget _radioTile(String title, String value) {
    final selected = sortBy == value;
    return InkWell(
      onTap: () => setState(() => sortBy = value),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.purple.withOpacity(0.08) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.purple : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppColors.purple : AppColors.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
