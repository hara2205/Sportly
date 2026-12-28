import 'dart:typed_data';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

Widget courtImage(
  Uint8List bytes, {
  required BoxFit fit,
  required String semanticLabel,
  required ImageErrorWidgetBuilder errorBuilder,
}) {
  if (bytes.length >= 4 && String.fromCharCodes(bytes.take(4)) == '<svg') {
    return SvgPicture.memory(
      bytes,
      fit: fit,
      semanticsLabel: semanticLabel,
      errorBuilder: errorBuilder,
    );
  }
  return Image.memory(
    bytes,
    fit: fit,
    semanticLabel: semanticLabel,
    errorBuilder: errorBuilder,
  );
}
