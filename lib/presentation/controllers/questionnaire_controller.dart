import 'package:flutter/material.dart' show Colors, Color;
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:questionnaire_app/data/models/questionnaire.dart';
import 'package:questionnaire_app/data/models/submission.dart';
import 'package:questionnaire_app/data/services/local_storage_service.dart';
import 'package:fluttertoast/fluttertoast.dart';

import 'profile_controller.dart';

class QuestionnaireController extends GetxController {
  final LocalStorageService storage = Get.find();
  final ProfileController profileController = Get.find();


  var selectedAnswers = <String, String>{}.obs; // qId -> option
  var location = Rxn<Position>();

  final isSubmitting = false.obs;              // Loading state
  final isAlreadySubmitted = false.obs;        // Flag for already submitted

  void _showToast({
    required String message,
    Color bgColor = Colors.black87,
    Color textColor = Colors.white,
    Toast length = Toast.LENGTH_LONG,
    ToastGravity gravity = ToastGravity.BOTTOM,
  }) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: length,
      gravity: gravity,
      timeInSecForIosWeb: 3,
      backgroundColor: bgColor,
      textColor: textColor,
      fontSize: 16.0,
    );
  }

  Future<void> getLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showToast(message: "Please enable location services", bgColor: Colors.orange);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _showToast(message: "Location permission denied", bgColor: Colors.redAccent);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _showToast(
          message: "Location permission permanently denied.\nPlease enable it in settings.",
          bgColor: Colors.redAccent,
          length: Toast.LENGTH_LONG,
        );
        return;
      }

      location.value = await Geolocator.getCurrentPosition(
        // ignore: deprecated_member_use
        desiredAccuracy: LocationAccuracy.medium,
      );
    } catch (e) {
      _showToast(
        message: "Failed to get location: ${e.toString().split('\n').first}",
        bgColor: Colors.redAccent,
      );
    }
  }

  bool allAnswered(Questionnaire q) {
    return selectedAnswers.length == q.questions.length;
  }

  /// Load previous answers if already submitted
  void loadPreviousAnswers(String questionnaireId) {
  final email = profileController.email.value;

  final submissions = storage.getSubmissions();

  final existing = submissions.firstWhereOrNull(
    (sub) =>
        sub.questionnaireId == questionnaireId &&
        sub.userEmail == email,                    
  );

  if (existing != null) {
    selectedAnswers.assignAll(existing.answers);
    isAlreadySubmitted.value = true;
  } else {
    selectedAnswers.clear();
    isAlreadySubmitted.value = false;
  }
}


  Future<void> submit(Questionnaire q) async {
    if (isSubmitting.value || isAlreadySubmitted.value) return;

    if (!allAnswered(q)) {
      _showToast(message: "Please answer all questions", bgColor: Colors.orange);
      return;
    }

    isSubmitting.value = true;

    try {
      await getLocation();

      final submission = Submission(
  userEmail: profileController.email.value,   
  questionnaireId: q.id,
  questionnaireName: q.title,
  answers: Map.from(selectedAnswers),
  submittedAt: DateTime.now(),
  latitude: location.value?.latitude,
  longitude: location.value?.longitude,
);


      await storage.saveSubmission(submission);

      // Mark as submitted
      isAlreadySubmitted.value = true;

      // Clear answers for next time (though UI will be disabled)
      selectedAnswers.clear();

      // Refresh Profile history if Profile is open
      if (Get.isRegistered<ProfileController>()) {
        Get.find<ProfileController>().refreshProfile();
      }

      Get.back();

      _showToast(
        message: "Submitted & saved offline",
        bgColor: Colors.green,
      );
    } catch (e) {
      _showToast(
        message: "Failed to submit: ${e.toString().split('\n').first}",
        bgColor: Colors.redAccent,
      );
    } finally {
      isSubmitting.value = false;
    }
  }
}