import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AccountIdentityCache {
  AccountIdentityCache(this._storage, this._key);

  final FlutterSecureStorage _storage;
  final String _key;
  Map<String, dynamic>? _value;
  Map<String, dynamic>? get value => _value;

  Future<void> restore() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['name'] is String &&
          (data['picture'] == null || data['picture'] is String)) {
        _value = data;
      }
    } catch (_) {
      // A missing or unreadable identity can be fetched again.
    }
  }

  Future<void> save({
    required Object? id,
    required String? name,
    required String? picture,
    String? bannerUrl,
  }) async {
    if (name == null || name.isEmpty) return;
    if (_value?['id'] == id &&
        _value?['name'] == name &&
        _value?['picture'] == picture &&
        _value?['bannerUrl'] == bannerUrl) {
      return;
    }
    _value = {
      if (id is int || id is String) 'id': id,
      'name': name,
      'picture': picture,
      if (bannerUrl != null) 'bannerUrl': bannerUrl,
    };
    try {
      await _storage.write(key: _key, value: jsonEncode(_value));
    } catch (_) {
      // Keep the current profile usable if local storage is unavailable.
    }
  }

  Future<void> clear() {
    _value = null;
    return _storage.delete(key: _key);
  }
}
