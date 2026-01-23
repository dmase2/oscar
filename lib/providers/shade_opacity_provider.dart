import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final shadeOpacityProvider = NotifierProvider<ShadeOpacityNotifier, double>(
  ShadeOpacityNotifier.new,
);

class ShadeOpacityNotifier extends Notifier<double> {
  static const String _key = 'shade_opacity';
  static const double _defaultOpacity = 0.5;

  @override
  double build() {
    _loadOpacity();
    return _defaultOpacity;
  }

  Future<void> _loadOpacity() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getDouble(_key) ?? _defaultOpacity;
  }

  Future<void> setOpacity(double value) async {
    state = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_key, value);
  }
}
