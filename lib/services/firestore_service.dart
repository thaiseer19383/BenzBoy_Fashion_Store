import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product_model.dart';
import '../providers/cart_provider.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ─── User Data ─────────────────────────────────────────────────────────────
  Future<void> saveUserData({
    required String userId,
    required String name,
    required String email,
    required String phone,
  }) async {
    await _db.collection('users').doc(userId).set({
      'uid': userId,
      'name': name,
      'email': email,
      'phone': phone,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<DocumentSnapshot> getUserData(String userId) {
    return _db.collection('users').doc(userId).snapshots();
  }

  // ─── Products ──────────────────────────────────────────────────────────────
  Stream<List<Product>> getProducts() {
    return _db.collection('products').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        // Fallback injection in case document ID isn't stored inside the map fields
        if (data['id'] == null) data['id'] = doc.id;
        return Product.fromMap(data);
      }).toList();
    });
  }

  // ─── Cart ──────────────────────────────────────────────────────────────────
  Stream<List<CartItem>> getCart(String userId) {
    return _db
        .collection('users')
        .doc(userId)
        .collection('cart')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return CartItem.fromMap(doc.data(), doc.id);
      }).toList();
    });
  }

  Future<void> addToCart(
      String userId, Product product, String size, String color) async {
    final docId = '${product.id}_${size}_$color';
    final docRef =
        _db.collection('users').doc(userId).collection('cart').doc(docId);

    final doc = await docRef.get();
    if (doc.exists) {
      await docRef.update({'quantity': FieldValue.increment(1)});
    } else {
      await docRef.set({
        'product': product.toMap(),
        'quantity': 1,
        'selectedSize': size,
        'selectedColor': color,
      });
    }
  }

  Future<void> removeFromCart(String userId, String cartItemId) async {
    await _db
        .collection('users')
        .doc(userId)
        .collection('cart')
        .doc(cartItemId)
        .delete();
  }

  Future<void> updateCartItemQuantity(
      String userId, String cartItemId, int quantity) async {
    await _db
        .collection('users')
        .doc(userId)
        .collection('cart')
        .doc(cartItemId)
        .update({'quantity': quantity});
  }

  Future<void> clearCart(String userId) async {
    final cartRef = _db.collection('users').doc(userId).collection('cart');
    final snapshot = await cartRef.get();
    final batch = _db.batch();
    for (var doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  // ─── Orders (Optimized via Atomic Batch Transactions) ──────────────────────

  /// Performs order creation and clears out the user's shopping cart simultaneously
  /// to eliminate potential database synchronization dropouts.
  Future<void> checkoutOrder({
    required String userId,
    required String name,
    required String email,
    required String phone,
    required String address,
    required String deliveryMethod,
    required String paymentMethod,
    required List<CartItem> cartItems,
    required double total,
  }) async {
    final batch = _db.batch();

    // Generate new unique order document reference path
    final orderRef =
        _db.collection('users').doc(userId).collection('orders').doc();

    // Map data to preserve absolute structural composition across instances
    final itemsList = cartItems.map((item) {
      final map = item.toMap();
      // Ensure the deep map includes explicit property fields needed during checkout lookups
      if (!map.containsKey('id')) map['id'] = item.id;
      return map;
    }).toList();

    // Stage order initialization parameters
    batch.set(orderRef, {
      'id': orderRef.id,
      'userId': userId,
      'name': name,
      'email': email,
      'phone': phone,
      'address': address,
      'deliveryMethod': deliveryMethod,
      'paymentMethod': paymentMethod,
      'items': itemsList,
      'total': total,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Stage current shopping cart collection deletion documents into the same batch
    final cartSnapshot =
        await _db.collection('users').doc(userId).collection('cart').get();
    for (var doc in cartSnapshot.docs) {
      batch.delete(doc.reference);
    }

    // Atomically execute across Firestore cloud structures
    await batch.commit();
  }

  Stream<List<Map<String, dynamic>>> getUserOrders(String userId) {
    // Note: Ensure you follow the URL generated in your console logs
    // to build the required index for tracking multi-layered child streams!
    return _db
        .collection('users')
        .doc(userId)
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        if (data['id'] == null) data['id'] = doc.id;
        return data;
      }).toList();
    });
  }
}
