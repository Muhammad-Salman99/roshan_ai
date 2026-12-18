enum ScanMode {
  scene('/detect', 'Scene', 'منظر'),
  read(
      '' // Text reading runs on the phone, not the backend.
      ,
      'Read text',
      'متن پڑھیں'),
  currency('/currency', 'Currency', 'کرنسی'),
  obstacle('/obstacle', 'Obstacle', 'رکاوٹ');

  const ScanMode(this.endpoint, this.titleEn, this.titleUr);

  final String endpoint;
  final String titleEn;
  final String titleUr;

  String title(bool urdu) => urdu ? titleUr : titleEn;
}

class ScanResult {
  const ScanResult({
    required this.sentenceEn,
    required this.sentenceUr,
    required this.obstacle,
  });

  factory ScanResult.fromJson(Map<String, dynamic> json) {
    return ScanResult(
      sentenceEn: (json['sentence_en'] as String?)?.trim().isNotEmpty == true
          ? json['sentence_en'] as String
          : 'No result was returned.',
      sentenceUr: (json['sentence_ur'] as String?)?.trim().isNotEmpty == true
          ? json['sentence_ur'] as String
          : 'کوئی نتیجہ نہیں ملا۔',
      obstacle: json['obstacle'] == true,
    );
  }

  final String sentenceEn;
  final String sentenceUr;
  final bool obstacle;

  String sentence(bool urdu) => urdu ? sentenceUr : sentenceEn;
}
