import 'package:flutter/material.dart';

/// A single numbered or titled section inside a legal document.
class LegalSection {
  final String title;
  final String body;
  final List<LegalSection>? subsections;

  const LegalSection({
    required this.title,
    required this.body,
    this.subsections,
  });
}

/// One legal / policy document shown in the Legal module.
class LegalDocumentModel {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final String lastUpdated;
  final String? version;
  final List<LegalSection> sections;

  const LegalDocumentModel({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.lastUpdated,
    this.version,
    required this.sections,
  });
}
