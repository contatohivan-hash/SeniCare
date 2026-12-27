import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:senicare/services/med_photo.dart';

void main() {
  final String antiga = p.join('velha', 'Documents', 'fotos_remedios', 'a.jpg');

  test('sem pasta preparada o caminho não muda', () {
    expect(MedPhotoStorage.resolver(antiga, null), antiga);
  });

  test('a foto acompanha a pasta do aplicativo após uma atualização', () {
    final String nova = p.join('nova', 'Documents');
    expect(
      MedPhotoStorage.resolver(antiga, nova),
      p.join(nova, 'fotos_remedios', 'a.jpg'),
    );
  });

  test('arquivos de fora da pasta de fotos são preservados', () {
    final String outra = p.join('cache', 'a.jpg');
    expect(MedPhotoStorage.resolver(outra, 'nova'), outra);
  });
}
