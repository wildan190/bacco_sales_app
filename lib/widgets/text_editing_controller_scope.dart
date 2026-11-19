import 'package:flutter/material.dart';

typedef TextEditingControllerScopeBuilder =
    Widget Function(
      BuildContext context,
      List<TextEditingController> controllers,
    );

class TextEditingControllerScope extends StatefulWidget {
  const TextEditingControllerScope({
    required this.initialValues,
    required this.builder,
    super.key,
  });

  final List<String> initialValues;
  final TextEditingControllerScopeBuilder builder;

  @override
  State<TextEditingControllerScope> createState() =>
      _TextEditingControllerScopeState();
}

class _TextEditingControllerScopeState
    extends State<TextEditingControllerScope> {
  late final List<TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = widget.initialValues
        .map((value) => TextEditingController(text: value))
        .toList();
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _controllers);
  }
}
