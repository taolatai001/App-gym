import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _rtdb = FirebaseDatabase.instance.ref();

  Stream<User?> authChanges() => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<void> signOut() => _auth.signOut();

  /// Đăng nhập
  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );

    final uid = cred.user?.uid;
    if (uid != null) {
      final snap = await _rtdb.child('users/$uid').get();

      // Nếu user chưa có profile trong RTDB → tạo mặc định
      if (!snap.exists) {
        await _rtdb.child('users/$uid').set({
          'name': cred.user?.displayName ?? 'Hội viên',
          'phone': '',
          'email': cred.user?.email ?? email,
          'role': 'member',
          'createdAt': ServerValue.timestamp,
        });
      }
    }

    return cred;
  }

  /// Đăng ký
  Future<UserCredential> register({
    required String name,
    required String phone,
    required String email,
    required String password,
  }) async {
    // 1) Tạo tài khoản Auth
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final uid = cred.user!.uid;

    // 2) Lưu profile user vào Realtime Database
    await _rtdb.child('users/$uid').set({
      'name': name,
      'phone': phone,
      'email': email,
      'role': 'member',
      'createdAt': ServerValue.timestamp,
    });

    return cred;
  }

  /// Reset mật khẩu
  Future<void> resetPassword(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }
}
