import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../services/auth_service.dart';
import 'repos_providers.dart';

/// Auth service (FirebaseAuth + create user profile in Firestore)
final authServiceProvider = Provider<AuthService>((ref) => AuthService());

/// FirebaseAuth auth state changes stream
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authChanges();
});

/// Current user's role (admin/member)
/// IMPORTANT: must depend on authStateProvider so it recomputes right after login/logout.
final userRoleProvider = FutureProvider<String?>((ref) async {
  final auth = ref.watch(authStateProvider);
  final user = auth.asData?.value;
  if (user == null) return null;

  // Use repo to read role (Firestore is primary store in this template)
  return ref.read(userRepoProvider).getRole(user.uid);
});
