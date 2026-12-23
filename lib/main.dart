import 'app.dart';
import 'core/config/flavor.dart';

/// Default entry point runs the prod flavor. Use main_dev.dart for dev.
void main() => bootstrap(Flavor.prod);
