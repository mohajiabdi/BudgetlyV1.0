import 'package:cloud_firestore/cloud_firestore.dart';

class LedgerEntryModel {
  final String id;
  final String bookId;

  final String title; // e.g. "Lunch", "Salary", "Ali paid"
  final String note;
  final String category; // e.g. Food, Transport, Salary
  final String entryType; // "in" or "out"
  final double amount;

  final DateTime entryDate; // date user chose
  final String monthKey; // "YYYY-MM" derived from entryDate

  final DateTime createdAt;

  LedgerEntryModel({
    required this.id,
    required this.bookId,
    required this.title,
    required this.note,
    required this.category,
    required this.entryType,
    required this.amount,
    required this.entryDate,
    required this.monthKey,
    required this.createdAt,
  });

  static String buildMonthKey(DateTime d) {
    final mm = d.month.toString().padLeft(2, '0');
    return "${d.year}-$mm";
  }

  factory LedgerEntryModel.fromDoc(String bookId, DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>? ?? {});

    DateTime _toDate(dynamic v) {
      if (v is Timestamp) return v.toDate();
      if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
      return DateTime.now();
    }

    final entryDate = _toDate(data["entryDate"]);
    final createdAt = _toDate(data["createdAt"]);

    // monthKey could be missing or wrong type
    String mk;
    final mkRaw = data["monthKey"];
    if (mkRaw is String && mkRaw.contains("-")) {
      mk = mkRaw;
    } else {
      mk = buildMonthKey(entryDate);
    }

    return LedgerEntryModel(
      id: doc.id,
      bookId: bookId,
      title: (data["title"] ?? "").toString(),
      note: (data["note"] ?? "").toString(),
      category: (data["category"] ?? "General").toString(),
      entryType: (data["entryType"] ?? "in").toString(),
      amount: (data["amount"] is num)
          ? (data["amount"] as num).toDouble()
          : 0.0,
      entryDate: entryDate,
      monthKey: mk,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      "title": title,
      "note": note,
      "category": category,
      "entryType": entryType, // in/out
      "amount": amount,
      "entryDate": Timestamp.fromDate(entryDate),
      "monthKey": monthKey,
      "createdAt": Timestamp.fromDate(createdAt),
    };
  }
}
