import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import '../../core/constants/env_config.dart';
import '../../core/errors/app_exception.dart';
import '../../domain/entities/user_profile.dart';
import '../local/daos/user_dao.dart';

class SupabaseAuthService {
  final UserDao _userDao;
  UserProfile? _offlineUser;

  SupabaseAuthService(this._userDao);

  bool get isCloudAuthEnabled => EnvConfig.isSupabaseConfigured;

  sb.SupabaseClient? get _client =>
      isCloudAuthEnabled ? sb.Supabase.instance.client : null;

  Future<String?> getAccessToken() async {
    final client = _client;
    if (client == null) return null;
    final session = client.auth.currentSession;
    return session?.accessToken;
  }

  Future<UserProfile?> restoreSession() async {
    final client = _client;
    if (client != null) {
      final session = client.auth.currentSession;
      final user = session?.user;
      if (user != null) {
        final profile = _profileFromSupabaseUser(user);
        await _userDao.upsertUser(profile);
        return profile;
      }
      return null;
    }
    return _offlineUser;
  }

  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    final client = _client;
    if (client != null) {
      try {
        final res = await client.auth.signInWithPassword(
          email: email.trim(),
          password: password,
        );
        final user = res.user;
        if (user == null) {
          throw const AuthException('Unable to sign in. Please try again.');
        }
        final profile = _profileFromSupabaseUser(user);
        await _userDao.upsertUser(profile);
        return profile;
      } on sb.AuthException catch (e) {
        throw AuthException(e.message, cause: e);
      }
    }

    // Offline-first fallback when Supabase keys are not yet configured
    final normalizedEmail = email.trim().toLowerCase();
    final existing = await _findOfflineUserByEmail(normalizedEmail);
    if (existing != null) {
      _offlineUser = existing;
      return existing;
    }
    throw const AuthException(
      'No local profile found for this email. Register first or configure Supabase keys.',
    );
  }

  Future<UserProfile> signUp({
    required String email,
    required String password,
    required String fullName,
    String? companyName,
    String? phone,
  }) async {
    final client = _client;
    if (client != null) {
      try {
        final res = await client.auth.signUp(
          email: email.trim(),
          password: password,
          data: {
            'full_name': fullName.trim(),
            'company_name': companyName?.trim(),
            'phone': phone?.trim(),
          },
        );
        final user = res.user;
        if (user == null) {
          throw const AuthException('Registration failed. Please check your details.');
        }
        final now = DateTime.now().toUtc();
        final profile = UserProfile(
          id: user.id,
          email: user.email ?? email.trim(),
          fullName: fullName.trim(),
          companyName: companyName?.trim(),
          phone: phone?.trim(),
          createdAt: now,
          updatedAt: now,
        );
        await _userDao.upsertUser(profile);
        return profile;
      } on sb.AuthException catch (e) {
        throw AuthException(e.message, cause: e);
      }
    }

    // Deterministic offline UUID per email so switching accounts isolates SQLite data cleanly
    final normalized = email.trim().toLowerCase();
    final deterministicId = _deterministicUuidForEmail(normalized);
    final now = DateTime.now().toUtc();
    final profile = UserProfile(
      id: deterministicId,
      email: normalized,
      fullName: fullName.trim(),
      companyName: companyName?.trim(),
      phone: phone?.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await _userDao.upsertUser(profile);
    _offlineUser = profile;
    return profile;
  }

  Future<void> sendPasswordReset(String email) async {
    final client = _client;
    if (client == null) {
      throw const AuthException(
        'Password reset emails require Supabase configuration.',
      );
    }
    try {
      await client.auth.resetPasswordForEmail(email.trim());
    } on sb.AuthException catch (e) {
      throw AuthException(e.message, cause: e);
    }
  }

  Future<UserProfile> updateProfile(UserProfile updated) async {
    final client = _client;
    if (client != null && client.auth.currentUser != null) {
      try {
        await client.auth.updateUser(
          sb.UserAttributes(
            data: {
              'full_name': updated.fullName,
              'company_name': updated.companyName,
              'company_address': updated.companyAddress,
              'phone': updated.phone,
            },
          ),
        );
      } on sb.AuthException catch (e) {
        throw AuthException(e.message, cause: e);
      }
    }
    final saved = updated.copyWith(updatedAt: DateTime.now().toUtc());
    await _userDao.upsertUser(saved);
    if (_offlineUser?.id == saved.id) {
      _offlineUser = saved;
    }
    return saved;
  }

  /// Signs out without deleting local SQLite data.
  Future<void> signOut() async {
    final client = _client;
    if (client != null) {
      await client.auth.signOut();
    }
    _offlineUser = null;
  }

  UserProfile _profileFromSupabaseUser(sb.User user) {
    final meta = user.userMetadata ?? {};
    final now = DateTime.now().toUtc();
    return UserProfile(
      id: user.id,
      email: user.email ?? '',
      fullName: (meta['full_name'] as String?) ?? 'Fleet Manager',
      companyName: meta['company_name'] as String?,
      companyAddress: meta['company_address'] as String?,
      phone: meta['phone'] as String?,
      createdAt: DateTime.tryParse(user.createdAt) ?? now,
      updatedAt: now,
    );
  }

  Future<UserProfile?> _findOfflineUserByEmail(String email) async {
    final id = _deterministicUuidForEmail(email);
    return _userDao.getUserById(id);
  }

  String _deterministicUuidForEmail(String email) {
    final bytes = List<int>.filled(16, 0);
    final codeUnits = email.codeUnits;
    for (var i = 0; i < codeUnits.length; i++) {
      bytes[i % 16] = (bytes[i % 16] + codeUnits[i] * (i + 1)) & 0xFF;
    }
    bytes[6] = (bytes[6] & 0x0F) | 0x40;
    bytes[8] = (bytes[8] & 0x3F) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20, 32)}';
  }
}
