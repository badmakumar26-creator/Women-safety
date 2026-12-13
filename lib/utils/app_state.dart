import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// Central app state. Uses SharedPreferences as a lightweight local store
/// so the app runs fully offline for demo purposes. Swap this out for
/// Firebase Auth + Firestore (or your own REST backend) for production.
class AppState extends ChangeNotifier {
  AppUser? currentUser;
  List<EmergencyContact> contacts = [];
  final List<SosAlertLog> sosLogs = [];

  static const _usersKey = 'users_db';
  static const _contactsKeyPrefix = 'contacts_';
  static const _loggedInKey = 'logged_in_email';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final loggedInEmail = prefs.getString(_loggedInKey);
    if (loggedInEmail != null) {
      final users = await _loadUsers();
      final match = users.where((u) => u.email == loggedInEmail);
      if (match.isNotEmpty) {
        currentUser = match.first;
        await _loadContacts();
      }
    }
    notifyListeners();
  }

  Future<List<AppUser>> _loadUsers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_usersKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list.map((e) => AppUser.fromJson(e)).toList();
  }

  Future<void> _saveUsers(List<AppUser> users) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _usersKey, jsonEncode(users.map((u) => u.toJson()).toList()));
  }

  Future<String?> register(AppUser user) async {
    final users = await _loadUsers();
    if (users.any((u) => u.email == user.email)) {
      return 'An account with this email already exists.';
    }
    if (users.any((u) => _digits(u.phone) == _digits(user.phone))) {
      return 'An account with this mobile number already exists.';
    }
    users.add(user);
    await _saveUsers(users);
    return null; // success
  }

  /// Last 10 digits, so "+91 98765 43210" and "9876543210" match.
  String _digits(String phone) {
    final d = phone.replaceAll(RegExp(r'\D'), '');
    return d.length > 10 ? d.substring(d.length - 10) : d;
  }

  Future<bool> needsGuide() async {
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool('guide_seen_${currentUser?.email}') ?? false);
  }

  Future<void> markGuideSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('guide_seen_${currentUser?.email}', true);
  }

  /// [id] can be an email or a mobile number.
  Future<String?> login(String id, String password) async {
    final users = await _loadUsers();
    final match = users.where((u) => id.contains('@')
        ? u.email.toLowerCase() == id.toLowerCase()
        : _digits(u.phone) == _digits(id));
    if (match.isEmpty) return 'No account found. Please sign up first.';
    final user = match.first;
    if (user.password != password) return 'Incorrect password.';

    currentUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_loggedInKey, user.email);
    await _loadContacts();
    notifyListeners();
    return null; // success
  }

  Future<void> logout() async {
    currentUser = null;
    contacts = [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_loggedInKey);
    notifyListeners();
  }

  String get _contactsKey => '$_contactsKeyPrefix${currentUser?.email ?? ''}';

  Future<void> _loadContacts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_contactsKey);
    if (raw == null) {
      contacts = [];
      return;
    }
    final list = jsonDecode(raw) as List;
    contacts = list.map((e) => EmergencyContact.fromJson(e)).toList();
  }

  Future<void> _saveContacts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _contactsKey, jsonEncode(contacts.map((c) => c.toJson()).toList()));
  }

  Future<void> addContact(EmergencyContact contact) async {
    contacts.add(contact);
    await _saveContacts();
    notifyListeners();
  }

  Future<void> updateContact(EmergencyContact contact) async {
    final idx = contacts.indexWhere((c) => c.id == contact.id);
    if (idx != -1) {
      contacts[idx] = contact;
      await _saveContacts();
      notifyListeners();
    }
  }

  Future<void> deleteContact(String id) async {
    contacts.removeWhere((c) => c.id == id);
    await _saveContacts();
    notifyListeners();
  }

  void logSos(SosAlertLog log) {
    sosLogs.insert(0, log);
    notifyListeners();
  }

  /// Returns all users (for the Admin module).
  Future<List<AppUser>> getAllUsers() => _loadUsers();
}
