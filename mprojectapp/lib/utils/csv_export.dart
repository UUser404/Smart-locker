import 'csv_export_stub.dart'
    if (dart.library.html) 'csv_export_web.dart'
    as implementation;

Future<bool> exportCsv(String csv, String filename) =>
    implementation.exportCsv(csv, filename);
