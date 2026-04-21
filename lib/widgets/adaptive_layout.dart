import 'package:flutter/material.dart';

class AdaptiveLayout extends StatelessWidget {
  const AdaptiveLayout({
    required this.mobile,
    required this.desktop,
    this.breakpoint = 720,
    super.key,
  });

  final Widget mobile;
  final Widget desktop;
  final double breakpoint;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, c) => c.maxWidth >= breakpoint ? desktop : mobile,
    );
  }
}
