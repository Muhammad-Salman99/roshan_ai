import 'package:flutter_test/flutter_test.dart';
import 'package:roshnai/models.dart';

void main() {
  test('backend modes point to endpoints and reading stays on phone', () {
    expect(ScanMode.scene.endpoint, '/detect');
    expect(ScanMode.read.endpoint, isEmpty);
    expect(ScanMode.currency.endpoint, '/currency');
    expect(ScanMode.obstacle.endpoint, '/obstacle');
  });

  test('scan result keeps English, Urdu and obstacle state', () {
    final result = ScanResult.fromJson({
      'sentence_en': 'Stop. A chair is very close ahead.',
      'sentence_ur': 'رکیں۔ سامنے کرسی بہت قریب ہے۔',
      'obstacle': true,
    });

    expect(result.sentence(false), contains('chair'));
    expect(result.sentence(true), contains('کرسی'));
    expect(result.obstacle, isTrue);
  });

  test('missing result text gets an honest fallback', () {
    final result = ScanResult.fromJson({});

    expect(result.sentenceEn, 'No result was returned.');
    expect(result.obstacle, isFalse);
  });
}
