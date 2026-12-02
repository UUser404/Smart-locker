import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<bool> exportCsv(String csv, String filename) async {
  final blob = web.Blob(
    <web.BlobPart>['\uFEFF$csv'.toJS].toJS,
    web.BlobPropertyBag(type: 'text/csv;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = filename
    ..style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  await Future<void>.delayed(Duration.zero);
  web.URL.revokeObjectURL(url);
  return true;
}
