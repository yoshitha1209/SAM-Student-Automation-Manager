import 'package:flutter/material.dart';

/// Keeps subtree state alive when used inside [IndexedStack].
class KeepAliveChild extends StatefulWidget {
  const KeepAliveChild({super.key, required this.child});

  final Widget child;

  @override
  State<KeepAliveChild> createState() => _KeepAliveChildState();
}

class _KeepAliveChildState extends State<KeepAliveChild>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
