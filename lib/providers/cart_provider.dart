import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/product_model.dart';
import '../services/firestore_service.dart';

class CartItem {
  /// Firestore document ID — empty string for local-only items.
  final String id;
  final Product product;
  int quantity;
  String selectedSize;
  String selectedColor;

  CartItem({
    this.id = '',
    required this.product,
    required this.quantity,
    required this.selectedSize,
    required this.selectedColor,
  });

  // ── Serialization ──────────────────────────────────────────────────────────

  factory CartItem.fromMap(Map<String, dynamic> map, String docId) {
    return CartItem(
      id: docId,
      product: Product.fromMap(Map<String, dynamic>.from(map['product'] ?? {})),
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      selectedSize: map['selectedSize']?.toString() ?? '',
      selectedColor: map['selectedColor']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'product': product.toMap(),
        'quantity': quantity,
        'selectedSize': selectedSize,
        'selectedColor': selectedColor,
      };
}

// ── CartProvider ───────────────────────────────────────────────────────────

class CartProvider extends ChangeNotifier {
  final List<CartItem> _cartItems = [];
  final FirestoreService _firestoreService = FirestoreService();

  List<CartItem> get cartItems => _cartItems;

  int get cartCount {
    int count = 0;
    for (var item in _cartItems) {
      count += item.quantity;
    }
    return count;
  }

  double get subtotal {
    double total = 0;
    for (var item in _cartItems) {
      total += item.product.price * item.quantity;
    }
    return total;
  }

  double get shippingCost => 5.00;
  double get tax => subtotal * 0.1;
  double get total => subtotal + shippingCost + tax;

  String? get _userId => FirebaseAuth.instance.currentUser?.uid;

  // ── Firestore Sync ─────────────────────────────────────────────────────────

  /// Call once after login to stream the user's saved cart from Firestore.
  void listenToCart() {
    final uid = _userId;
    if (uid == null) return;

    _firestoreService.getCart(uid).listen((items) {
      _cartItems
        ..clear()
        ..addAll(items);
      notifyListeners();
    });
  }

  // ── Mutations ──────────────────────────────────────────────────────────────

  Future<void> addToCart(Product product, String size, String color) async {
    final existingIndex = _cartItems.indexWhere(
      (item) =>
          item.product.id == product.id &&
          item.selectedSize == size &&
          item.selectedColor == color,
    );

    if (existingIndex >= 0) {
      _cartItems[existingIndex].quantity++;
    } else {
      _cartItems.add(CartItem(
        product: product,
        quantity: 1,
        selectedSize: size,
        selectedColor: color,
      ));
    }
    notifyListeners();

    // Persist to Firestore if signed in
    final uid = _userId;
    if (uid != null) {
      await _firestoreService.addToCart(uid, product, size, color);
    }
  }

  Future<void> removeFromCart(int index) async {
    final item = _cartItems[index];
    _cartItems.removeAt(index);
    notifyListeners();

    final uid = _userId;
    if (uid != null && item.id.isNotEmpty) {
      await _firestoreService.removeFromCart(uid, item.id);
    }
  }

  Future<void> updateQuantity(int index, int quantity) async {
    if (quantity > 0) {
      _cartItems[index].quantity = quantity;
      notifyListeners();

      final uid = _userId;
      final item = _cartItems[index];
      if (uid != null && item.id.isNotEmpty) {
        await _firestoreService.updateCartItemQuantity(uid, item.id, quantity);
      }
    }
  }

  Future<void> clearCart() async {
    _cartItems.clear();
    notifyListeners();

    final uid = _userId;
    if (uid != null) {
      await _firestoreService.clearCart(uid);
    }
  }
}
