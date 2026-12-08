/// Translates database and booking errors into localized user-friendly messages.
String getBookingErrorMessage(Object error, bool isEnglish) {
  final message = error.toString().toLowerCase();

  if (message.contains('تم حظر حسابك لمخالفة الشروط') ||
      message.contains('account is banned') ||
      message.contains('user is banned')) {
    return isEnglish
        ? 'Your account has been suspended for violating terms and conditions.'
        : 'تم حظر حسابك لمخالفة الشروط والأحكام.';
  }

  if (message.contains(
        'لا يمكنك الحجز في هذه الصالة بناءً على سياسة الإدارة',
      ) ||
      message.contains('lounge_banned') ||
      message.contains('banned from lounge')) {
    return isEnglish
        ? 'You cannot book at this lounge based on management policy.'
        : 'لا يمكنك الحجز في هذه الصالة بناءً على سياسة الإدارة.';
  }

  if (message.contains('هذه الصالة موقوفة حالياً') ||
      message.contains('lounge is suspended') ||
      message.contains('lounge is not active') ||
      message.contains('is_active = false')) {
    return isEnglish
        ? 'This lounge is currently suspended.'
        : 'هذه الصالة موقوفة حالياً.';
  }

  if (message.contains('cash payment is disabled for this lounge') ||
      message.contains('cash_disabled')) {
    return isEnglish
        ? 'Cash payment is disabled for this lounge.'
        : 'الدفع الكاش غير متاح في هذه الصالة.';
  }

  if (message.contains('booking_hold_expired') ||
      message.contains('hold expired')) {
    return isEnglish
        ? 'Your reserved time expired. Please choose the time again.'
        : 'انتهت مهلة حجز الموعد. يرجى اختيار الوقت من جديد.';
  }

  if (message.contains('voucher_invalid') ||
      message.contains('voucher_consumption_failed')) {
    return isEnglish
        ? 'This voucher is invalid, expired, or already used.'
        : 'الكوبون غير صالح أو منتهي أو تم استخدامه بالفعل.';
  }

  if (message.contains('extra unavailable') ||
      message.contains('insufficient stock')) {
    return isEnglish
        ? 'One of the selected add-ons is no longer available.'
        : 'إحدى الإضافات المختارة لم تعد متاحة حالياً.';
  }

  if (message.contains('booking_start_in_past')) {
    return isEnglish
        ? 'This time has already passed. Please pick another time slot.'
        : 'هذا الوقت قد فات بالفعل. يرجى اختيار موعد آخر.';
  }

  if (message.contains('deposit_requires_manual_transfer')) {
    return isEnglish
        ? 'This booking requires a reservation deposit via manual transfer (E-Wallet / InstaPay).'
        : 'يتطلب هذا الحجز دفع عربون عبر التحويل اليدوي (المحفظة الإلكترونية / InstaPay).';
  }

  if (message.contains('first booking must use manual_transfer') ||
      message.contains('first_booking_manual_transfer_required')) {
    return isEnglish
        ? 'First booking must be confirmed using manual transfer (E-Wallet / InstaPay).'
        : 'أول حجز يجب تأكيده بتحويل مسبق عبر المحفظة أو InstaPay.';
  }

  if (message.contains('sender_wallet_phone is required for manual_transfer') ||
      message.contains('sender_wallet_phone_required')) {
    return isEnglish
        ? 'Sender wallet/phone number is required for manual transfer.'
        : 'يجب إدخال رقم المحفظة الذي تم التحويل منه.';
  }

  if (message.contains('42501') ||
      message.contains('not authorized') ||
      message.contains('permission denied') ||
      message.contains('row-level security') ||
      message.contains('rls policy') ||
      message.contains('rls')) {
    return isEnglish
        ? 'You do not have permission to perform this action.'
        : 'لا تملك صلاحية تنفيذ هذا الإجراء.';
  }

  if (message.contains('pgrst301') || message.contains('pgrst303')) {
    return isEnglish
        ? 'Your sign-in session is invalid. Please log in again.'
        : 'جلسة تسجيل الدخول غير صالحة. يرجى تسجيل الدخول مجددًا.';
  }
  if (message.contains('pgrst302') || message.contains('not authenticated')) {
    return isEnglish
        ? 'Please log in to complete this action.'
        : 'يرجى تسجيل الدخول لإتمام العملية.';
  }
  if (message.contains('jwt expired') || message.contains('session_expired')) {
    return isEnglish
        ? 'Session expired. Please log in again to complete your action.'
        : 'انتهت صلاحية الجلسة. يرجى تسجيل الدخول مجدداً لإتمام العملية.';
  }

  if (message.contains('no_open_shift') ||
      message.contains('no active shift open')) {
    return isEnglish
        ? 'No open shift is available for this lounge.'
        : 'لا توجد وردية مفتوحة لهذه الصالة حالياً.';
  }

  if (message.contains('outside working hours')) {
    return isEnglish
        ? 'The selected time is outside the lounge working hours.'
        : 'الوقت المختار خارج مواعيد عمل الصالة.';
  }

  if (message.contains('lounge_offline') || message.contains('offline')) {
    return isEnglish
        ? 'The lounge is currently offline and cannot accept online bookings.'
        : 'الصالة غير متصلة بالإنترنت حالياً ولا يمكن استقبال حجوزات أونلاين.';
  }

  if (message.contains('cashier_writer_busy_retry')) {
    return isEnglish
        ? 'The lounge is currently syncing data. Please try again in a moment.'
        : 'جاري مزامنة بيانات الصالة حالياً، يرجى إعادة المحاولة بعد لحظات.';
  }

  if (message.contains('lounge is not accepting bookings') ||
      message.contains('lounge_closed')) {
    return isEnglish
        ? 'This lounge is currently closed and not accepting bookings.'
        : 'الصالة مغلقة حالياً ولا تستقبل حجوزات.';
  }

  if (message.contains('slot_held_by_another_user')) {
    return isEnglish
        ? 'This time slot is temporarily held by another user. Please try again shortly or choose another time.'
        : 'هذا الوقت محجوز مؤقتاً لمستخدم آخر. يرجى المحاولة بعد قليل أو اختيار وقت آخر.';
  }

  if (message.contains('overlappingbookingerror') ||
      message.contains('slot_overlap_conflict') ||
      message.contains('slot_overlap') ||
      message.contains('exclusion constraint') ||
      message.contains('no_overlapping_room_bookings') ||
      message.contains('prevent_room_booking_overlap')) {
    return isEnglish
        ? 'This time slot is already booked. Please select another time or room.'
        : 'هذا الوقت محجوز بالفعل. يرجى اختيار وقت آخر أو غرفة أخرى.';
  }

  if (message.contains('bookingholdfailed')) {
    return isEnglish
        ? 'Could not hold this time slot. Please try again.'
        : 'تعذر تأكيد حجز الوقت مؤقتاً، يرجى المحاولة مرة أخرى.';
  }

  if (message.contains('timeout') || message.contains('socketexception')) {
    return isEnglish
        ? 'Connection timed out. Please check your internet connection and try again.'
        : 'انتهت مهلة الاتصال. يرجى التحقق من اتصال الإنترنت والمحاولة مرة أخرى.';
  }

  return isEnglish
      ? 'Unable to complete the operation.'
      : 'تعذر إتمام العملية.';
}
