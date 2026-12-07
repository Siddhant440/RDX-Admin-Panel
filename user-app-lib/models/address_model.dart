import 'package:flutter/material.dart';

const maxSavedAddresses = 3;

class AddressModel {
  final String id;
  final String label; // Home, Work, Gym...
  final String labelType;
  final String tag; // Default Address, Office Tower, Gold's Elite
  final String addressLine;
  final String badge; // VERIFIED, BUSINESS, or '' for none
  final String imageUrl;
  final IconData icon;
  final bool isDefault;

  const AddressModel({
    required this.id,
    required this.label,
    this.labelType = 'other',
    required this.tag,
    required this.addressLine,
    required this.imageUrl,
    this.badge = '',
    this.icon = Icons.location_on,
    this.isDefault = false,
  });

  AddressModel copyWith({
    String? id,
    String? addressLine,
    String? label,
    String? labelType,
    String? tag,
    String? badge,
    String? imageUrl,
    bool? isDefault,
  }) =>
      AddressModel(
        id: id ?? this.id,
        label: label ?? this.label,
        labelType: labelType ?? this.labelType,
        tag: tag ?? this.tag,
        addressLine: addressLine ?? this.addressLine,
        imageUrl: imageUrl ?? this.imageUrl,
        badge: badge ?? this.badge,
        icon: icon,
        isDefault: isDefault ?? this.isDefault,
      );

  factory AddressModel.fromMap(Map<String, dynamic> map, String id) {
    final label = (map['label'] ?? map['type'] ?? '').toString();
    final normalizedLabelType =
        (map['label_type'] ?? map['labelType'] ?? '').toString().toLowerCase();
    final labelType = switch (normalizedLabelType) {
      'home' => 'home',
      'work' => 'work',
      'other' => 'other',
      _ => switch (label.trim().toLowerCase()) {
          'home' => 'home',
          'work' || 'office' => 'work',
          _ => 'other',
        },
    };
    return AddressModel(
      id: id,
      label: label,
      labelType: labelType,
      tag: (map['tag'] ?? '').toString(),
      addressLine:
          (map['address_line'] ?? map['addressLine'] ?? map['address'] ?? '')
              .toString(),
      imageUrl: (map['image'] ?? map['imageUrl'] ?? '').toString(),
      badge: (map['badge'] ?? '').toString(),
      icon: _iconForLabel(label),
      isDefault: map['is_default'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
        'label': label,
        'label_type': labelType,
        'tag': tag,
        'address_line': addressLine,
        'image': imageUrl,
        'badge': badge,
        'is_default': isDefault,
      };

  static IconData _iconForLabel(String label) {
    switch (label.toLowerCase()) {
      case 'home':
        return Icons.home_rounded;
      case 'work':
      case 'office':
        return Icons.business_center_rounded;
      case 'gym':
        return Icons.fitness_center_rounded;
      default:
        return Icons.location_on;
    }
  }
}
