import 'package:cloud_firestore/cloud_firestore.dart';

class MemberModel {
  final String id;
  final String name;
  final String note;
  final bool active;
  final DateTime createdAt;

  const MemberModel({
    required this.id,
    required this.name,
    required this.note,
    required this.active,
    required this.createdAt,
  });

  factory MemberModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final ts = d["createdAt"] as Timestamp?;
    return MemberModel(
      id: doc.id,
      name: (d["name"] ?? "").toString(),
      note: (d["note"] ?? "").toString(),
      active: (d["active"] ?? true) == true,
      createdAt: ts?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class PaymentModel {
  final String id;
  final String monthKey;
  final String memberId;
  final bool paid;
  final double amount;
  final String method;
  final DateTime? paidAt;

  const PaymentModel({
    required this.id,
    required this.monthKey,
    required this.memberId,
    required this.paid,
    required this.amount,
    required this.method,
    required this.paidAt,
  });

  factory PaymentModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    DateTime? _ts(dynamic v) => v is Timestamp ? v.toDate() : null;

    return PaymentModel(
      id: doc.id,
      monthKey: (d["monthKey"] ?? "").toString(),
      memberId: (d["memberId"] ?? "").toString(),
      paid: (d["paid"] ?? false) == true,
      amount: (d["amount"] is num) ? (d["amount"] as num).toDouble() : 0.0,
      method: (d["method"] ?? "Cash").toString(),
      paidAt: _ts(d["paidAt"]),
    );
  }
}
