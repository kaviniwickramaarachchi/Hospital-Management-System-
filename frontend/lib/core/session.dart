import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'open_link.dart';

/// Signed-in user, permissions, and the idle timeout from the specification (automatic session timeout).
class Session extends ChangeNotifier {
  static const idleTimeout = Duration(minutes: 15);

  Map<String, dynamic>? user;
  Map<String, dynamic> settings = {'hospitalName': 'City General Hospital', 'currency': 'LKR'};
  Timer? _idle;
  String? expiredMessage;

  /// True once someone has signed in on this tab, so signing out returns to the staff sign-in page, not the public page.
  bool wasSignedIn = false;

  Session() {
    api.onSessionExpired = () => _clear('Your session has expired. Please sign in again.');
    api
        .get('/settings/public')
        .then((s) {
          settings = Map<String, dynamic>.from(s);
          notifyListeners();
        })
        .catchError((_) {});
  }

  bool get loggedIn => user != null;
  String get role => user?['role'] ?? '';
  String get name => user?['fullName'] ?? '';
  String get currency => settings['currency'] ?? 'LKR';
  bool get mustChangePassword => user?['mustChangePassword'] == true;
  Set<String> get permissions => Set<String>.from(user?['permissions'] ?? const []);

  bool get isAdmin => role == 'ADMIN'; // the Super Administrator (full access)
  /// Section administrators: users, staff and recruitment of their own section only.
  bool get isSectionAdmin => const ['IT_ADMIN', 'MEDICAL_ADMIN', 'ACCOUNTS_ADMIN'].contains(role);
  bool get isPatientManager => role == 'PATIENT_MANAGER';
  /// Patient login requests and website slot requests.
  bool get handlesPatientRequests => isAdmin || isPatientManager;

  /// Hospital staff (not the administrator, not patients): the Staff dashboard.
  bool get isStaff => loggedIn && !isAdmin && !isPatient;

  bool can(String permission) => isAdmin || permissions.contains(permission);
  bool canAny(Iterable<String> p) => p.any(can);

  /// Patient sign-up: sends a login request that the reception desk approves. Returns the message to show.
  Future<String> registerPatient(Map<String, dynamic> body) async {
    final r = await api.post('/auth/register-patient', body);
    return '${r['message'] ?? 'Your request was sent.'}';
  }

  bool get isPatient => role == 'PATIENT';

  /// Admin, Staff or Patient: which dashboard this user gets.
  String get portal => user?['portal'] ?? (isPatient ? 'PATIENT' : (role == 'ADMIN' ? 'ADMIN' : 'STAFF'));

  Future<void> login(String username, String password) async {
    _accept(await api.post('/auth/login', {'username': username, 'password': password}));
  }

  static const _resumeKey = 'hms_resume';

  /// Before leaving for the payment page: lets this tab sign straight back in when the patient returns.
  void keepForReturn() {
    if (api.refreshToken != null) storeTemp(_resumeKey, api.refreshToken!);
  }

  /// On start-up: signs back in once after returning from the payment page (same browser tab only).
  Future<void> tryResume() async {
    final token = takeTemp(_resumeKey);
    if (token == null) return;
    try {
      final r = await api.post('/auth/refresh', {'refreshToken': token});
      api.accessToken = r['accessToken'];
      api.refreshToken = r['refreshToken'];
      user = Map<String, dynamic>.from(await api.get('/auth/me'));
      wasSignedIn = true;
      touch();
    } catch (_) {
      api.accessToken = null;
      api.refreshToken = null;
    }
  }

  void _accept(dynamic r) {
    api.accessToken = r['accessToken'];
    api.refreshToken = r['refreshToken'];
    user = Map<String, dynamic>.from(r['user']);
    expiredMessage = null;
    wasSignedIn = true;
    touch();
    notifyListeners();
  }

  void passwordChanged() {
    user = {...?user, 'mustChangePassword': false};
    notifyListeners();
  }

  /// Signs out. With [toHome] the user lands on the public homepage
  /// instead of the login page.
  Future<void> logout({bool toHome = false}) async {
    try {
      await api.post('/auth/logout', {'refreshToken': api.refreshToken});
    } catch (_) {}
    if (toHome) wasSignedIn = false;
    _clear(null);
  }

  /// Any user activity resets the idle timer.
  void touch() {
    if (!loggedIn) return;
    _idle?.cancel();
    _idle = Timer(idleTimeout, () async {
      await logout();
      expiredMessage = 'You were signed out after 15 minutes of inactivity.';
      notifyListeners();
    });
  }

  void _clear(String? message) {
    _idle?.cancel();
    api.accessToken = null;
    api.refreshToken = null;
    user = null;
    expiredMessage = message;
    notifyListeners();
  }
}

/// Where each user lands after signing in: patients go to their portal, staff to their own main work area.
String roleHome(String role) => switch (role) {
  'PATIENT' => '/portal',
  'ADMIN' => '/',
  'DOCTOR' => '/consultations',
  'NURSE' => '/admissions',
  'RECEPTIONIST' => '/appointments',
  'LAB_TECHNICIAN' => '/lab',
  'PHARMACIST' => '/pharmacy',
  'ACCOUNTANT' => '/billing',
  'AUDIT_ACCOUNTANT' => '/billing',
  'PATIENT_MANAGER' => '/patients',
  'IT_ADMIN' || 'MEDICAL_ADMIN' || 'ACCOUNTS_ADMIN' => '/admin',
  _ => '/home',
};
