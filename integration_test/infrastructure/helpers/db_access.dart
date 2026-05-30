import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/database/database_wrapper.dart';

AppDatabase getAppDatabase() {
  final dbInterface = DatabaseWrapper.getDatabase();
  if (dbInterface is DriftDatabaseConnector) return dbInterface.appDatabase;
  throw StateError('Expected DriftDatabaseConnector in DatabaseWrapper');
}

DriftDatabaseConnector getDriftConnector() {
  final dbInterface = DatabaseWrapper.getDatabase();
  if (dbInterface is DriftDatabaseConnector) return dbInterface;
  throw StateError('Expected DriftDatabaseConnector in DatabaseWrapper');
}
