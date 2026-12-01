import 'mentor_voice_stub.dart' if (dart.library.js_interop) 'mentor_voice_web.dart' as impl;

/// Voz del mentor: en la web usa la síntesis de voz del navegador (Web
/// Speech API, sin costo ni conexión a servicios externos). En las demás
/// plataformas todavía no hay voz.
bool get mentorVoiceSupported => impl.voiceSupported();

/// Lee [text] en español. Corta lo que estuviera diciendo antes.
void speakMentor(String text) => impl.speak(text);

void stopMentorVoice() => impl.stop();
