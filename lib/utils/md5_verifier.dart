import 'dart:io';
import 'package:crypto/crypto.dart';

Future<String> computeFileHash(File file) async {
  final bytes = await file.readAsBytes();
  return md5.convert(bytes).toString();
}

md5Verifier(File file, String expectedHash) async {
  final fileHash = await computeFileHash(file);
  return fileHash == expectedHash;
}