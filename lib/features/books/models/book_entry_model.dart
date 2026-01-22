import 'package:cloud_firestore/cloud_firestore.dart';

class BookEntryModel {
  final String id;
  final double amount; // + income, - expense
  final String title;
  final String description;
  final String paidWhere;
  final DateTime createdAt;

  const BookEntryModel({
    required this.id,
    required this.amount,
    required this.title,
    required this.description,
    required this.paidWhere,
    required this.createdAt,
  });

  factory BookEntryModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final ts = d["createdAt"] as Timestamp?;
    return BookEntryModel(
      id: doc.id,
      amount: (d["amount"] is num) ? (d["amount"] as num).toDouble() : 0.0,
      title: (d["title"] ?? "").toString(),
      description: (d["description"] ?? "").toString(),
      paidWhere: (d["paidWhere"] ?? "").toString(),
      createdAt: ts?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
