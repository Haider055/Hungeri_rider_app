import 'package:get/get.dart';
import '../controllers/LoginController.dart';
import '../controllers/OrdersController.dart';

class LoginBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<LoginController>(LoginController());
  }
}

class OrdersBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<OrdersController>(OrdersController());
  }
}
