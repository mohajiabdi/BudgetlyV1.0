import 'package:flutter/material.dart';
import '../data/books_repo.dart';
import '../models/book_model.dart';

class BooksProvider extends ChangeNotifier {
  final BooksRepo _repo;
  BooksProvider(this._repo);

  Stream<List<BookModel>> watchBooks() => _repo.watchBooks();

  Future<void> createBook({
    required String name,
    required String description,
    required String type,
    required String currency,
    required bool isRecurring,
    Map<String, dynamic>? recurrence,
  }) {
    return _repo.createBook(
      name: name,
      description: description,
      type: type,
      currency: currency,
      isRecurring: isRecurring,
      recurrence: recurrence,
    );
  }

  Future<void> updateBook({
    required String bookId,
    required String name,
    required String description,
    required String type,
    required bool isRecurring,
    Map<String, dynamic>? recurrence,
  }) {
    // ✅ Only block DEFAULT personal doc
    if (bookId == "personal") {
      throw Exception("Default Personal book cannot be edited.");
    }
    // final doc = await _booksRef().doc(bookId).get();
    // final locked = (doc.data()?["locked"] == true);
    // if (locked) throw Exception("This book is locked.");

    return _repo.updateBook(
      bookId: bookId,
      name: name,
      description: description,
      type: type,
      isRecurring: isRecurring,
      recurrence: recurrence,
    );
  }

  Future<void> deleteBook(String bookId) {
    if (bookId == "personal") {
      throw Exception("Default Personal book cannot be deleted.");
    }

    return _repo.deleteBook(bookId);
  }

  /// ✅ Creates default books safely (no duplicates).
  /// Your rule: personal book should exist for every user.
  Future<void> ensureDefaultBooks() async {
    await _repo.ensureDefaultPersonalBook(); // only this
  }

  Future<void> ensureDefaultPersonalBook() async {
    await _repo.ensureDefaultPersonalBook();
  }
}
