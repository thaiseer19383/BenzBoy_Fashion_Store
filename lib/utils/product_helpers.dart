import 'package:flutter/material.dart';
import '../models/product_model.dart';

/// Returns the asset image path for a product, using a consistent index base.
/// All pages (ShopPage, CartPage, ProductDetailsPage) must use this function
/// to ensure the same image appears everywhere for the same product.
String getProductImagePath(String productId) {
  final index = sampleProducts.indexWhere((p) => p.id == productId);
  if (index != -1) {
    return 'assets/images/${index + 1}.jpg'; // images start at 1.jpg
  }
  return 'assets/images/1.jpg'; // fallback
}

/// Returns a representative icon for a product category.
IconData getIconForCategory(String category) {
  switch (category) {
    case 'Shoes':
      return Icons.shopping_bag;
    case 'Dresses':
      return Icons.checkroom;
    case 'Jackets':
      return Icons.ac_unit;
    case 'Jeans':
      return Icons.style;
    default:
      return Icons.shopping_bag;
  }
}
