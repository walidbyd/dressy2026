import 'package:flutter/material.dart';
import 'package:nested/nested.dart';
import 'package:provider/provider.dart';
import '../../../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../../../core/vendor/utils/utils.dart';
import '../../../../../core/vendor/viewobject/common/ps_value_holder.dart';
import '../../../../../core/vendor/viewobject/holder/request_path_holder.dart';
import '../../../../config/ps_colors.dart';
import '../../../../config/route/route_paths.dart';
import '../../../../core/vendor/provider/order_hostory/order_history_provider.dart';
import '../../../../core/vendor/viewobject/order_history.dart';
import '../../../custom_ui/my_orders/component/list/order_tab_bar_view.dart';
import '../../../custom_ui/my_orders/component/widget/order_item_widget.dart';
import '../../../custom_ui/my_orders/component/widget/order_tab_widget.dart';
import '../../common/ps_ui_widget.dart';

class MyOrdersListView extends StatefulWidget {
  const MyOrdersListView({Key? key, required this.animationController})
      : super(key: key);
  final AnimationController? animationController;
  @override
  _MyOrdersListViewState createState() => _MyOrdersListViewState();
}

class _MyOrdersListViewState extends State<MyOrdersListView>
    with TickerProviderStateMixin {
  late OrderHistoryProvider? orderHistoryProvider;
  late AppLocalization langProvider;
  PsValueHolder? psValueHolder;

  void _classifyOrders(OrderHistoryProvider value) {
    value.pendingOrderList.clear();
    value.approvedOrderList.clear();
    value.deliveringOrderList.clear();
    value.deliveredOrderList.clear();
    value.cancelledOrderList.clear();
    value.returnedOrderList.clear();

    for (final OrderHistory item in value.orders.data ?? <OrderHistory>[]) {
      final String status = (item.orderStatus ?? '').toLowerCase();
      final String statusId = item.orderStatusId ?? '';
      if (statusId == '1' || status == 'pending') {
        value.pendingOrderList.add(item);
      } else if (statusId == '2' ||
          status == 'approved' ||
          status == 'accepted') {
        value.approvedOrderList.add(item);
      } else if (statusId == '3' ||
          status == 'delivering' ||
          status == 'dispatched') {
        value.deliveringOrderList.add(item);
      } else if (statusId == '4' ||
          item.isDeliveredAndPaid == '1' ||
          status.contains('delivered') ||
          status.contains('livré')) {
        value.deliveredOrderList.add(item);
      } else if (statusId == '5' ||
          status.contains('cancel') ||
          status.contains('annul')) {
        value.cancelledOrderList.add(item);
      } else if (statusId == '6' ||
          status.contains('return') ||
          status.contains('retour')) {
        value.returnedOrderList.add(item);
      }
    }
  }

  Widget _buildOrdersTab(
      BuildContext context, List<OrderHistory> orders, OrderHistoryProvider value) {
    if (orders.isEmpty) {
      return const CustomOrdersTabBarView(widget: SizedBox());
    }
    return CustomOrdersTabBarView(
      widget: NotificationListener<ScrollNotification>(
        onNotification: (ScrollNotification scrollInfo) {
          if (scrollInfo.metrics.pixels >=
              scrollInfo.metrics.maxScrollExtent - 80) {
            value.loadNextDataList();
          }
          return false;
        },
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          shrinkWrap: true,
          itemCount: orders.length,
          itemBuilder: (BuildContext context, int index) {
            final OrderHistory item = orders[index];
            return GestureDetector(
              onTap: () async {
                await Navigator.of(context).pushNamed(
                  RoutePaths.orderDetail,
                  arguments: <String, dynamic>{
                    'orderId': item.id,
                  },
                );
                if (mounted) {
                  await value.loadDataList(
                    requestPathHolder: RequestPathHolder(
                      loginUserId: Utils.checkUserLoginId(psValueHolder),
                      languageCode: langProvider.currentLocale.languageCode,
                    ),
                    requestBodyHolder: value.getAllParameterHolder,
                  );
                }
              },
              child: CustomOrderItemWidget(
                itemCount: item.itemCount,
                orderCode: item.orderCode,
                orderStatus: item.orderStatus,
                paymentDate: item.paymentDate,
                total: item.total,
                orderStatusColor: item.orderStatusColor,
                itemInfo: item.itemInfo,
                isReviewed: item.isReviewed,
                reviewRating: item.reviewRating,
                isDeliveredAndPaid: item.isDeliveredAndPaid,
                deliveredAndPaidLabel: item.deliveredAndPaidLabel,
                yalidineDeliveryAttemptFailed:
                    item.yalidineDeliveryAttemptFailed,
                orderStatusId: item.orderStatusId,
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    langProvider = Provider.of<AppLocalization>(context);
    psValueHolder = Provider.of<PsValueHolder>(context);

    return MultiProvider(
        providers: <SingleChildWidget>[
          ChangeNotifierProvider<OrderHistoryProvider?>(
              lazy: false,
              create: (BuildContext context) {
                orderHistoryProvider = OrderHistoryProvider(
                  context: context,
                );

                orderHistoryProvider?.loadDataList(
                    requestPathHolder: RequestPathHolder(
                        loginUserId: Utils.checkUserLoginId(psValueHolder),
                        languageCode: langProvider.currentLocale.languageCode),
                    requestBodyHolder:
                        orderHistoryProvider?.getAllParameterHolder);

                return orderHistoryProvider;
              }),
        ],
        child: DefaultTabController(
          length: 7,
          child: Scaffold(
            backgroundColor: Utils.isLightMode(context)
                ? PsColors.backgroundColor
                : PsColors.achromatic900,
            appBar: TabBar(
              tabAlignment: TabAlignment.start,
              labelStyle: Theme.of(context)
                  .textTheme
                  .titleMedium!
                  .copyWith(fontSize: 14, fontWeight: FontWeight.w600),
              isScrollable: true,
              labelColor: PsColors.burgundy,
              unselectedLabelColor: Utils.isLightMode(context)
                  ? PsColors.secondaryInk
                  : PsColors.text400,
              indicatorColor: PsColors.burgundy,
              dividerColor: Utils.isLightMode(context)
                  ? PsColors.cardBorderColor
                  : PsColors.achromatic700,
              indicatorSize: TabBarIndicatorSize.tab,
              tabs: <Widget>[
                CustomOrderTabWidget(text: 'order_all'.tr),
                CustomOrderTabWidget(text: 'order_pending'.tr),
                CustomOrderTabWidget(text: 'order_approved'.tr),
                CustomOrderTabWidget(text: 'order_delivering'.tr),
                CustomOrderTabWidget(text: 'order_delivered'.tr),
                CustomOrderTabWidget(text: 'order_cancelled'.tr),
                CustomOrderTabWidget(text: 'order_returned'.tr),
              ],
            ),
            body: Consumer<OrderHistoryProvider>(builder: (BuildContext context,
                OrderHistoryProvider value, Widget? child) {
              _classifyOrders(value);
              final List<OrderHistory> allOrders = value.hasData == true
                  ? (value.orders.data ?? <OrderHistory>[])
                  : <OrderHistory>[];
              return Stack(children: <Widget>[
                TabBarView(
                  children: <Widget>[
                    _buildOrdersTab(context, allOrders, value),
                    _buildOrdersTab(context, value.pendingOrderList, value),
                    _buildOrdersTab(context, value.approvedOrderList, value),
                    _buildOrdersTab(context, value.deliveringOrderList, value),
                    _buildOrdersTab(context, value.deliveredOrderList, value),
                    _buildOrdersTab(context, value.cancelledOrderList, value),
                    _buildOrdersTab(context, value.returnedOrderList, value),
                  ],
                ),
                PSProgressIndicator(value.currentStatus)
              ]);
            }),
          ),
        ));
  }
}
