import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../../../../core/vendor/api/common/ps_status.dart';
import '../../../../../../../core/vendor/constant/ps_constants.dart';
import '../../../../../../../core/vendor/constant/ps_dimens.dart';
import '../../../../../../../core/vendor/provider/product/search_product_provider.dart';
import '../../../../../../../core/vendor/utils/ps_animation.dart';
import '../../../../../../../core/vendor/viewobject/common/ps_value_holder.dart';
import '../../../../../../../core/vendor/viewobject/product.dart';
import '../../../../../../custom_ui/item/list_item/product_vertical_list_item.dart';
import '../../../../../../custom_ui/item/list_item/product_vertical_list_item_for_filter.dart';
import '../../../../../../custom_ui/item/list_with_filter/components/item/widgets/item_list_empty_box.dart';
import '../../../../../common/ps_admob_native_widget.dart';

class ItemListView extends StatefulWidget {
  const ItemListView({
    Key? key,
    required this.animationController,
    required this.isGrid,
    required this.scrollController,
    this.useDirectHeroTag = false,
  }) : super(key: key);
  final AnimationController animationController;
  final bool isGrid;
  final ScrollController scrollController;
  final bool useDirectHeroTag;

  @override
  State<ItemListView> createState() => _ItemListViewState();
}

class _ItemListViewState extends State<ItemListView>
    with SingleTickerProviderStateMixin {
  late SearchProductProvider _provider;
  PsValueHolder? valueHolder;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(() {
      if (widget.scrollController.position.pixels ==
          widget.scrollController.position.maxScrollExtent) {
        _provider.loadNextDataList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _provider = Provider.of<SearchProductProvider>(context);
    valueHolder = Provider.of<PsValueHolder>(context, listen: false);
    final bool isLoading = _provider.currentStatus == PsStatus.BLOCK_LOADING;
    final int count = isLoading
        ? valueHolder!.loadingShimmerItemCount!
        : _provider.dataLength;

    if (_provider.hasData 
        || _provider.currentStatus == PsStatus.PROGRESS_LOADING 
        || _provider.currentStatus == PsStatus.NOACTION
        || _provider.currentStatus == PsStatus.BLOCK_LOADING
        || _provider.currentStatus == PsStatus.LOCAL_DB_UPDATE) {
      if (!widget.isGrid) {
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: PsDimens.space12),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (BuildContext context, int index) {
                if (!isLoading &&
                    _provider.productList.data![index].adType ==
                        PsConst.GOOGLE_AD_TYPE) {
                  return const PsAdMobNativeWidget();
                } else {
                  return 
                  CustomProductVeticalListItemForFilter(
                    isLoading: isLoading,
                    coreTagKey: _provider.hashCode.toString(),
                    product: isLoading
                        ? Product()
                        : _provider.productList.data![index],
                    animation: curveAnimation(widget.animationController,
                        index: index, count: count),
                    animationController: widget.animationController,
                  );
                }
              },
              childCount: count,
            ),  
          ),
        );
      } else {
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 14.0),
          sliver:  SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.57),
            delegate: SliverChildBuilderDelegate(
              (BuildContext context, int index) {
                if (!isLoading &&
                    _provider.productList.data![index].adType ==
                        PsConst.GOOGLE_AD_TYPE) {
                  return const PsAdMobNativeWidget();
                } else {
                  return
                   CustomProductVeticalListItem(
                    isLoading: isLoading,
                    coreTagKey: _provider.hashCode.toString(),
                    useDirectHeroTag: widget.useDirectHeroTag,
                    product: isLoading
                        ? Product()
                        : _provider.productList.data![index],
                    animation: curveAnimation(widget.animationController,
                        index: index, count: count),
                    animationController: widget.animationController,
                  );
                }
              },
              childCount: count,
            ),
          ),
        );
      }
    } else
      return SliverToBoxAdapter(child: CustomItemListEmptyBox());

    //return Stack(children: <Widget>[
    //   if (_provider.hasData ||
    //       _provider.currentStatus == PsStatus.BLOCK_LOADING)
    //     if (widget.isGrid)
    //       SliverGrid(
    //         gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
    //             maxCrossAxisExtent: 280.0,
    //             childAspectRatio: valueHolder!.isShowOwnerInfo! ? 0.6 : 0.72),
    //         delegate: SliverChildBuilderDelegate(
    //           (BuildContext context, int index) {
    //             if (!isLoading &&
    //                 _provider.productList.data![index].adType ==
    //                     PsConst.GOOGLE_AD_TYPE) {
    //               return const PsAdMobNativeWidget();
    //             } else {
    //               return CustomProductVeticalListItem(
    //                 isLoading: isLoading,
    //                 coreTagKey: _provider.hashCode.toString(),
    //                 product: isLoading
    //                     ? Product()
    //                     : _provider.productList.data![index],
    //                 animation: curveAnimation(widget.animationController,
    //                     index: index, count: count),
    //                 animationController: widget.animationController,
    //               );
    //             }
    //           },
    //           childCount: count,
    //         ),
    //       )
    //     else
    //       SliverList(
    //         delegate: SliverChildBuilderDelegate(
    //           (BuildContext context, int index) {
    //             if (!isLoading &&
    //                 _provider.productList.data![index].adType ==
    //                     PsConst.GOOGLE_AD_TYPE) {
    //               return const PsAdMobNativeWidget();
    //             } else {
    //               return CustomProductVeticalListItemForFilter(
    //                 isLoading: isLoading,
    //                 coreTagKey: _provider.hashCode.toString(),
    //                 product: isLoading
    //                     ? Product()
    //                     : _provider.productList.data![index],
    //                 animation: curveAnimation(widget.animationController,
    //                     index: index, count: count),
    //                 animationController: widget.animationController,
    //               );
    //             }
    //           },
    //           childCount: count,
    //         ),
    //       )
    //   else if (_provider.productList.status != PsStatus.PROGRESS_LOADING &&
    //       _provider.productList.status != PsStatus.NOACTION)
    //     CustomItemListEmptyBox(),
    //   PSProgressIndicator(_provider.currentStatus),
    // ]);

    // return
    //     // Expanded(
    //     //   child:
    //     Stack(children: <Widget>[
    //   if (_provider.hasData ||
    //       _provider.currentStatus == PsStatus.BLOCK_LOADING)
    //     if (widget.isGrid)
    //       Container(
    //           color: PsColors.baseColor,
    //           margin: const EdgeInsets.only(
    //               left: PsDimens.space12,
    //               right: PsDimens.space12,
    //               bottom: PsDimens.space4),
    //           child: RefreshIndicator(
    //             child: CustomScrollView(
    //                 controller: _controller,
    //                 physics: const AlwaysScrollableScrollPhysics(),
    //                 scrollDirection: Axis.vertical,
    //                 shrinkWrap: true,
    //                 slivers: <Widget>[
    //                   SliverGrid(
    //                     gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
    //                         maxCrossAxisExtent: 280.0,
    //                         childAspectRatio:
    //                             valueHolder!.isShowOwnerInfo! ? 0.6 : 0.72),
    //                     delegate: SliverChildBuilderDelegate(
    //                       (BuildContext context, int index) {
    //                         if (!isLoading &&
    //                             _provider.productList.data![index].adType ==
    //                                 PsConst.GOOGLE_AD_TYPE) {
    //                           return const PsAdMobNativeWidget();
    //                         } else {
    //                           return CustomProductVeticalListItem(
    //                             isLoading: isLoading,
    //                             coreTagKey: _provider.hashCode.toString(),
    //                             product: isLoading
    //                                 ? Product()
    //                                 : _provider.productList.data![index],
    //                             animation: curveAnimation(
    //                                 widget.animationController,
    //                                 index: index,
    //                                 count: count),
    //                             animationController: widget.animationController,
    //                           );
    //                         }
    //                       },
    //                       childCount: count,
    //                     ),
    //                   ),
    //                 ]),
    //             onRefresh: () {
    //               _provider.productParameterHolder.searchTerm = '';
    //               return _provider.loadDataList(
    //                 reset: true,
    //                 requestBodyHolder: _provider.productParameterHolder,
    //               );
    //             },
    //           ))
    //     else
    //       Container(
    //           margin: const EdgeInsets.only(
    //               left: PsDimens.space8,
    //               right: PsDimens.space8,
    //               top: PsDimens.space8,
    //               bottom: PsDimens.space8),
    //           child: RefreshIndicator(
    //             child: CustomScrollView(
    //                 controller: _controller,
    //                 physics: const AlwaysScrollableScrollPhysics(),
    //                 scrollDirection: Axis.vertical,
    //                 shrinkWrap: true,
    //                 slivers: <Widget>[
    //                   SliverList(
    //                     delegate: SliverChildBuilderDelegate(
    //                       (BuildContext context, int index) {
    //                         if (!isLoading &&
    //                             _provider.productList.data![index].adType ==
    //                                 PsConst.GOOGLE_AD_TYPE) {
    //                           return const PsAdMobNativeWidget();
    //                         } else {
    //                           return CustomProductVeticalListItemForFilter(
    //                             isLoading: isLoading,
    //                             coreTagKey: _provider.hashCode.toString(),
    //                             product: isLoading
    //                                 ? Product()
    //                                 : _provider.productList.data![index],
    //                             animation: curveAnimation(
    //                                 widget.animationController,
    //                                 index: index,
    //                                 count: count),
    //                             animationController: widget.animationController,
    //                           );
    //                         }
    //                       },
    //                       childCount: count,
    //                     ),
    //                   ),
    //                 ]),
    //             onRefresh: () {
    //               return _provider.loadDataList(
    //                 reset: true,
    //               );
    //             },
    //           ))
    //   else if (_provider.productList.status != PsStatus.PROGRESS_LOADING &&
    //       _provider.productList.status != PsStatus.NOACTION)
    //     CustomItemListEmptyBox(),
    //   PSProgressIndicator(_provider.currentStatus),
    // ]);
    // );
  }
}
