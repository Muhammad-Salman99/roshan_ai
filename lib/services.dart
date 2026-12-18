import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'models.dart';

class ApiException implements Exception {
  const ApiException(this.messageEn, this.messageUr);

  final String messageEn;
  final String messageUr;

  String message(bool urdu) => urdu ? messageUr : messageEn;
}

class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<ScanResult> scan(ScanMode mode, Uint8List imageBytes) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$apiBaseUrl${mode.endpoint}'),
    );
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        imageBytes,
        filename: 'roshnai.jpg',
      ),
    );

    try {
      final streamed =
          await _client.send(request).timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const ApiException(
          'The server sent an unreadable answer.',
          'سرور کا جواب سمجھ نہیں آیا۔',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final detail = decoded['detail'];
        throw ApiException(
          detail is String && detail.isNotEmpty
              ? detail
              : 'The server could not process this photo.',
          'سرور اس تصویر کو پروسیس نہیں کر سکا۔',
        );
      }
      return ScanResult.fromJson(decoded);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'The server took too long. Check the laptop and try again.',
        'سرور نے بہت وقت لیا۔ لیپ ٹاپ چیک کر کے دوبارہ کوشش کریں۔',
      );
    } catch (_) {
      throw const ApiException(
        'Cannot reach the Roshnai server. Check Wi-Fi and the address in config.',
        'روشنائی سرور سے رابطہ نہیں ہو سکا۔ وائی فائی اور ایڈریس چیک کریں۔',
      );
    }
  }
}

class SpeechService {
  final FlutterTts _tts = FlutterTts();

  Future<void> speak(String text, {required bool urdu}) async {
    await _tts.stop();
    await _tts.setLanguage(urdu ? 'ur-PK' : 'en-US');
    await _tts.setSpeechRate(0.45);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    await _tts.speak(text);
  }

  Future<void> stop() => _tts.stop();
}

/// English and Latin text reading on the phone with Google ML Kit.
///
/// This keeps EasyOCR out of the Python backend, because EasyOCR
/// dependencies do not have Python 3.15 Mac packages yet.
class OcrService {
  final TextRecognizer _recognizer = TextRecognizer();

  Future<ScanResult> read(String imagePath) async {
    final recognized =
        await _recognizer.processImage(InputImage.fromFilePath(imagePath));
    final text = recognized.text.trim();
    if (text.isEmpty) {
      return const ScanResult(
        sentenceEn: 'I could not read clear English text in this photo.',
        sentenceUr: 'اس تصویر میں واضح انگریزی متن نہیں پڑھا جا سکا۔',
        obstacle: false,
      );
    }
    return ScanResult(
      sentenceEn: text,
      sentenceUr: text,
      obstacle: false,
    );
  }

  Future<void> close() => _recognizer.close();
}
