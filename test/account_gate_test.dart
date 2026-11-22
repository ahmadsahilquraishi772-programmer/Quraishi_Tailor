import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/app.dart';
import 'package:quraishi_tailor/auth/session.dart';

void main() {
  testWidgets(
    'Workspace opens only for verified accounts and closes on logout',
    (tester) async {
      final events = StreamController<Account?>();
      addTearDown(events.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sessionProvider.overrideWith((ref) => events.stream)],
          child: const TailorApp(),
        ),
      );
      expect(find.byType(Workspace), findsNothing);
      events.add(null);
      await tester.pumpAndSettle();
      expect(find.text('Sign in'), findsOneWidget);
      events.add((
        uid: 'sample',
        email: 'example@test.invalid',
        verified: false,
      ));
      await tester.pumpAndSettle();
      expect(find.text('Check verification'), findsOneWidget);
      expect(find.byType(Workspace), findsNothing);
      events.add((
        uid: 'sample',
        email: 'example@test.invalid',
        verified: true,
      ));
      await tester.pumpAndSettle();
      expect(find.byType(Workspace), findsOneWidget);
      events.add(null);
      await tester.pumpAndSettle();
      expect(find.byType(Workspace), findsNothing);
    },
  );
}
