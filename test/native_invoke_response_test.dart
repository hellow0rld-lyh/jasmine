import 'package:flutter_test/flutter_test.dart';
import 'package:jasmine/basic/methods.dart';

void main() {
  group('decodeNativeInvokeResponse', () {
    test('returns an empty response_data without quote characters', () {
      expect(
        decodeNativeInvokeResponse(
          '{"error_message":"","response_data":""}',
        ),
        isEmpty,
      );
    });

    test('returns scalar response_data exactly once decoded', () {
      expect(
        decodeNativeInvokeResponse(
          '{"error_message":"","response_data":"0"}',
        ),
        '0',
      );
      expect(
        decodeNativeInvokeResponse(
          '{"error_message":"","response_data":"www.example.com"}',
        ),
        'www.example.com',
      );
    });

    test('preserves structured JSON stored inside response_data', () {
      const envelope =
          '{"error_message":"","response_data":"{\\"items\\":[]}"}';
      expect(decodeNativeInvokeResponse(envelope), '{"items":[]}');
    });

    test('throws the native error message', () {
      expect(
        () => decodeNativeInvokeResponse(
          '{"error_message":"login failed","response_data":""}',
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'login failed',
          ),
        ),
      );
    });

    test('rejects malformed response envelopes', () {
      expect(
        () => decodeNativeInvokeResponse('[]'),
        throwsFormatException,
      );
      expect(
        () => decodeNativeInvokeResponse(
          '{"error_message":"","response_data":null}',
        ),
        throwsFormatException,
      );
    });
  });
}
