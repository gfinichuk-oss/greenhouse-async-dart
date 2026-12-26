/// Порогові значення датчика: поза [min]..[max] показник вважається аварійним.
class Thresholds {
  const Thresholds({required this.min, required this.max});

  final double min;
  final double max;

  bool isOut(double value) => value < min || value > max;

  String describe(double value) => value > max ? 'вище норми' : 'нижче норми';
}
