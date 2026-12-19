import 'package:flutter/foundation.dart';

/// A train the user marked. Just enough to show it on the home screen, so a
/// favourite still appears when the pack is not downloaded.
@immutable
class FavouriteTrain {
  const FavouriteTrain({required this.number, required this.name});

  final String number;
  final String name;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'number': number,
        'name': name,
      };

  static FavouriteTrain? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      return null;
    }
    final Object? number = value['number'];
    final Object? name = value['name'];
    if (number is! String || number.isEmpty || name is! String) {
      return null;
    }
    return FavouriteTrain(number: number, name: name);
  }

  @override
  bool operator ==(Object other) =>
      other is FavouriteTrain && other.number == number && other.name == name;

  @override
  int get hashCode => Object.hash(number, name);
}
