import 'package:camera/camera.dart';
import 'package:flutter/services.dart';

import 'models.dart';
import 'services.dart';
import 'ui.dart';

const Color background = Color(0xFF05080F);
const Color amber = Color(0xFFFFB703);
const Color info = Color(0xFF4CC9F0);
const Color danger = Color(0xFFC0392B);
const Color surface = Color(0xFF111827);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RoshnaiApp());
}

class RoshnaiApp extends StatelessWidget {
  const RoshnaiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Roshnai',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: background,
        colorScheme: const ColorScheme.dark(
          primary: amber,
          secondary: info,
          error: danger,
          surface: surface,
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ApiService _api = ApiService();
  final SpeechService _speech = SpeechService();
  final OcrService _ocr = OcrService();

  CameraController? _camera;
  ScanMode _mode = ScanMode.scene;
  bool _urdu = false;
  bool _busy = false;
  bool _cameraReady = false;
  bool _obstacle = false;
  String _message = 'Choose a mode, then tap the large scan button.';

  @override
  void initState() {
    super.initState();
    _startCamera();
  }

  Future<void> _startCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        _setMessage('No camera was found on this device.');
        return;
      }
      final selected = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        selected,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      _camera = controller;
      await controller.initialize();
      if (!mounted) return;
      setState(() => _cameraReady = true);
      await _speech.speak(
        'Roshnai is ready. Scene mode. Tap the large button at the bottom to scan.',
        urdu: false,
      );
    } on CameraException {
      _setMessage(
        'Camera permission is needed. Allow camera access and restart Roshnai.',
      );
    } catch (_) {
      _setMessage('The camera could not start. Restart Roshnai and try again.');
    }
  }

  void _setMessage(String message) {
    if (!mounted) return;
    setState(() => _message = message);
  }

  Future<void> _selectMode(ScanMode mode) async {
    await HapticFeedback.selectionClick();
    setState(() {
      _mode = mode;
      _obstacle = false;
      _message = _urdu
          ? '${mode.titleUr} منتخب ہو گیا۔ اسکین کے لیے بڑا بٹن دبائیں۔'
          : '${mode.titleEn} selected. Tap the large scan button.';
    });
    await _speech.speak(_message, urdu: _urdu);
  }

  Future<void> _toggleLanguage() async {
    await HapticFeedback.selectionClick();
    setState(() {
      _urdu = !_urdu;
      _message = _urdu
          ? 'اردو منتخب ہو گئی۔ ${_mode.titleUr}۔'
          : 'English selected. ${_mode.titleEn}.';
    });
    await _speech.speak(_message, urdu: _urdu);
  }

  Future<void> _scan() async {
    final camera = _camera;
    if (_busy) return;
    if (!_cameraReady || camera == null || !camera.value.isInitialized) {
      final message =
          _urdu ? 'کیمرہ ابھی تیار نہیں ہے۔' : 'The camera is not ready yet.';
      _setMessage(message);
      await _speech.speak(message, urdu: _urdu);
      return;
    }

    setState(() {
      _busy = true;
      _obstacle = false;
      _message = _urdu ? 'تصویر لی جا رہی ہے۔' : 'Taking a photo.';
    });
    await HapticFeedback.mediumImpact();
    await _speech.speak(_message, urdu: _urdu);

    try {
      final photo = await camera.takePicture();
      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      setState(() {
        _message = _urdu ? 'براہ کرم انتظار کریں۔' : 'Please wait.';
      });
      final result = _mode == ScanMode.read
          ? await _ocr.read(photo.path)
          : await _api.scan(_mode, bytes);
      if (!mounted) return;
      final message = result.sentence(_urdu);
      setState(() {
        _message = message;
        _obstacle = result.obstacle;
      });
      if (result.obstacle) {
        await HapticFeedback.vibrate();
      }
      await _speech.speak(message, urdu: _urdu);
    } on ApiException catch (error) {
      final message = error.message(_urdu);
      _setMessage(message);
      await _speech.speak(message, urdu: _urdu);
    } catch (_) {
      final message = _urdu
          ? 'تصویر نہیں لی جا سکی۔ دوبارہ کوشش کریں۔'
          : 'The photo could not be taken. Please try again.';
      _setMessage(message);
      await _speech.speak(message, urdu: _urdu);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _camera?.dispose();
    _speech.stop();
    _ocr.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Roshnai',
                      style: TextStyle(
                        color: amber,
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: _urdu ? 'Switch to English' : 'اردو میں بدلیں',
                    child: FilledButton(
                      onPressed: _busy ? null : _toggleLanguage,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(96, 64),
                        backgroundColor: info,
                        foregroundColor: background,
                      ),
                      child: Text(
                        _urdu ? 'English' : 'اردو',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.5,
                children: ScanMode.values.map(_modeButton).toList(),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Semantics(
                  button: true,
                  label: _urdu
                      ? 'کیمرہ، اسکین کے لیے دبائیں'
                      : 'Camera. Tap to scan.',
                  child: GestureDetector(
                    onTap: _busy ? null : _scan,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: ColoredBox(
                        color: surface,
                        child: _cameraReady && _camera != null
                            ? CameraPreview(_camera!)
                            : const Center(
                                child: Icon(
                                  Icons.camera_alt,
                                  color: amber,
                                  size: 72,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                constraints: const BoxConstraints(minHeight: 92),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _obstacle ? danger : surface,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _message,
                  style: const TextStyle(fontSize: 20, height: 1.3),
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                button: true,
                label: _urdu ? 'اسکین کریں' : 'Scan',
                child: FilledButton.icon(
                  onPressed: _busy ? null : _scan,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(88),
                    backgroundColor: amber,
                    foregroundColor: background,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  icon: _busy
                      ? const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        )
                      : const Icon(Icons.visibility, size: 34),
                  label: Text(
                    _busy
                        ? (_urdu ? 'انتظار کریں' : 'Please wait')
                        : (_urdu ? 'اسکین کریں' : 'Scan'),
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeButton(ScanMode mode) {
    final selected = mode == _mode;
    return Semantics(
      button: true,
      selected: selected,
      label: mode.title(_urdu),
      child: FilledButton(
        onPressed: _busy ? null : () => _selectMode(mode),
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 64),
          backgroundColor: selected ? amber : surface,
          foregroundColor: selected ? background : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: selected ? amber : info, width: 2),
          ),
        ),
        child: Text(
          mode.title(_urdu),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
