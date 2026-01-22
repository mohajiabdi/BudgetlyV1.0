import 'package:flutter/material.dart';
import '../data/book_detail_repo.dart';
import '../models/book_entry_model.dart';
import '../models/recurring_models.dart';

class BookDetailProvider extends ChangeNotifier {
  final BookDetailRepo _repo;
  BookDetailProvider(this._repo);

  // Entries
  Stream<List<BookEntryModel>> watchEntries(String bookId) =>
      _repo.watchEntries(bookId);

  Future<void> addEntry({
    required String bookId,
    required double amountSigned,
    required String title,
    required String description,
    required String paidWhere,
    required DateTime createdAt,
  }) => _repo.addEntry(
    bookId: bookId,
    amountSigned: amountSigned,
    title: title,
    description: description,
    paidWhere: paidWhere,
    createdAt: createdAt,
  );

  Future<void> updateEntry({
    required String bookId,
    required String entryId,
    required double amountSigned,
    required String title,
    required String description,
    required String paidWhere,
    required DateTime createdAt,
  }) => _repo.updateEntry(
    bookId: bookId,
    entryId: entryId,
    amountSigned: amountSigned,
    title: title,
    description: description,
    paidWhere: paidWhere,
    createdAt: createdAt,
  );

  Future<void> deleteEntry({required String bookId, required String entryId}) =>
      _repo.deleteEntry(bookId: bookId, entryId: entryId);

  // Members
  Stream<List<MemberModel>> watchMembers(String bookId) =>
      _repo.watchMembers(bookId);

  Future<void> addMember({
    required String bookId,
    required String name,
    required String note,
  }) => _repo.addMember(bookId: bookId, name: name, note: note);

  Future<void> updateMember({
    required String bookId,
    required String memberId,
    required String name,
    required String note,
    required bool active,
  }) => _repo.updateMember(
    bookId: bookId,
    memberId: memberId,
    name: name,
    note: note,
    active: active,
  );

  Future<void> deleteMember({
    required String bookId,
    required String memberId,
  }) => _repo.deleteMember(bookId: bookId, memberId: memberId);

  // Payments
  Stream<List<PaymentModel>> watchPaymentsForMonth({
    required String bookId,
    required String monthKey,
  }) => _repo.watchPaymentsForMonth(bookId: bookId, monthKey: monthKey);

  Future<void> setPayment({
    required String bookId,
    required String monthKey,
    required String memberId,
    required bool paid,
    required double amount,
    required String method,
  }) => _repo.setPayment(
    bookId: bookId,
    monthKey: monthKey,
    memberId: memberId,
    paid: paid,
    amount: amount,
    method: method,
  );
}
