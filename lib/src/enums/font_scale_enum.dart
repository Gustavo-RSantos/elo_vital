/// Tamanho do texto escolhido nas Configurações. Multiplica o tamanho do
/// sistema (a pessoa já pode ter aumentado a fonte no celular).
enum FontScaleEnum {
  normal('Normal', 1.0),
  large('Grande', 1.15),
  extraLarge('Muito grande', 1.3);

  const FontScaleEnum(this.label, this.factor);

  final String label;
  final double factor;

  static FontScaleEnum fromName(String? name) {
    return FontScaleEnum.values.firstWhere(
      (scale) => scale.name == name,
      orElse: () => FontScaleEnum.normal,
    );
  }
}
