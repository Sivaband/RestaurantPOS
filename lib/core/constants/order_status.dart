class OrderStatus {
  static const completed = 'completed';
  static const paid = 'paid';
  static const pending = 'pending';
  static const cancelled = 'cancelled';
  static const refunded = 'refunded';
  static const hold = 'hold';
  static const draft = 'draft';

  /// Statuses considered as completed sales invoices
  static const Set<String> completedStatuses = {completed, paid};

  /// Statuses included in total order count for completion rate calculations
  static const Set<String> allCountableStatuses = {
    completed,
    paid,
    pending,
    cancelled,
    refunded,
  };

  static bool isCompleted(String? status) {
    if (status == null) return false;
    return completedStatuses.contains(status.trim().toLowerCase());
  }

  static bool isCountable(String? status) {
    if (status == null) return false;
    return allCountableStatuses.contains(status.trim().toLowerCase());
  }
}
