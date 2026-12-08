import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/router/app_router.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'notification_action_strategy.dart';

class DefaultNotificationStrategy implements NotificationActionStrategy {
  const DefaultNotificationStrategy();

  @override
  bool canHandle(Map<String, dynamic> data) => true;

  @override
  NotificationHandleOutcome handle(Map<String, dynamic> data) {
    final context = AppRouter.navigatorKey.currentContext;
    if (context == null) return NotificationHandleOutcome.unhandled;

    if (!NotificationStrategyHelper.isAuthenticated()) {
      context.goNamed(RouterKeys.signIn);
      return NotificationHandleOutcome.deferredForAuth;
    }

    context.pushNamed(RouterKeys.notifications);
    return NotificationHandleOutcome.handled;
  }
}
