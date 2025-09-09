import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider to hold the file path of the user's signature image.
final signatureFilePathProvider = StateProvider<String?>((ref) => null);
