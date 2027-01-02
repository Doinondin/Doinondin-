import 'package:doinondin/pdf_page_selection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses individual pages and ranges as unique zero-based indexes', () {
    expect(parsePdfPageSelection('1, 3-5, 4', 5), {0, 2, 3, 4});
    expect(parsePdfPageSelection('', 5), isEmpty);
  });

  test('rejects malformed, reversed, and out-of-document selections', () {
    for (final input in ['1,,2', '1-x', '4-2', '0', '1,6']) {
      expect(
        () => parsePdfPageSelection(input, 5),
        throwsFormatException,
        reason: input,
      );
    }
  });
}
