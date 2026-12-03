import '../../basket_selected_add_on.dart';
import '../../basket_selected_attribute.dart';
import '../../product.dart';

class ProductDetailIntentHolder {
  ProductDetailIntentHolder({
    this.id,
    this.productId,
    this.heroTagImage,
    this.heroTagTitle,
    this.product,
    this.intentBasketSelectedAddOnList,
    this.intentBasketSelectedAttributeList,
  });

  final String? id;
  final String? productId;
  final String? heroTagImage;
  final String? heroTagTitle;
  final Product? product;
  final List<BasketSelectedAttribute>? intentBasketSelectedAttributeList;
  final List<BasketSelectedAddOn>? intentBasketSelectedAddOnList;
}
