import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../models/trip.dart';

/// Where trips, collections and prices come from.
abstract interface class CatalogRepository {
  Future<Catalog> load();
}

/// The catalog bundled with the app. Used in demo mode, and as the fallback
/// when Firestore has not been seeded or can't be reached.
class AssetCatalogRepository implements CatalogRepository {
  const AssetCatalogRepository({this.path = 'assets/data/catalog.json', this.bundle});

  final String path;
  final AssetBundle? bundle;

  @override
  Future<Catalog> load() async {
    final raw = await (bundle ?? rootBundle).loadString(path);
    return Catalog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
}
