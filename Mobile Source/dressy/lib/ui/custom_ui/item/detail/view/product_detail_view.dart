import 'package:flutter/material.dart';

import '../../../../../core/vendor/viewobject/product.dart';
import '../../../../vendor_ui/item/detail/view/product_detail_view.dart';

class CustomProductDetailView extends StatefulWidget {
  const CustomProductDetailView({
    required this.productId,
    // required this.catID,
    required this.heroTagImage,
    required this.heroTagTitle,
    this.product,
  });

  final String? productId;
  final String? heroTagImage;
  final String? heroTagTitle;
  final Product? product;

  @override
  _ProductDetailState createState() => _ProductDetailState();
}

class _ProductDetailState extends State<CustomProductDetailView> {
  @override
  Widget build(BuildContext context) {
    return ProductDetailView(
      productId: widget.productId,
      heroTagImage: widget.heroTagImage,
      heroTagTitle: widget.heroTagTitle,
      initialProduct: widget.product,
    );
  }
}
