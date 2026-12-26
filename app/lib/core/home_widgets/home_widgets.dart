/// Phone home-screen widgets (D-125, tracker AJ 2–3): Today, Water, Workout and Food on Android and iPhone.
/// The app keeps the widgets' data fresh; the widgets draw it natively. Web: nothing.
library;

export 'home_widgets_stub.dart' if (dart.library.io) 'home_widgets_io.dart';
