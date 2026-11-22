import 'numeric_input.dart';

enum Measurement {
  jacketLength('قد کرتی'),
  chest('بغل'),
  hem('بر دامن'),
  shoulder('سر شانه'),
  neck('یخن دور گردن'),
  sleeve('آستین'),
  upperArm('دور بازو'),
  wrist('دور بند دست'),
  torso('قد بالاتنه'),
  waist('دور کمر'),
  abdomen('دور شکم'),
  hip('دور سورین'),
  trouserLength('قد پطلون'),
  trouserWaist('کمر پطلون'),
  thigh('دور پت'),
  cuff('دور پاچه'),
  ankle('دور بند پای');

  const Measurement(this.label);
  final String label;
}

enum LengthUnit {
  cm(1),
  inch(2.54);

  const LengthUnit(this.centimeters);
  final double centimeters;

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
