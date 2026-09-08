import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/dev/dev_environment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fresh initialization uses an empty in-memory database', () async {
    final database = await DevEnvironment.initializeFresh();

    expect(DatabaseWrapper.getCurrentMode(), DatabaseMode.testing);
    expect(await database.getAllZzaActions(), isEmpty);
    expect(await database.getCurrentActionID(), isNull);
  });
}