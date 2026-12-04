import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../../../core/vendor/api/common/ps_status.dart';
import '../../../../core/vendor/provider/vendor/search_vendor_provider.dart';
import '../../../../core/vendor/utils/ps_animation.dart';
import '../../../../core/vendor/viewobject/vendor_user.dart';
import '../../../custom_ui/category/component/menu_vertical/widgets/vertical_list/category_sorting_empty_data_box.dart';
import '../../../custom_ui/user/profile/component/my_vendor/widget/my_vendor_list_grid_item.dart';

class FilterVendorList extends StatelessWidget {
  const FilterVendorList(
      {required this.animationController,
      required this.controller,
      required this.isGrid});

  final AnimationController animationController;
  final ScrollController controller;
  final bool isGrid;

  @override
  Widget build(BuildContext context) {
    return Consumer<VendorSearchProvider>(builder:
        (BuildContext context, VendorSearchProvider provider, Widget? child) {
      final bool isLoading = provider.currentStatus == PsStatus.BLOCK_LOADING;
      final int count = isLoading ? 6 : provider.dataLength;

      return (provider.hasData || isLoading)
          ? SliverList(
              delegate: SliverChildBuilderDelegate(
                (BuildContext context, int index) {
                  return CustomMyVendorListGridItem(
                    animationController: animationController,
                    animation: curveAnimation(animationController,
                        count: count, index: index),
                    vendorUser: isLoading
                        ? VendorUser()
                        : provider.getListIndexOf(index),
                    isLoading: isLoading,
                  );
                },
                childCount: count,
              ),
            )
          : CustomCategorySortingEmptyBox();
    });
  }
}
