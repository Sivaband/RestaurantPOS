class DemoShopModel {
  final String id;
  final String name;
  final String address;
  final String todaysSales;
  final int activeOrders;
  final bool isOnline;

  DemoShopModel({
    required this.id,
    required this.name,
    required this.address,
    required this.todaysSales,
    required this.activeOrders,
    this.isOnline = true,
  });
}