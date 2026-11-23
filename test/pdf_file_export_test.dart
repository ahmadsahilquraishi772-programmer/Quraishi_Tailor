import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/orders/pdf_file_export.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_file_dialog');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final data = Uint8List.fromList([37, 80, 68, 70]);
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  test('Sends the PDF and suggested name to the local system picker', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'saveFile');
      expect(call.arguments['fileName'], 'order-test.pdf');
      expect(call.arguments['data'], data);
      expect(call.arguments['localOnly'], true);
      expect(call.arguments['mimeTypesFilter'], ['application/pdf']);
      return 'content://example/document/order-test.pdf';
    });
    expect(await exportPdfFile('order-test.pdf', data), isTrue);
  });
  test('Cancellation does not report a saved document', () async {
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    expect(await exportPdfFile('order-test.pdf', data), isFalse);
  });
  test('Native write failures are not reported as success', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'write_failed'),
    );
    await expectLater(
      exportPdfFile('order-test.pdf', data),
      throwsA(isA<PlatformException>()),
    );
  });
}
