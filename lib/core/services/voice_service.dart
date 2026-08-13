import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  final SpeechToText speech = SpeechToText();

  Future<String?> startListening() async {
    bool available = await speech.initialize();

    if (!available) return null;

    String words = "";

    speech.listen(
      onResult: (result) {
        words = result.recognizedWords;
      },
    );

    await Future.delayed(const Duration(seconds: 4));

    speech.stop();

    return words;
  }
}
