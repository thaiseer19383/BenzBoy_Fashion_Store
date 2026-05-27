import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product_model.dart';

/// Data migration: uploads all sample products to Firestore 'products' collection
/// Call this function once from main.dart, then comment it out after running
Future<void> migrateProductsToFirestore() async {
  final db = FirebaseFirestore.instance;
  final batch = db.batch();
  int uploadedCount = 0;

  for (var product in sampleProducts) {
    final docRef = db.collection('products').doc(product.id);
    batch.set(docRef, product.toMap());
    uploadedCount++;
  }

  await batch.commit();
  print('✅ Migration complete: Uploaded $uploadedCount products to Firestore');
}
