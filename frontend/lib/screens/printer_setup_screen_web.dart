import 'package:flutter/material.dart';

class PrinterSetupScreen extends StatelessWidget {
  const PrinterSetupScreen({super.key, this.showKitchen = false});

  final bool showKitchen;

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: Text('Printer setup is not available in the browser.')),
    );
  }
}
