import 'package:cloud_firestore/cloud_firestore.dart';

class BookModel {
  final String id;
  final String name;
  final String description;
  final String type; // "personal" | "debt" | "fee" | "recurring"
  final String currency; // "USD" etc
  final bool isRecurring;
  final Map<String, dynamic>? recurrence;
  final double balance;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const BookModel({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    required this.currency,
    required this.isRecurring,
    required this.recurrence,
    required this.balance,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BookModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};

    DateTime? _tsToDate(dynamic v) {
      if (v is Timestamp) return v.toDate();
      return null;
    }

    double _toDouble(dynamic v) {
      if (v is num) return v.toDouble();
      return 0.0;
    }

    return BookModel(
      id: doc.id,
      name: (d["name"] ?? "").toString(),
      description: (d["description"] ?? "").toString(),
      type: (d["type"] ?? "personal").toString(),
      currency: (d["currency"] ?? "USD").toString(),
      isRecurring: (d["isRecurring"] ?? false) == true,
      recurrence: (d["recurrence"] is Map)
          ? Map<String, dynamic>.from(d["recurrence"])
          : null,
      balance: _toDouble(d["balance"]),
      createdAt: _tsToDate(d["createdAt"]),
      updatedAt: _tsToDate(d["updatedAt"]),
    );
  }

  Map<String, dynamic> toMapForCreate() {
    return {
      "name": name,
      "description": description,
      "type": type,
      "currency": currency,
      "isRecurring": isRecurring,
      "recurrence": recurrence,
      "balance": balance,
      "createdAt": FieldValue.serverTimestamp(),
      "updatedAt": FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toMapForUpdate() {
    return {
      "name": name,
      "description": description,
      "type": type,
      "isRecurring": isRecurring,
      "recurrence": recurrence,
      "updatedAt": FieldValue.serverTimestamp(),
    };
  }
}
