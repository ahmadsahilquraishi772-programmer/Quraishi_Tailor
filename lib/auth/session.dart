import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef Account = ({String uid, String? email, bool verified});

final backendProvider = FutureProvider<FirebaseAuth>((ref) async {
  const appId = String.fromEnvironment('FIREBASE_APP_ID');
  final app = await Firebase.initializeApp(
    options: appId.isEmpty
        ? null
        : const FirebaseOptions(
            apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
            appId: appId,
            messagingSenderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
            projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
          ),
  );
  return FirebaseAuth.instanceFor(app: app);
});

final sessionProvider = StreamProvider<Account?>((ref) async* {
  final auth = await ref.watch(backendProvider.future);
  yield* auth.userChanges().map(
    (user) => user == null
        ? null
        : (uid: user.uid, email: user.email, verified: user.emailVerified),
  );
});
