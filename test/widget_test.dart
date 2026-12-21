import 'package:cbam_bom/util.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sayı okuma ve biçim', () {
    expect(sayiOku('12,5'), 12.5);
    expect(sayiOku('1.234,5'), 1234.5);
    expect(fmt(1234.5), '1.234,50');
    expect(fmtK(2.10), '2,1');
    expect(cnFmt('76061293'), '7606 12 93');
  });
}
