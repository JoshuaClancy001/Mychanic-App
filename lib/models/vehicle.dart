import 'dart:convert';

class Vehicle {
  final String? vin;
  final int? year;
  final String? make;
  final String? model;
  final String? engine;
  final int? mileage;

  const Vehicle({
    this.vin,
    this.year,
    this.make,
    this.model,
    this.engine,
    this.mileage,
  });

  Vehicle copyWith({
    String? vin,
    int? year,
    String? make,
    String? model,
    String? engine,
    int? mileage,
  }) {
    return Vehicle(
      vin: vin ?? this.vin,
      year: year ?? this.year,
      make: make ?? this.make,
      model: model ?? this.model,
      engine: engine ?? this.engine,
      mileage: mileage ?? this.mileage,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'vin': vin,
      'year': year,
      'make': make,
      'model': model,
      'engine': engine,
      'mileage': mileage,
    };
  }

  factory Vehicle.fromMap(Map<String, dynamic> map) {
    return Vehicle(
      vin: map['vin'],
      year: map['year'] != null ? int.parse(map['year'].toString()) : null,
      make: map['make'],
      model: map['model'],
      engine: map['engine'],
      mileage: map['mileage']?.toInt(),
    );
  }

  String toJson() => json.encode(toMap());

  factory Vehicle.fromJson(String source) =>
      Vehicle.fromMap(json.decode(source));

  @override
  String toString() {
    if (year != null && make != null && model != null) {
      return '$year $make $model${engine != null ? ' $engine' : ''}';
    }
    return vin ?? 'No vehicle info';
  }

  bool get isComplete =>
      vin != null && year != null && make != null && model != null;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Vehicle &&
        other.vin == vin &&
        other.year == year &&
        other.make == make &&
        other.model == model &&
        other.engine == engine &&
        other.mileage == mileage;
  }

  @override
  int get hashCode {
    return vin.hashCode ^
        year.hashCode ^
        make.hashCode ^
        model.hashCode ^
        engine.hashCode ^
        mileage.hashCode;
  }
}
