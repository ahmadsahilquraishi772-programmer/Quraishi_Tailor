import 'package:quraishi_tailor/auth/session.dart';

final verifiedSession = sessionProvider.overrideWith(
  (ref) => Stream.value((
    uid: 'test-user',
    email: 'test@example.invalid',
    verified: true,
  )),
);
