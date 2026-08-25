import 'package:flutter_test/flutter_test.dart';
import 'package:jasmine/basic/methods.dart';

void main() {
  group('decodeInvokeStringResponse', () {
    test('decodes an encoded empty string without leaking quote characters', () {
      expect(decodeInvokeStringResponse('""'), isEmpty);
    });

    test('decodes encoded scalar strings returned by the Dart backend', () {
      expect(
        decodeInvokeStringResponse('"www.example.com"'),
        'www.example.com',
      );
      expect(decodeInvokeStringResponse('"99999"'), '99999');
    });

    test('preserves raw paths and URLs', () {
      expect(
        decodeInvokeStringResponse('/data/user/0/app/files/cache/image.jpg'),
        '/data/user/0/app/files/cache/image.jpg',
      );
      expect(
        decodeInvokeStringResponse('https://www.example.com/image.jpg'),
        'https://www.example.com/image.jpg',
      );
    });

    test('preserves structured JSON for callers that decode it later', () {
      const response = '{"code":200,"data":[]}';
      expect(decodeInvokeStringResponse(response), response);
    });

    test('preserves malformed JSON-like strings', () {
      expect(decodeInvokeStringResponse('"unfinished'), '"unfinished');
    });
  });
}
