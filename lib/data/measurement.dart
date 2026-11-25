import 'numeric_input.dart';

enum Measurement {
  jacketLength('قد کرتی', 'Jacket length'),
  chest('بغل', 'Chest'),
  hem('بر دامن', 'Hem width'),
  shoulder('سر شانه', 'Shoulder width'),
  neck('یخن دور گردن', 'Neck circumference'),
  sleeve('آستین', 'Sleeve length'),
  upperArm('دور بازو', 'Upper arm'),
  wrist('دور بند دست', 'Wrist'),
  torso('قد بالاتنه', 'Bodice length'),
  waist('دور کمر', 'Waist'),
  abdomen('دور شکم', 'Abdomen'),
  hip('دور سورین', 'Hips'),
  trouserLength('قد پطلون', 'Trouser length'),
  trouserWaist('کمر پطلون', 'Trouser waist'),
  thigh('دور پت', 'Thigh'),
  cuff('دور پاچه', 'Leg opening'),
  ankle('دور بند پای', 'Ankle');

  const Measurement(this.label, this.english);
  final String english;
  static final active = values.where((v) => v != ankle).toList(growable: false);
  final String label;
}

enum LengthUnit {
  cm(1),
  inch(2.54);

  const LengthUnit(this.centimeters);
  final double centimeters;

  String format(double cm) => (cm / centimeters)
      .toStringAsFixed(4)
      .replaceFirst(RegExp(r'\.?0+$'), '');

  double parse(String input) {
    final normalized = normalizeNumber(input);
    if (!RegExp(r'^\d*\.?\d+$').hasMatch(normalized)) {
      throw const FormatException();
    }
    final cm = double.parse(normalized) * centimeters;
    if (!cm.isFinite || cm <= 0) throw const FormatException();
    return cm;
  }
}
