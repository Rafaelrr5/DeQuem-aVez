import 'package:flutter/material.dart';

class Friend {
  const Friend({
    required this.id,
    required this.name,
    required this.colorValue,
  });

  factory Friend.fromJson(Map<String, dynamic> json) => Friend(
        id: json['id'] as String,
        name: json['name'] as String,
        colorValue: json['colorValue'] as int,
      );

  final String id;
  final String name;
  final int colorValue;

  Color get color => Color(colorValue);

  Friend copyWith({String? name, int? colorValue}) => Friend(
        id: id,
        name: name ?? this.name,
        colorValue: colorValue ?? this.colorValue,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'colorValue': colorValue,
      };
}

/// Default pair — Leandro (roxo) + amigo (laranja). Editable in settings.
const List<Friend> defaultFriends = [
  Friend(id: 'leandro', name: 'Leandro', colorValue: 0xFF7C4DFF),
  Friend(id: 'amigo', name: 'Amigo', colorValue: 0xFFFF9800),
];
