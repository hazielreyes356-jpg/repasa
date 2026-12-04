import 'paste_drop.dart';

const supported = false;

void Function() listen(IncomingFilesCallback onFiles) => () {};

Future<List<IncomingFile>> readClipboardImages() =>
    Future.error(UnsupportedError('Pegar imágenes solo está disponible en la versión web.'));
