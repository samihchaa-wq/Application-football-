import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Un joueur qu'on déplace. Au doigt, on appuie un moment, pour ne pas gêner le
/// défilement ; à la souris, il suit tout de suite.
class JoueurGlisse<T extends Object> extends LongPressDraggable<T> {
  const JoueurGlisse({
    required super.child,
    required super.feedback,
    super.data,
    super.axis,
    super.childWhenDragging,
    super.feedbackOffset,
    super.dragAnchorStrategy,
    super.maxSimultaneousDrags,
    super.onDragStarted,
    super.onDragUpdate,
    super.onDraggableCanceled,
    super.onDragEnd,
    super.onDragCompleted,
    super.hapticFeedbackOnStart,
    super.ignoringFeedbackSemantics,
    super.ignoringFeedbackPointer,
    super.delay,
    super.key,
  });

  @override
  DelayedMultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) {
    final normal = super.createRecognizer(onStart);
    return _SelonPointeur(
      delay: delay,
      supportedDevices: normal.supportedDevices,
      allowedButtonsFilter: allowedButtonsFilter,
    )..onStart = normal.onStart;
  }
}

class _SelonPointeur extends DelayedMultiDragGestureRecognizer {
  _SelonPointeur({
    super.delay,
    super.supportedDevices,
    super.allowedButtonsFilter,
  });

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) =>
      event.kind == PointerDeviceKind.mouse
          ? _Souris(event.position, event.kind, gestureSettings)
          : super.createNewPointerState(event);
}

class _Souris extends MultiDragPointerState {
  _Souris(super.initialPosition, super.kind, super.gestureSettings);

  @override
  void checkForResolutionAfterMove() {
    // Un clic qui tremble un peu reste un clic.
    if (pendingDelta!.distance > 5) resolve(GestureDisposition.accepted);
  }

  @override
  void accepted(GestureMultiDragStartCallback starter) =>
      starter(initialPosition);
}
