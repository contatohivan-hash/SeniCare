import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() => integrationDriver(
  onScreenshot: (nome, bytes, [argumentos]) async {
    final File imagem = File('build/prints/iphone/$nome.png');
    await imagem.create(recursive: true);
    await imagem.writeAsBytes(bytes);
    return true;
  },
);
