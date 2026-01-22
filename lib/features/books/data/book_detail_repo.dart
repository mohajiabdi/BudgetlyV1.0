import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/book_entry_model.dart';
import '../models/recurring_models.dart';

class BookDetailRepo {
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  BookDetailRepo({FirebaseAuth? auth, FirebaseFirestore? db})
    : _auth = auth ?? FirebaseAuth.instance,
      _db = db ?? FirebaseFirestore.instance;

  String _uid() {
    final u = _auth.currentUser;
    if (u == null) throw Exception("Not logged in");
    return u.uid;
  }

  CollectionReference<Map<String, dynamic>> _bookRef(String bookId) {
    return _db
        .collection("users")
        .doc(_uid())
        .collection("books")
        .doc(bookId)
        .collection("_");
  }

  CollectionReference<Map<String, dynamic>> _entriesRef(String bookId) {
    return _db
        .collection("users")
        .doc(_uid())
        .collection("books")
        .doc(bookId)
        .collection("entries");
  }

  CollectionReference<Map<String, dynamic>> _membersRef(String bookId) {
    return _db
        .collection("users")
        .doc(_uid())
        .collection("books")
        .doc(bookId)
        .collection("members");
  }

  CollectionReference<Map<String, dynamic>> _paymentsRef(String bookId) {
    return _db
        .collection("users")
        .doc(_uid())
        .collection("books")
        .doc(bookId)
        .collection("payments");
  }

  // ---------------- Entries ----------------
  Stream<List<BookEntryModel>> watchEntries(String bookId) {
    return _entriesRef(bookId)
        .orderBy("createdAt", descending: true)
        .snapshots()
        .map((s) => s.docs.map(BookEntryModel.fromDoc).toList());
  }

  Future<void> addEntry({
    required String bookId,
    required double amountSigned,
    required String title,
    required String description,
    required String paidWhere,
    required DateTime createdAt,
  }) async {
    await _entriesRef(bookId).add({
      "amount": amountSigned,
      "title": title,
      "description": description,
      "paidWhere": paidWhere,
      "createdAt": Timestamp.fromDate(createdAt),
    });
  }

  Future<void> updateEntry({
    required String bookId,
    required String entryId,
    required double amountSigned,
    required String title,
    required String description,
    required String paidWhere,
    required DateTime createdAt,
  }) async {
    await _entriesRef(bookId).doc(entryId).update({
      "amount": amountSigned,
      "title": title,
      "description": description,
      "paidWhere": paidWhere,
      "createdAt": Timestamp.fromDate(createdAt),
    });
  }

  Future<void> deleteEntry({
    required String bookId,
    required String entryId,
  }) async {
    await _entriesRef(bookId).doc(entryId).delete();
  }

  // ---------------- Members (Recurring) ----------------
  Stream<List<MemberModel>> watchMembers(String bookId) {
    return _membersRef(bookId)
        .orderBy("createdAt", descending: false)
        .snapshots()
        .map((s) => s.docs.map(MemberModel.fromDoc).toList());
  }

  Future<void> addMember({
    required String bookId,
    required String name,
    required String note,
  }) async {
    await _membersRef(bookId).add({
      "name": name,
      "note": note,
      "active": true,
      "createdAt": FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateMember({
    required String bookId,
    required String memberId,
    required String name,
    required String note,
    required bool active,
  }) async {
    await _membersRef(
      bookId,
    ).doc(memberId).update({"name": name, "note": note, "active": active});
  }

  Future<void> deleteMember({
    required String bookId,
    required String memberId,
  }) async {
    await _membersRef(bookId).doc(memberId).delete();
  }

  // ---------------- Payments (Recurring) ----------------
  Stream<List<PaymentModel>> watchPaymentsForMonth({
    required String bookId,
    required String monthKey,
  }) {
    return _paymentsRef(bookId)
        .where("monthKey", isEqualTo: monthKey)
        .snapshots()
        .map((s) => s.docs.map(PaymentModel.fromDoc).toList());
  }

  Future<void> setPayment({
    required String bookId,
    required String monthKey,
    required String memberId,
    required bool paid,
    required double amount,
    required String method,
  }) async {
    final id = "${monthKey}_$memberId";
    await _paymentsRef(bookId).doc(id).set({
      "monthKey": monthKey,
      "memberId": memberId,
      "paid": paid,
      "amount": amount,
      "method": method,
      "paidAt": paid ? FieldValue.serverTimestamp() : null,
      "updatedAt": FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
