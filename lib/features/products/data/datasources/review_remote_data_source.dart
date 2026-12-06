import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../../core/config/backend_config.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/firebase/firebase_bootstrap.dart';

class ProductReview {
  final String userId;
  final String userName;
  final double rating;
  final String comment;
  final DateTime createdAt;

  const ProductReview({
    required this.userId,
    required this.userName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  factory ProductReview.fromMap(Map<String, dynamic> map) {
    final rawTs = map['createdAt'];
    final date = rawTs is Timestamp ? rawTs.toDate() : DateTime.now();
    return ProductReview(
      userId: (map['userId'] as String?) ?? '',
      userName: (map['userName'] as String?) ?? 'Shopper',
      rating: (map['rating'] as num?)?.toDouble() ?? 5.0,
      comment: (map['comment'] as String?) ?? '',
      createdAt: date,
    );
  }
}

class ReviewRemoteDataSource {
  Stream<List<ProductReview>> watchReviews(int productId) {
    if (!FirebaseBootstrap.isReady) {
      return Stream.value([]);
    }
    return FirebaseFirestore.instance
        .collection('products')
        .doc('$productId')
        .collection('reviews')
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map((d) => ProductReview.fromMap(d.data())).toList(),
        );
  }

  Future<void> submitReview({
    required int productId,
    required int rating,
    required String comment,
  }) async {
    if (!FirebaseBootstrap.isReady) {
      throw Exception('Connect Firebase first to post reviews.');
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Please sign in first.');
    }

    if (!BackendConfig.hasServer) {
      throw Exception('Configure BACKEND_URL to submit reviews.');
    }
    final token = await user.getIdToken();
    final response = await http.post(
      BackendConfig.endpoint('/api/products/review'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'productId': productId,
        'rating': rating,
        'comment': comment.trim(),
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(data['error'] ?? 'Could not save review.');
    }
  }
}
