import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/town_transfer.dart';

void main() {
  test('transfer sends and restores the existing progress schema', () async {
    final progress = Progress.empty(DateTime(2026, 12, 5)).complete(Mission.strength);
    final code = List.filled(32, 'a').join();
    final api = TownTransferApi(transport: (path, body, secret) async {
      if (path == '/v1/transfers') {
        expect(secret, isNull);
        expect(body, {'save': progress.encode()});
        return {'code': code, 'expiresAt': 2000000000};
      }
      expect(path, '/v1/transfers/restore');
      expect(body, isEmpty);
      expect(secret, code);
      return {'save': progress.encode()};
    });
    expect((await api.create(progress)).code, code);
    // A round-trip through decode rebuilds the room map in enum order, so
    // the JSON text is not byte-identical; the schema is what must match.
    expect(
      jsonDecode((await api.fetch(code)).encode()),
      jsonDecode(progress.encode()),
    );
    await expectLater(api.fetch('wrong'), throwsFormatException);
  });

  test('malformed snapshot is rejected', () async {
    final api = TownTransferApi(transport: (_, _, _) async => {'save': '{}'});
    await expectLater(api.fetch(List.filled(32, 'a').join()), throwsFormatException);
  });
}
