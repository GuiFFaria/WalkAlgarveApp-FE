import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/views/helpers/zone_helper.dart';

const _fallback = 'No description';

String _description(Map<String, dynamic> zone, [String locale = 'pt']) =>
    ZoneHelper.description(zone, locale, fallback: _fallback);

/// Decoded from JSON, as zones arrive from the API and from the device.
Map<String, dynamic> _zone(Object? translations, {String? description}) =>
    jsonDecode(
          jsonEncode({
            'name': 'Base name',
            'description': description,
            'translations': translations,
          }),
        )
        as Map<String, dynamic>;

void main() {
  final shapes = <String, Object>{
    'an object keyed by language': {
      'pt': {'name': 'Nome', 'description': 'Descrição'},
      'en': {'name': 'Name', 'description': 'Description'},
    },
    'a list': [
      {'language': 'pt', 'name': 'Nome', 'description': 'Descrição'},
      {'language': 'en', 'name': 'Name', 'description': 'Description'},
    ],
  };

  shapes.forEach((shape, translations) {
    group('translations as $shape', () {
      final zone = _zone(translations, description: 'Base description');

      test('are read in Portuguese', () {
        expect(ZoneHelper.name(zone, 'pt'), 'Nome');
        expect(_description(zone), 'Descrição');
      });

      test('are read in English for any other language', () {
        for (final locale in ['en', 'fr']) {
          expect(ZoneHelper.name(zone, locale), 'Name');
          expect(_description(zone, locale), 'Description');
        }
      });
    });
  });

  final unusable = <String, Object?>{
    'no translations': null,
    'an empty object': <String, dynamic>{},
    'an empty list': <dynamic>[],
    'only another language in an object': {
      'en': {'name': 'Name', 'description': 'Description'},
    },
    'only another language in a list': [
      {'language': 'en', 'name': 'Name', 'description': 'Description'},
    ],
    'empty values in an object': {
      'pt': {'name': '', 'description': ''},
    },
    'null values in a list': [
      {'language': 'pt', 'name': null, 'description': null},
    ],
    'a text instead of translations': 'Nome',
    'a number instead of translations': 3,
    'a text instead of a language entry': {'pt': 'Nome'},
    'list entries that are not objects': ['Nome', null, 3],
  };

  unusable.forEach((condition, translations) {
    group('with $condition', () {
      test('uses the zone name and base description', () {
        final zone = _zone(translations, description: 'Base description');

        expect(ZoneHelper.name(zone, 'pt'), 'Base name');
        expect(_description(zone), 'Base description');
      });

      test('uses the placeholder without a base description', () {
        expect(_description(_zone(translations)), _fallback);
        expect(_description(_zone(translations, description: '')), _fallback);
      });
    });
  });
}
