import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/book_model.dart';

class BooksRepo {
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  BooksRepo({FirebaseAuth? auth, FirebaseFirestore? db})
    : _auth = auth ?? FirebaseAuth.instance,
      _db = db ?? FirebaseFirestore.instance;

  String _uid() {
    final u = _auth.currentUser;
    if (u == null) throw Exception("Not logged in");
    return u.uid;
  }

  CollectionReference<Map<String, dynamic>> _booksRef() {
    return _db.collection("users").doc(_uid()).collection("books");
  }

  // ✅ READ (live stream)
  Stream<List<BookModel>> watchBooks() {
    return _booksRef()
        .orderBy("createdAt", descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(BookModel.fromDoc).toList());
  }

  // ✅ READ ONCE (used for ensureDefaultBooks)
  Future<List<BookModel>> getBooksOnce() async {
    final snap = await _booksRef().get();
    return snap.docs.map(BookModel.fromDoc).toList();
  }

  // ✅ CREATE
  Future<void> createBook({
    required String name,
    required String description,
    required String type,
    required String currency,
    required bool isRecurring,
    Map<String, dynamic>? recurrence,
  }) async {
    await _booksRef().add({
      "name": name,
      "description": description,
      "type": type,
      "currency": currency,
      "isRecurring": isRecurring,
      "recurrence": recurrence,
      "balance": 0.0,
      "createdAt": FieldValue.serverTimestamp(),
      "updatedAt": FieldValue.serverTimestamp(),
    });
  }

  // ✅ UPDATE
  Future<void> updateBook({
    required String bookId,
    required String name,
    required String description,
    required String type,
    required bool isRecurring,
    Map<String, dynamic>? recurrence,
  }) async {
    // ✅ Only block the DEFAULT personal doc
    if (bookId == "personal") {
      throw Exception("Default Personal cannot be updated");
    }

    await _booksRef().doc(bookId).update({
      "name": name,
      "description": description,
      "type": type,
      "isRecurring": isRecurring,
      "recurrence": recurrence,
      "updatedAt": FieldValue.serverTimestamp(),
    });
  }

  // ✅ DELETE
  Future<void> deleteBook(String bookId) async {
    await _booksRef().doc(bookId).delete();
  }

  Future<void> ensureDefaultPersonalBook() async {
    final ref = _booksRef().doc("personal"); // ✅ now valid

    final doc = await ref.get();
    if (doc.exists) return;

    await ref.set({
      "name": "Personal",
      "description": "Default daily income & expenses",
      "type": "personal",
      "currency": "USD",
      "balance": 0.0,
      "isRecurring": false,
      "recurrence": null,
      "locked": true,
      "createdAt": FieldValue.serverTimestamp(),
      "updatedAt": FieldValue.serverTimestamp(),
    });
  }
}
