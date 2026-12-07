import 'package:equatable/equatable.dart';
import '../domain/entities/active_session.dart';
import '../domain/entities/canteen_combo.dart';
import '../domain/entities/out_of_stock_item.dart';
import '../domain/entities/upsell_suggestion.dart';
import '../../lounge_details/data/models/extra_model.dart';

enum ActiveSessionStatus { initial, loading, loaded, empty, error }

enum ActionStatus { initial, loading, success, error }

class ActiveSessionState extends Equatable {
  static const _unchanged = Object();
  final ActiveSessionStatus status;
  final ActiveSession? session;
  final ActiveSession? completedSession;
  final ActiveSession? pendingReviewSession;
  final List<ExtraModel> menu;
  final List<CanteenCombo> combos;
  final List<UpsellSuggestion> upsellSuggestions;
  final int upsellImpressionsCount;
  final List<OutOfStockItem> unavailableItems;
  final ActionStatus menuStatus;
  final ActionStatus extendStatus;
  final ActionStatus orderStatus;
  final ActionStatus staffRequestStatus;
  final Map<int, double> extensionQuotes;
  final String? errorMessage;

  const ActiveSessionState({
    this.status = ActiveSessionStatus.initial,
    this.session,
    this.completedSession,
    this.pendingReviewSession,
    this.menu = const [],
    this.combos = const [],
    this.upsellSuggestions = const [],
    this.upsellImpressionsCount = 0,
    this.unavailableItems = const [],
    this.menuStatus = ActionStatus.initial,
    this.extendStatus = ActionStatus.initial,
    this.orderStatus = ActionStatus.initial,
    this.staffRequestStatus = ActionStatus.initial,
    this.extensionQuotes = const {},
    this.errorMessage,
  });

  ActiveSessionState copyWith({
    ActiveSessionStatus? status,
    Object? session = _unchanged,
    Object? completedSession = _unchanged,
    Object? pendingReviewSession = _unchanged,
    List<ExtraModel>? menu,
    List<CanteenCombo>? combos,
    List<UpsellSuggestion>? upsellSuggestions,
    int? upsellImpressionsCount,
    List<OutOfStockItem>? unavailableItems,
    ActionStatus? menuStatus,
    ActionStatus? extendStatus,
    ActionStatus? orderStatus,
    ActionStatus? staffRequestStatus,
    Map<int, double>? extensionQuotes,
    Object? errorMessage = _unchanged,
  }) {
    return ActiveSessionState(
      status: status ?? this.status,
      session: identical(session, _unchanged)
          ? this.session
          : session as ActiveSession?,
      completedSession: identical(completedSession, _unchanged)
          ? this.completedSession
          : completedSession as ActiveSession?,
      pendingReviewSession: identical(pendingReviewSession, _unchanged)
          ? this.pendingReviewSession
          : pendingReviewSession as ActiveSession?,
      menu: menu ?? this.menu,
      combos: combos ?? this.combos,
      upsellSuggestions: upsellSuggestions ?? this.upsellSuggestions,
      upsellImpressionsCount:
          upsellImpressionsCount ?? this.upsellImpressionsCount,
      unavailableItems: unavailableItems ?? this.unavailableItems,
      menuStatus: menuStatus ?? this.menuStatus,
      extendStatus: extendStatus ?? this.extendStatus,
      orderStatus: orderStatus ?? this.orderStatus,
      staffRequestStatus: staffRequestStatus ?? this.staffRequestStatus,
      extensionQuotes: extensionQuotes ?? this.extensionQuotes,
      errorMessage: identical(errorMessage, _unchanged)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }

  @override
  List<Object?> get props => [
    status,
    session,
    completedSession,
    pendingReviewSession,
    menu,
    combos,
    upsellSuggestions,
    upsellImpressionsCount,
    unavailableItems,
    menuStatus,
    extendStatus,
    orderStatus,
    staffRequestStatus,
    extensionQuotes,
    errorMessage,
  ];
}
