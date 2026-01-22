import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/ledger_entry_model.dart';

class LedgerProvider extends ChangeNotifier {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get _uid {
    final u = _auth.currentUser;
    if (u == null) throw Exception("User not logged in");
    return u.uid;
  }

  CollectionReference<Map<String, dynamic>> _booksCol() {
    return _db.collection("users").doc(_uid).collection("books");
  }

  CollectionReference<Map<String, dynamic>> _entriesCol(String bookId) {
    return _booksCol().doc(bookId).collection("entries");
  }

  Stream<List<LedgerEntryModel>> watchEntries(String bookId) {
    return _entriesCol(bookId)
        .orderBy("createdAt", descending: true) // ✅ safer than entryDate
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => LedgerEntryModel.fromDoc(bookId, d))
              .toList(),
        );
  }

  Future<void> addEntry({
    required String bookId,
    required String title,
    required String note,
    required String category,
    required String entryType, // in/out
    required double amount,
    required DateTime entryDate,
  }) async {
    if (amount <= 0) throw Exception("Amount must be > 0");
    if (entryType != "in" && entryType != "out")
      throw Exception("Invalid entryType");

    final monthKey = LedgerEntryModel.buildMonthKey(entryDate);
    final now = DateTime.now();

    final bookRef = _booksCol().doc(bookId);
    final entryRef = _entriesCol(bookId).doc();

    await _db.runTransaction((tx) async {
      final bookSnap = await tx.get(bookRef);
      if (!bookSnap.exists) throw Exception("Book not found");

      final bookData = bookSnap.data() as Map<String, dynamic>;
      final currentBalance = ((bookData["balance"] is num)
          ? (bookData["balance"] as num).toDouble()
          : 0.0);

      final delta = (entryType == "in") ? amount : -amount;
      final newBalance = currentBalance + delta;

      // create entry
      tx.set(entryRef, {
        "title": title,
        "note": note,
        "category": category,
        "entryType": entryType,
        "amount": amount,
        "entryDate": Timestamp.fromDate(entryDate),
        "monthKey": monthKey,
        "createdAt": Timestamp.fromDate(now),
      });

      // update book balance
      tx.update(bookRef, {
        "balance": newBalance,
        "updatedAt": Timestamp.fromDate(now),
      });
    });
  }

  Future<void> updateEntry({
    required String bookId,
    required String entryId,
    required String title,
    required String note,
    required String category,
    required String entryType, // in/out
    required double amount,
    required DateTime entryDate,
  }) async {
    if (amount <= 0) throw Exception("Amount must be > 0");
    if (entryType != "in" && entryType != "out") {
      throw Exception("Invalid entryType");
    }

    final bookRef = _booksCol().doc(bookId);
    final entryRef = _entriesCol(bookId).doc(entryId);
    final now = DateTime.now();

    await _db.runTransaction((tx) async {
      final bookSnap = await tx.get(bookRef);
      final entrySnap = await tx.get(entryRef);

      if (!bookSnap.exists) throw Exception("Book not found");
      if (!entrySnap.exists) throw Exception("Entry not found");

      final bookData = bookSnap.data() as Map<String, dynamic>;
      final oldData = entrySnap.data() as Map<String, dynamic>;

      final currentBalance = ((bookData["balance"] is num)
          ? (bookData["balance"] as num).toDouble()
          : 0.0);

      // OLD entry values
      final oldAmount = ((oldData["amount"] is num)
          ? (oldData["amount"] as num).toDouble()
          : 0.0);
      final oldType = (oldData["entryType"] ?? "in").toString();

      // Reverse old effect
      final oldDelta = (oldType == "in") ? -oldAmount : oldAmount;

      // Apply new effect
      final newDelta = (entryType == "in") ? amount : -amount;

      final newBalance = currentBalance + oldDelta + newDelta;

      final monthKey = LedgerEntryModel.buildMonthKey(entryDate);

      // Update entry
      tx.update(entryRef, {
        "title": title,
        "note": note,
        "category": category,
        "entryType": entryType,
        "amount": amount,
        "entryDate": Timestamp.fromDate(entryDate),
        "monthKey": monthKey,
        "updatedAt": Timestamp.fromDate(now),
      });

      // Update book balance
      tx.update(bookRef, {
        "balance": newBalance,
        "updatedAt": Timestamp.fromDate(now),
      });
    });
  }

  Future<void> deleteEntry({
    required String bookId,
    required LedgerEntryModel entry,
  }) async {
    final bookRef = _booksCol().doc(bookId);
    final entryRef = _entriesCol(bookId).doc(entry.id);

    await _db.runTransaction((tx) async {
      final bookSnap = await tx.get(bookRef);
      final entrySnap = await tx.get(entryRef);

      if (!bookSnap.exists) throw Exception("Book not found");
      if (!entrySnap.exists) return;

      final bookData = bookSnap.data() as Map<String, dynamic>;
      final currentBalance = ((bookData["balance"] is num)
          ? (bookData["balance"] as num).toDouble()
          : 0.0);

      // reverse effect
      final delta = (entry.entryType == "in") ? -entry.amount : entry.amount;
      final newBalance = currentBalance + delta;

      tx.delete(entryRef);
      tx.update(bookRef, {
        "balance": newBalance,
        "updatedAt": Timestamp.fromDate(DateTime.now()),
      });
    });
  }
}
