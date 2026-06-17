import 'package:flutter/material.dart';
import '../models/models.dart';
import 'api_service.dart';

class AuthProvider extends ChangeNotifier {
  User? _user;
  bool _loading = false;
  String? _error;

  User? get user => _user;
  bool get loading => _loading;
  String? get error => _error;
  bool get isLoggedIn => _user != null;

  Future<bool> tryRestoreSession() async {
    final token = await ApiService.getToken();
    if (token == null) return false;
    try {
      _user = await ApiService.getMe();
      notifyListeners();
      return true;
    } catch (_) {
      await ApiService.clearToken();
      return false;
    }
  }

  Future<bool> login(String email, String password) async {
    _loading = true; _error = null; notifyListeners();
    try {
      await ApiService.login(email, password);
      _user = await ApiService.getMe();
      _loading = false; notifyListeners();
      return true;
    } on ApiException catch (e) {
      _error = e.message; _loading = false; notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String email, required String password,
    required String companyName, required String fullName,
  }) async {
    _loading = true; _error = null; notifyListeners();
    try {
      await ApiService.register(
        email: email, password: password,
        companyName: companyName, fullName: fullName,
      );
      return await login(email, password);
    } on ApiException catch (e) {
      _error = e.message; _loading = false; notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await ApiService.clearToken();
    _user = null;
    notifyListeners();
  }
}
