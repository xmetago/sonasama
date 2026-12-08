import 'package:flutter/material.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';

/// Kayıtlı widget ikonları. Çalışma anında `IconData(...)` üretmek release
/// ikon küçültmesini bozar; yalnızca buradaki sabit ikonlar kullanılır.
const Map<int, IconData> kSavedWidgetIcons = <int, IconData>{
  983426: MdiIcons.commentOutline,
  984150: MdiIcons.repeat,
  983761: MdiIcons.heart,
  983765: MdiIcons.heartOutline,
  989218: MdiIcons.handWaveOutline,
  983232: MdiIcons.bookmark,
  983235: MdiIcons.bookmarkOutline,
};

IconData savedWidgetIcon(int codePoint) {
  return kSavedWidgetIcons[codePoint] ?? Icons.widgets_outlined;
}
