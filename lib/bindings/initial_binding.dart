import 'package:get/get.dart';
import '../controllers/LoginController.dart';
import '../controllers/OrdersController.dart';
import '../controllers/earnings_controller.dart';
import '../controllers/profile_controller.dart';
import '../controllers/signup_controller.dart';

class LoginBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<LoginController>(LoginController());
  }
}

class EarningsBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<EarningsController>(EarningsController());
  }
}

class ProfileBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<ProfileController>(ProfileController());
  }
}

class SignupBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<SignupController>(SignupController());
  }
}

class OrdersBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<OrdersController>(OrdersController());
  }
}
