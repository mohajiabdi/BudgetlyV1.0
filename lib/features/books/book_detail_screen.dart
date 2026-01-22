import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/gradient_header.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'models/book_model.dart';

import './view/personal_ledger_view.dart';
import './view/debt_book_view.dart';
import './view/fee_book_view.dart';
import './view/recurring_book_view.dart';

class BookDetailScreen extends StatelessWidget {
  final BookModel book;
  const BookDetailScreen({super.key, required this.book});

  @override
  Widget build(BuildContext context) {
    final Widget body = switch (book.type) {
      "personal" => PersonalLedgerView(book: book),
      "debt" => DebtBookView(book: book),
      "fee" => FeeBookView(book: book),
      "recurring" => RecurringBookView(book: book),
      _ => _UnknownBookView(book: book),
    };

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          GradientHeader(
            title: book.name,
            leading: HeaderLeading.back,
            onLeading: () => Navigator.pop(context),
            onProfile: () {},
            child: _TopSummary(book: book),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _TopSummary extends StatelessWidget {
  final BookModel book;
  const _TopSummary({required this.book});

  @override
  Widget build(BuildContext context) {
    // 🔹 NON-RECURRING → keep old behavior
    if (book.type != "recurring" && !book.isRecurring) {
      return _staticSummary();
    }

    // 🔹 RECURRING → live total from payments
    return _recurringSummary();
  }

  Widget _staticSummary() {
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
            book.type.toUpperCase(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "${book.currency} ${book.balance.toStringAsFixed(2)}",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _recurringSummary() {
    return StreamBuilder<double>(
      stream: _watchTotalIncome(),
      builder: (context, snap) {
        final total = snap.data ?? 0.0;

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
              const Text(
                "RECURRING",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "${book.currency} ${total.toStringAsFixed(0)}",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// 🔽 helper stream (same logic you already use below)
  Stream<double> _watchTotalIncome() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Stream.empty();

    return FirebaseFirestore.instance
        .collection("users")
        .doc(uid)
        .collection("books")
        .doc(book.id)
        .collection("payments")
        .snapshots()
        .map((snap) {
          double sum = 0;
          for (final d in snap.docs) {
            final v = d.data()["amount"];
            if (v is num) sum += v.toDouble();
          }
          return sum;
        });
  }
}

class _UnknownBookView extends StatelessWidget {
  final BookModel book;
  const _UnknownBookView({required this.book});

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text("Unknown book type"));
  }
}
