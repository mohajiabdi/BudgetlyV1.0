// reports_screen.dart
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/app_drawer.dart';
import '../../core/widgets/gradient_header.dart';
import '../../providers/nav_provider.dart';

import '../books/models/book_model.dart';
import '../books/providers/books_provider.dart';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:excel/excel.dart' as xl;

enum ReportMode {
  summary,
  miniStatement,
  personStatement,
  entrySearch,
  receipt,
}

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  // ========= selection =========
  BookModel? _selectedBook;

  // date range (used for BOTH ledger + recurring)
  String _rangePreset = "month"; // month, 3m, 6m, year, custom
  DateTimeRange? _customRange;

  // recurring month selector (optional UI)
  int _selectedYear = DateTime.now().year;
  late String _monthKey;
  bool _monthManuallySelected = false;

  // mode + filters
  ReportMode _mode = ReportMode.summary;
  final _keywordCtrl = TextEditingController();

  // ========= dropdown sources (auto from firestore) =========
  bool _loadingOptions = false;

  // Recurring: members list
  String? _selectedMember;
  List<String> _memberOptions = [];

  // Ledger: people list
  String? _selectedPerson;
  List<String> _personOptions = [];

  // Ledger: entry titles list ✅
  String? _selectedEntryTitle;
  List<String> _entryTitleOptions = [];

  // output
  bool _loading = false;
  String _generatedText = "";
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _monthKey = _mk(now.year, now.month);
    _selectedYear = now.year;
  }

  @override
  void dispose() {
    _keywordCtrl.dispose();
    super.dispose();
  }

  // ========= book type helpers =========
  bool _isRecurring(BookModel b) => (b.type ?? "").toLowerCase() == "recurring";

  bool _isLedger(BookModel b) {
    final t = (b.type ?? "").toLowerCase();
    return t == "personal" || t == "fee" || t == "debt";
  }

  bool _isFee(BookModel b) => (b.type ?? "").toLowerCase() == "fee";
  bool _isDebt(BookModel b) => (b.type ?? "").toLowerCase() == "debt";

  // ========= month helpers =========
  static String _mk(int y, int m) => "$y-${m.toString().padLeft(2, '0')}";

  void _goToCurrentMonth() {
    setState(() {
      _monthManuallySelected = false;
      final now = DateTime.now();
      _monthKey = _mk(now.year, now.month);
      _selectedYear = now.year;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_monthManuallySelected) {
      final now = DateTime.now();
      final nowKey = _mk(now.year, now.month);
      if (_monthKey != nowKey) {
        _monthKey = nowKey;
        _selectedYear = now.year;
      }
    }
  }

  // ========= range helpers =========
  DateTimeRange _resolveRange() {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day, 23, 59, 59);

    DateTime start;

    switch (_rangePreset) {
      case "month":
        start = DateTime(now.year, now.month - 1, now.day);
        break;
      case "3m":
        start = DateTime(now.year, now.month - 3, now.day);
        break;
      case "6m":
        start = DateTime(now.year, now.month - 6, now.day);
        break;
      case "year":
        start = DateTime(now.year - 1, now.month, now.day);
        break;
      case "custom":
        if (_customRange != null) return _customRange!;
        start = DateTime(now.year, now.month - 1, now.day);
        break;
      default:
        start = DateTime(now.year, now.month - 1, now.day);
    }

    return DateTimeRange(start: start, end: end);
  }

  String _fmtDate(DateTime d) =>
      "${d.year.toString().padLeft(4, "0")}-${d.month.toString().padLeft(2, "0")}-${d.day.toString().padLeft(2, "0")}";

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final initial =
        _customRange ??
        DateTimeRange(start: DateTime(now.year, now.month, 1), end: now);

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1),
      initialDateRange: initial,
    );

    if (picked != null) {
      setState(() {
        _rangePreset = "custom";
        _customRange = picked;
      });
    }
  }

  // ========= firestore paths =========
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

  CollectionReference<Map<String, dynamic>> _paymentsCol(String bookId) =>
      _booksCol().doc(bookId).collection("payments");

  // ========= robust type helpers =========
  double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  String _money(BookModel book, double v) =>
      "${book.currency} ${v.toStringAsFixed(2)}";
  String _line([int n = 44]) => "-" * n;

  /// income/expense detection for ledger
  bool _isIncomeEntry(Map<String, dynamic> r) {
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
      "recieved",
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

  String _feeStatus(Map<String, dynamic> r) {
    final v =
        (r["status"] ??
                r["feeStatus"] ??
                r["paymentStatus"] ??
                r["paidStatus"] ??
                "")
            .toString()
            .trim();
    if (v.isNotEmpty) return v.toUpperCase();

    final paidBool = r["paid"];
    if (paidBool is bool) return paidBool ? "PAID" : "UNPAID";
    return "";
  }

  String _debtDirection(Map<String, dynamic> r) {
    final v =
        (r["direction"] ??
                r["debtType"] ??
                r["debtDirection"] ??
                r["flow"] ??
                "")
            .toString()
            .toLowerCase()
            .trim();

    if (v.isEmpty) {
      final t = (r["entryType"] ?? "").toString().toLowerCase();
      if (t.contains("receive")) return "RECEIVED";
      if (t.contains("gave") || t.contains("give")) return "GAVE";
      return "";
    }
    if (v.contains("receive")) return "RECEIVED";
    if (v.contains("gave") || v.contains("give")) return "GAVE";
    return v.toUpperCase();
  }

  DateTime _readDate(Map<String, dynamic> r) {
    final ts = r["createdAt"];
    if (ts is Timestamp) return ts.toDate();
    final ts2 = r["paidAt"];
    if (ts2 is Timestamp) return ts2.toDate();
    return DateTime.now();
  }

  DateTime _paymentDate(Map<String, dynamic> r) {
    final p = r["paidAt"];
    if (p is Timestamp) return p.toDate();
    final c = r["createdAt"];
    if (c is Timestamp) return c.toDate();
    return DateTime(1970);
  }

  // ========= load dropdown options =========
  Future<void> _loadOptionsForSelectedBook() async {
    if (_selectedBook == null) return;
    final book = _selectedBook!;

    setState(() {
      _loadingOptions = true;
      _memberOptions = [];
      _selectedMember = null;
      _personOptions = [];
      _selectedPerson = null;
      _entryTitleOptions = [];
      _selectedEntryTitle = null;
    });

    try {
      final Set<String> members = {};
      final Set<String> people = {};
      final Set<String> titles = {};

      if (_isRecurring(book)) {
        final snap = await _paymentsCol(book.id).limit(1200).get();
        for (final d in snap.docs) {
          final n = (d.data()["memberName"] ?? "").toString().trim();
          if (n.isNotEmpty) members.add(n);
        }
      } else {
        final snap = await _entriesCol(book.id).limit(2000).get();
        for (final d in snap.docs) {
          final data = d.data();
          final p = (data["personName"] ?? "").toString().trim();
          if (p.isNotEmpty) people.add(p);

          final t = (data["title"] ?? "").toString().trim();
          if (t.isNotEmpty) titles.add(t);
        }
      }

      final memberList = members.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      final peopleList = people.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      final titleList = titles.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

      if (!mounted) return;
      setState(() {
        _memberOptions = memberList;
        _personOptions = peopleList;
        _entryTitleOptions = titleList;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Loading dropdown options failed: $e")),
      );
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  void _onBookChanged(BookModel picked) {
    setState(() {
      _selectedBook = picked;

      _rangePreset = "month";
      _customRange = null;

      _generatedText = "";
      _rows = [];
      _mode = ReportMode.summary;

      _selectedMember = null;
      _selectedPerson = null;
      _selectedEntryTitle = null;
      _keywordCtrl.clear();
    });

    _loadOptionsForSelectedBook();
  }

  // Export PDF + Share
  Future<void> _exportPdfAndShare() async {
    if (_rows.isEmpty || _selectedBook == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Generate a report first.")));
      return;
    }

    final book = _selectedBook!;
    final range = _resolveRange();

    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(18),
        build: (ctx) {
          final title = "Budgetly Report";
          final subtitle =
              "${book.name} • ${(book.type ?? '').toUpperCase()} • ${_fmtDate(range.start)} → ${_fmtDate(range.end)}";

          // Build table headers + rows
          final headers = _isRecurring(book)
              ? ["Date", "Member", "Status", "Amount", "Due"]
              : ["Date", "Person", "Title", "Category", "Type", "Amount"];

          final data = _rows.take(200).map((r) {
            if (_isRecurring(book)) {
              final dt = _paymentDate(r);
              return [
                _fmtDate(dt),
                (r["memberName"] ?? "").toString(),
                (r["status"] ?? "").toString(),
                (r["amount"] ?? "").toString(),
                (r["dueAmount"] ?? "").toString(),
              ];
            } else {
              final dt = _readDate(r);
              return [
                _fmtDate(dt),
                (r["personName"] ?? "").toString(),
                (r["title"] ?? "").toString(),
                (r["category"] ?? "").toString(),
                (r["entryType"] ?? "").toString(),
                (r["amount"] ?? "").toString(),
              ];
            }
          }).toList();

          return [
            pw.Text(
              title,
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.Text(subtitle, style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 12),

            // Report text (nice)
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey900,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Text(
                _generatedText.trim().isEmpty ? "—" : _generatedText,
                style: pw.TextStyle(fontSize: 8, color: PdfColors.white),
              ),
            ),

            pw.SizedBox(height: 12),
            pw.Text(
              "Rows (showing up to 200)",
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),

            pw.Table.fromTextArray(
              headers: headers,
              data: data,
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey300,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellAlignment: pw.Alignment.centerLeft,
              columnWidths: {
                for (int i = 0; i < headers.length; i++)
                  i: const pw.FlexColumnWidth(),
              },
            ),
          ];
        },
      ),
    );

    final bytes = await doc.save();

    final dir = await getTemporaryDirectory();
    final file = File(
      "${dir.path}/budgetly_report_${DateTime.now().millisecondsSinceEpoch}.pdf",
    );
    await file.writeAsBytes(bytes);

    await Share.shareXFiles([XFile(file.path)], text: "Budgetly report (PDF)");
  }

  // Export Excel (.xlsx) + Share
  Future<void> _exportExcelAndShare() async {
    if (_rows.isEmpty || _selectedBook == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Generate a report first.")));
      return;
    }

    final book = _selectedBook!;

    final excel = xl.Excel.createExcel();
    final sheet = excel['Report'];

    // Headers
    final headers = _isRecurring(book)
        ? ["Date", "Member", "Status", "Amount", "Due"]
        : ["Date", "Person", "Title", "Note", "Category", "Type", "Amount"];

    sheet.appendRow(headers.map((e) => xl.TextCellValue(e)).toList());

    // Rows
    for (final r in _rows) {
      if (_isRecurring(book)) {
        final dt = _paymentDate(r);
        sheet.appendRow([
          xl.TextCellValue(_fmtDate(dt)),
          xl.TextCellValue((r["memberName"] ?? "").toString()),
          xl.TextCellValue((r["status"] ?? "").toString()),
          xl.TextCellValue((r["amount"] ?? "").toString()),
          xl.TextCellValue((r["dueAmount"] ?? "").toString()),
        ]);
      } else {
        final dt = _readDate(r);
        sheet.appendRow([
          xl.TextCellValue(_fmtDate(dt)),
          xl.TextCellValue((r["personName"] ?? "").toString()),
          xl.TextCellValue((r["title"] ?? "").toString()),
          xl.TextCellValue((r["note"] ?? "").toString()),
          xl.TextCellValue((r["category"] ?? "").toString()),
          xl.TextCellValue((r["entryType"] ?? "").toString()),
          xl.TextCellValue((r["amount"] ?? "").toString()),
        ]);
      }
    }

    final bytes = excel.encode();
    if (bytes == null) return;

    final dir = await getTemporaryDirectory();
    final file = File(
      "${dir.path}/budgetly_report_${DateTime.now().millisecondsSinceEpoch}.xlsx",
    );
    await file.writeAsBytes(bytes, flush: true);

    await Share.shareXFiles([
      XFile(file.path),
    ], text: "Budgetly report (Excel)");
  }

  // Excel
  // ========= load ledger entries =========
  Future<List<Map<String, dynamic>>> _loadLedgerEntries({
    required String bookId,
    required DateTimeRange range,
    String? person,
    String? keyword,
    String? title,
  }) async {
    Query<Map<String, dynamic>> q = _entriesCol(bookId)
        .where(
          "createdAt",
          isGreaterThanOrEqualTo: Timestamp.fromDate(range.start),
        )
        .where("createdAt", isLessThanOrEqualTo: Timestamp.fromDate(range.end))
        .orderBy("createdAt", descending: true);

    final snap = await q.get();
    final all = snap.docs.map((d) => {"id": d.id, ...d.data()}).toList();

    final p = (person ?? "").trim().toLowerCase();
    final k = (keyword ?? "").trim().toLowerCase();
    final tSel = (title ?? "").trim().toLowerCase();

    return all.where((e) {
      final pn = (e["personName"] ?? "").toString().toLowerCase();
      final note = (e["note"] ?? "").toString().toLowerCase();
      final tt = (e["title"] ?? "").toString().toLowerCase();
      final cat = (e["category"] ?? "").toString().toLowerCase();

      final okP = p.isEmpty || pn.contains(p);
      final okK =
          k.isEmpty || note.contains(k) || tt.contains(k) || cat.contains(k);
      final okT = tSel.isEmpty || tt.contains(tSel);

      return okP && okK && okT;
    }).toList();
  }

  // ========= load recurring payments (range) =========
  Future<List<Map<String, dynamic>>> _loadRecurringPayments({
    required String bookId,
    required DateTimeRange range,
    String? memberName,
  }) async {
    // Primary: paidAt range query (best)
    // Fallback: if index/field missing, we still fetch and filter client-side
    List<Map<String, dynamic>> all = [];

    try {
      Query<Map<String, dynamic>> q = _paymentsCol(bookId)
          .where(
            "paidAt",
            isGreaterThanOrEqualTo: Timestamp.fromDate(range.start),
          )
          .where("paidAt", isLessThanOrEqualTo: Timestamp.fromDate(range.end))
          .orderBy("paidAt", descending: true);

      final snap = await q.get();
      all = snap.docs.map((d) => {"id": d.id, ...d.data()}).toList();
    } catch (_) {
      // Fallback: no paidAt field or missing composite index
      final snap = await _paymentsCol(bookId).limit(3000).get();
      final raw = snap.docs.map((d) => {"id": d.id, ...d.data()}).toList();

      all = raw.where((r) {
        final dt = _paymentDate(r);
        return !dt.isBefore(range.start) && !dt.isAfter(range.end);
      }).toList()..sort((a, b) => _paymentDate(b).compareTo(_paymentDate(a)));
    }

    final m = (memberName ?? "").trim().toLowerCase();
    if (m.isNotEmpty) {
      all = all.where((r) {
        final name = (r["memberName"] ?? "").toString().toLowerCase();
        return name.contains(m);
      }).toList();
    }

    return all;
  }

  // ========= generators =========
  String _buildLedgerStatement({
    required BookModel book,
    required DateTimeRange range,
    required List<Map<String, dynamic>> rows,
    required String title,
  }) {
    double income = 0, expense = 0;

    int paid = 0, unpaid = 0;
    int received = 0, gave = 0;

    for (final r in rows) {
      final amtAbs = _toDouble(r["amount"]).abs();
      final isIncome = _isIncomeEntry(r);

      if (isIncome) {
        income += amtAbs;
      } else {
        expense += amtAbs;
      }

      if (_isFee(book)) {
        final st = _feeStatus(r);
        if (st == "PAID") {
          paid++;
        } else if (st == "UNPAID") {
          unpaid++;
        }
      }

      if (_isDebt(book)) {
        final d = _debtDirection(r);
        if (d == "RECEIVED") received++;
        if (d == "GAVE") gave++;
      }
    }

    final net = income - expense;

    final buf = StringBuffer();
    buf.writeln(_line());
    buf.writeln("   ${title.toUpperCase()}");
    buf.writeln(_line());
    buf.writeln("Book: ${book.name}");
    buf.writeln("Type: ${book.type}");
    buf.writeln("Range: ${_fmtDate(range.start)}  →  ${_fmtDate(range.end)}");
    buf.writeln("Generated: ${_fmtDate(DateTime.now())}");

    if (_selectedPerson != null && _selectedPerson!.trim().isNotEmpty) {
      buf.writeln("Filter Person: $_selectedPerson");
    }
    if (_selectedEntryTitle != null && _selectedEntryTitle!.trim().isNotEmpty) {
      buf.writeln("Filter Title : $_selectedEntryTitle");
    }
    if (_keywordCtrl.text.trim().isNotEmpty) {
      buf.writeln("Keyword      : ${_keywordCtrl.text.trim()}");
    }

    buf.writeln(_line());
    buf.writeln("Income : ${_money(book, income)}");
    buf.writeln("Expense: ${_money(book, expense)}");
    buf.writeln(_line());
    buf.writeln("NET    : ${_money(book, net)}");

    if (_isFee(book)) {
      buf.writeln(_line());
      buf.writeln("FEE STATUS  →  PAID: $paid   UNPAID: $unpaid");
    }
    if (_isDebt(book)) {
      buf.writeln(_line());
      buf.writeln("DEBT FLOW   →  RECEIVED: $received   GAVE: $gave");
    }

    buf.writeln(_line());
    buf.writeln(
      "Entries (latest 12): date | person | title | amount | type | extra",
    );
    buf.writeln(_line());

    final take = rows.take(12).toList();
    for (final r in take) {
      final dt = _readDate(r);
      final amt = _toDouble(r["amount"]).abs();
      final isIncome = _isIncomeEntry(r);
      final entryType = (r["entryType"] ?? r["type"] ?? r["kind"] ?? "")
          .toString();
      final note = (r["note"] ?? "").toString();
      final person = (r["personName"] ?? "-").toString();
      final titleTxt = (r["title"] ?? "-").toString();

      String extra = "";
      if (_isFee(book)) {
        final st = _feeStatus(r);
        if (st.isNotEmpty) extra = st;
      } else if (_isDebt(book)) {
        final d = _debtDirection(r);
        if (d.isNotEmpty) extra = d;
      }

      final typeLabel = entryType.isNotEmpty
          ? entryType
          : (isIncome ? "IN" : "OUT");
      buf.writeln(
        "${_fmtDate(dt)} | $person | $titleTxt | ${amt.toStringAsFixed(2)} | $typeLabel | ${extra.isEmpty ? "-" : extra}",
      );
      if (note.isNotEmpty) buf.writeln("  • $note");
    }

    buf.writeln(_line());
    buf.writeln("Budgetly • Share via WhatsApp");
    buf.writeln(_line());
    return buf.toString();
  }

  String _buildRecurringStatement({
    required BookModel book,
    required DateTimeRange range,
    required List<Map<String, dynamic>> rows,
    required String title,
  }) {
    double collected = 0;
    int paid = 0, partial = 0, discounted = 0, unpaid = 0;

    for (final r in rows) {
      final status = (r["status"] ?? "UNPAID").toString().toUpperCase();
      final amt = _toDouble(r["amount"]).abs();
      collected += amt;

      if (status == "PAID") {
        paid++;
      } else if (status == "PARTIAL") {
        partial++;
      } else if (status == "DISCOUNTED") {
        discounted++;
      } else {
        unpaid++;
      }
    }

    String pad(String s, int w) =>
        s.length >= w ? s.substring(0, w) : s.padRight(w);

    final buf = StringBuffer();
    buf.writeln(_line());
    buf.writeln("📊 ${title.toUpperCase()}");
    buf.writeln(_line());
    buf.writeln("Book      : ${book.name}");
    buf.writeln("Type      : ${(book.type ?? "-").toUpperCase()}");
    buf.writeln(
      "Range     : ${_fmtDate(range.start)} → ${_fmtDate(range.end)}",
    );
    buf.writeln("Generated : ${_fmtDate(DateTime.now())}");
    if (_selectedMember != null && _selectedMember!.trim().isNotEmpty) {
      buf.writeln("Member    : $_selectedMember");
    }
    buf.writeln(_line());
    buf.writeln("Total Collected: ${_money(book, collected)}");
    buf.writeln(
      "Status Counts  : PAID $paid | PARTIAL $partial | DISCOUNT $discounted | UNPAID $unpaid",
    );
    buf.writeln(_line());
    buf.writeln("Latest Payments");
    buf.writeln(_line());
    buf.writeln(
      "${pad("DATE", 12)} | ${pad("NAME", 18)} | ${pad("STATUS", 10)} | AMOUNT",
    );
    buf.writeln(_line());

    for (final r in rows.take(12)) {
      final dt = _paymentDate(r);
      final name = (r["memberName"] ?? "-").toString();
      final status = (r["status"] ?? "UNPAID").toString().toUpperCase();
      final amt = _toDouble(r["amount"]).abs();
      buf.writeln(
        "${pad(_fmtDate(dt), 12)} | ${pad(name, 18)} | ${pad(status, 10)} | ${_money(book, amt)}",
      );
    }

    buf.writeln(_line());
    buf.writeln("Budgetly • Share via WhatsApp");
    buf.writeln(_line());
    return buf.toString();
  }

  // ========= export CSV =========
  Future<File> _writeCsvFile({
    required String filePrefix,
    required List<String> headers,
    required List<List<String>> lines,
  }) async {
    final dir = await getTemporaryDirectory();
    final f = File(
      "${dir.path}/${filePrefix}_${DateTime.now().millisecondsSinceEpoch}.csv",
    );

    String safe(String v) {
      final s = v.replaceAll('"', '""');
      return '"$s"';
    }

    final csv = StringBuffer()..writeln(headers.map(safe).join(","));
    for (final row in lines) {
      csv.writeln(row.map((e) => safe(e)).join(","));
    }

    await f.writeAsString(csv.toString());
    return f;
  }

  Future<void> _exportCsvAndShare() async {
    if (_rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No rows to export. Generate first.")),
      );
      return;
    }
    if (_selectedBook == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Select a book first.")));
      return;
    }

    final book = _selectedBook!;

    if (_isRecurring(book)) {
      const headers = ["date", "memberName", "status", "amount", "dueAmount"];
      final lines = _rows.map((r) {
        final dt = _paymentDate(r);
        final name = (r["memberName"] ?? "").toString();
        final st = (r["status"] ?? "").toString();
        final amount = (r["amount"] ?? "").toString();
        final due = (r["dueAmount"] ?? "").toString();
        return [_fmtDate(dt), name, st, amount, due];
      }).toList();

      final file = await _writeCsvFile(
        filePrefix: "budgetly_recurring_payments",
        headers: headers,
        lines: lines,
      );

      await Share.shareXFiles([
        XFile(file.path),
      ], text: "Budgetly export (Recurring Payments CSV)");
    } else {
      const headers = [
        "date",
        "personName",
        "title",
        "note",
        "category",
        "entryType",
        "amount",
        "feeStatus",
        "debtDirection",
      ];
      final lines = _rows.map((r) {
        final dt = _readDate(r);
        return [
          _fmtDate(dt),
          (r["personName"] ?? "").toString(),
          (r["title"] ?? "").toString(),
          (r["note"] ?? "").toString(),
          (r["category"] ?? "").toString(),
          (r["entryType"] ?? "").toString(),
          (r["amount"] ?? "").toString(),
          _feeStatus(r),
          _debtDirection(r),
        ];
      }).toList();

      final file = await _writeCsvFile(
        filePrefix: "budgetly_ledger_entries",
        headers: headers,
        lines: lines,
      );

      await Share.shareXFiles([
        XFile(file.path),
      ], text: "Budgetly export (Ledger CSV)");
    }
  }

  Future<void> _shareText() async {
    if (_generatedText.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Generate a report first.")));
      return;
    }
    await Share.share(_generatedText);
  }

  // ========= generate =========
  Future<void> _generate() async {
    if (_selectedBook == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Select a book first.")));
      return;
    }
    final book = _selectedBook!;

    setState(() {
      _loading = true;
      _generatedText = "";
      _rows = [];
    });

    try {
      final range = _resolveRange();

      if (_isRecurring(book)) {
        final rows = await _loadRecurringPayments(
          bookId: book.id,
          range: range,
          memberName: _selectedMember,
        );

        final title = switch (_mode) {
          ReportMode.summary => "Recurring Summary",
          ReportMode.miniStatement => "Mini Statement",
          ReportMode.personStatement => "Member Statement",
          ReportMode.entrySearch => "Member Search",
          ReportMode.receipt => "Receipt",
        };

        final text = _buildRecurringStatement(
          book: book,
          range: range,
          rows: rows,
          title: title,
        );

        if (!mounted) return;
        setState(() {
          _rows = rows;
          _generatedText = text;
        });
      } else {
        final rows = await _loadLedgerEntries(
          bookId: book.id,
          range: range,
          person: _selectedPerson,
          keyword: _keywordCtrl.text,
          title: _selectedEntryTitle,
        );

        final title = switch (_mode) {
          ReportMode.summary => "Summary",
          ReportMode.miniStatement => "Mini Statement",
          ReportMode.personStatement => "Person Statement",
          ReportMode.entrySearch => "Entry Search",
          ReportMode.receipt => "Receipt",
        };

        final text = _buildLedgerStatement(
          book: book,
          range: range,
          rows: rows,
          title: title,
        );

        if (!mounted) return;
        setState(() {
          _rows = rows;
          _generatedText = text;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Generate failed: $e")));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ========= build =========
  @override
  Widget build(BuildContext context) {
    final scaffoldKey = GlobalKey<ScaffoldState>();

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
            selected: false,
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

          if (_selectedBook == null && pinned.isNotEmpty) {
            _selectedBook = pinned.first;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _loadOptionsForSelectedBook();
            });
          }

          final isRec = _selectedBook != null && _isRecurring(_selectedBook!);
          final isLed = _selectedBook != null && _isLedger(_selectedBook!);

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              GradientHeader(
                title: "Reports",
                leading: HeaderLeading.menu,
                onLeading: () => scaffoldKey.currentState?.openDrawer(),
                onProfile: () {},
                child: _infoCard(
                  subtitle: isRec
                      ? "Recurring book → range reports (payments)."
                      : "Ledger book → range reports (entries).",
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Report Generator",
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),

                      _label("Book"),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _selectedBook?.id,
                        isExpanded: true,
                        decoration: _inputDec("Select book"),
                        items: pinned
                            .map(
                              (b) => DropdownMenuItem<String>(
                                value: b.id,
                                child: Text(
                                  "${b.name}  •  ${(b.type ?? "").toUpperCase()}",
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (id) {
                          if (id == null) return;
                          final picked = pinned.firstWhere((x) => x.id == id);
                          _onBookChanged(picked);
                        },
                      ),

                      const SizedBox(height: 12),
                      if (_loadingOptions)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 6),
                          child: LinearProgressIndicator(),
                        ),

                      const SizedBox(height: 8),

                      if (_selectedBook != null && !isRec && !isLed)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFF59E0B)),
                          ),
                          child: Text(
                            "Unknown book type: ${_selectedBook!.type}\nReports will try ledger mode.",
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),

                      const SizedBox(height: 12),

                      _label("Report Type"),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _chipMode("Summary", ReportMode.summary),
                          _chipMode("Mini", ReportMode.miniStatement),
                          _chipMode(
                            isRec ? "Member" : "Person",
                            ReportMode.personStatement,
                          ),
                          _chipMode(
                            isRec ? "Member Search" : "Entry Search",
                            ReportMode.entrySearch,
                          ),
                          _chipMode("Receipt", ReportMode.receipt),
                        ],
                      ),

                      const SizedBox(height: 14),

                      _label("Date Range"),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _chipRange("1 Month", "month"),
                          _chipRange("3 Months", "3m"),
                          _chipRange("6 Months", "6m"),
                          _chipRange("Year", "year"),
                          InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: _pickCustomRange,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: _rangePreset == "custom"
                                    ? AppColors.purple.withOpacity(0.12)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: _rangePreset == "custom"
                                      ? AppColors.purple
                                      : AppColors.border,
                                ),
                              ),
                              child: Text(
                                "Custom",
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: _rangePreset == "custom"
                                      ? AppColors.purple
                                      : AppColors.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),
                      Builder(
                        builder: (_) {
                          final range = _resolveRange();
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              "Selected: ${_fmtDate(range.start)} → ${_fmtDate(range.end)}",
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 12),

                      if (isRec) ...[
                        _label("Member (optional)"),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: _selectedMember,
                          isExpanded: true,
                          decoration: _inputDec("Select member (optional)"),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text("All Members"),
                            ),
                            ..._memberOptions.map(
                              (n) => DropdownMenuItem<String>(
                                value: n,
                                child: Text(n, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          ],
                          onChanged: (v) => setState(() => _selectedMember = v),
                        ),

                        const SizedBox(height: 12),

                        // keep month selector (optional UI)
                        _MonthSelector(
                          selected: _monthKey,
                          year: _selectedYear,
                          onToday: _goToCurrentMonth,
                          onYearChanged: (y) =>
                              setState(() => _selectedYear = y),
                          onChanged: (mk) => setState(() {
                            _monthManuallySelected = true;
                            _monthKey = mk;
                          }),
                        ),
                      ] else ...[
                        _label("Filters (optional)"),
                        const SizedBox(height: 8),

                        DropdownButtonFormField<String>(
                          value: _selectedPerson,
                          isExpanded: true,
                          decoration: _inputDec("Select person (optional)"),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text("All People"),
                            ),
                            ..._personOptions.map(
                              (n) => DropdownMenuItem<String>(
                                value: n,
                                child: Text(n, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          ],
                          onChanged: (v) => setState(() => _selectedPerson = v),
                        ),
                        const SizedBox(height: 10),

                        DropdownButtonFormField<String>(
                          value: _selectedEntryTitle,
                          isExpanded: true,
                          decoration: _inputDec(
                            "Select entry title (optional)",
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text("All Titles"),
                            ),
                            ..._entryTitleOptions.map(
                              (t) => DropdownMenuItem<String>(
                                value: t,
                                child: Text(t, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _selectedEntryTitle = v),
                        ),
                        const SizedBox(height: 10),

                        TextField(
                          controller: _keywordCtrl,
                          decoration: _inputDec(
                            "Search keyword (note/title/category)",
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: _primaryBtn(
                        text: _loading ? "Generating..." : "Generate",
                        onTap: _loading ? null : _generate,
                      ),
                    ),
                    const SizedBox(width: 10),
                    _iconBtn(icon: Icons.share_rounded, onTap: _shareText),
                    const SizedBox(width: 10),
                    _iconBtn(
                      icon: Icons.picture_as_pdf_rounded,
                      onTap: _exportPdfAndShare,
                    ),
                    const SizedBox(width: 10),
                    _iconBtn(
                      icon: Icons.table_chart_rounded,
                      onTap: _exportCsvAndShare,
                    ),
                    const SizedBox(width: 10),
                    _iconBtn(
                      icon: Icons.grid_on_rounded,
                      onTap: _exportExcelAndShare,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _resultCard(),
              ),

              const SizedBox(height: 22),
            ],
          );
        },
      ),
    );
  }

  // ========= UI widgets =========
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

  InputDecoration _inputDec(String hint) => InputDecoration(
    hintText: hint,
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: AppColors.purple, width: 1.4),
    ),
  );

  Widget _label(String t) => Text(
    t,
    style: const TextStyle(
      fontWeight: FontWeight.w900,
      color: AppColors.textDark,
    ),
  );

  Widget _chipMode(String title, ReportMode m) {
    final selected = _mode == m;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => setState(() => _mode = m),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.purple.withOpacity(0.12) : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.purple : AppColors.border,
          ),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            color: selected ? AppColors.purple : AppColors.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _chipRange(String title, String v) {
    final selected = _rangePreset == v;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => setState(() => _rangePreset = v),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.purple.withOpacity(0.12) : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.purple : AppColors.border,
          ),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            color: selected ? AppColors.purple : AppColors.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _primaryBtn({required String text, required VoidCallback? onTap}) {
    return SizedBox(
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppColors.gradient,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Center(
              child: Text(
                text,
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
    );
  }

  Widget _iconBtn({required IconData icon, required VoidCallback onTap}) {
    return SizedBox(
      height: 52,
      width: 52,
      child: DecoratedBox(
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
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Icon(icon, color: AppColors.purple),
        ),
      ),
    );
  }

  Widget _resultCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Generated Output",
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_generatedText.trim().isEmpty)
            const Text(
              "Nothing generated yet. Select options and tap Generate.",
              style: TextStyle(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w700,
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0B1220),
                borderRadius: BorderRadius.circular(14),
              ),
              child: SelectableText(
                _generatedText,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: "monospace",
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 10),
          if (_rows.isNotEmpty)
            Text(
              "Rows: ${_rows.length}   •   Export CSV: table icon",
              style: const TextStyle(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

// ========= Month selector =========
class _MonthSelector extends StatelessWidget {
  final String selected;
  final int year;
  final ValueChanged<int> onYearChanged;
  final ValueChanged<String> onChanged;
  final VoidCallback onToday;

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
        InkWell(
          onTap: onToday,
          child: const Text(
            "Today",
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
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
                  mk.split("-")[1],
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
