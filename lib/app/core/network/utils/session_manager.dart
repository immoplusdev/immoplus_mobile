import 'dart:async';

import 'package:immoplus/app/features/booking_mode/booking_mode_cubit.dart';
import 'package:immoplus/app/core/config/injection.dart';
import 'package:immoplus/app/core/config/isar_config.dart';
import 'package:immoplus/app/core/services/analytics_service.dart';
import 'package:immoplus/app/core/services/app_usage_tracker_service.dart';
import 'package:immoplus/app/core/services/crashlytics_service.dart';
import 'package:immoplus/app/core/services/messaging_socket_service.dart';
import 'package:immoplus/app/core/services/notification_service.dart';
import 'package:immoplus/app/core/services/reservation_socket_service.dart';
import 'package:immoplus/app/data/models/local/user_preference_schema.dart';
import 'package:immoplus/app/data/models/remote/configs/config_model.dart';
import 'package:immoplus/app/data/models/local/user_model_schema.dart';
import 'package:immoplus/app/routes/app_router.dart';
import 'package:immoplus/main.dart';
import 'package:injectable/injectable.dart';
import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';

import '../../../data/models/local/onboarding_schema.dart';

import 'package:shared_preferences/shared_preferences.dart';

@singleton
class SessionManager {
  //final isarConfig = getIt<IsarConfig>();
  IsarConfig isarConfig;
  SessionManager(this.isarConfig);

  UserModelSchema? currentUser;
  ConfigModel? configModel = ConfigModel.fromJson({
    "data": {
      "id": "6133a1fd-3292-42d8-9d1a-c37c57cac7ca",
      "websiteUrl": null,
      "normalVisitPrice": 100,
      "expressVisitPrice": 100,
      "pourcentageCommissionReservation": 1,
      "projectName": "My Project",
      "projectUrl": null,
      "smsSenderName": null,
      "proximityRadius": null,
      "standardShippingPrice": null,
      "flashShippingPrice": null,
      "contactEmail": "support@immoplus.ci",
      "contactPhoneNumber": "2250720154645",
      "createdAt": "2024-08-19T16:16:50.682Z",
      "updatedAt": "2024-08-27T11:08:45.420Z",
      "deletedAt": null,
      "categories": [],
      "categoryPaymentTypes": [],
      "defaultStatus": [],
      "galleryGroups": [],
      "languages": [],
      "orderPaymentTypes": [],
      "paymentStatus": [],
      "productTypes": [],
      "servicePaymentTypes": [],
      "serviceStatus": [],
      "shippingStatus": [],
      "shippingTypes": [],
      "visitPaymentTypes": [],
      "typesResidence": [
        {"text": "Appartement", "value": "appartement"},
        {"text": "Maison", "value": "maison"},
        {"text": "Villa", "value": "villa"}
      ],
      "typesDemandeVisite": [
        {"text": "all.enum.express", "value": "express"},
        {"text": "all.enum.normal", "value": "normal"}
      ]
    }
  });

  bool _isLoggingOut = false;

  Future<void> saveUser(UserModelSchema user, {bool registerPush = true}) async {
    await isarConfig.instance.writeTxn(() async {
      await isarConfig.instance.userModelSchemas.put(user);
    });
    currentUser = user;
    // Login, inscription ou refresh token : (re)connecte le socket réservations
    // avec le token à jour (le handshake n'est vérifié qu'à la connexion).
    ReservationSocketService.connect(user.accessToken);
    // Connecté dès la session ouverte (pas seulement à l'ouverture d'un fil)
    // pour que le badge non-lu de l'onglet Messages reste à jour partout.
    getIt<MessagingSocketService>().connect(user.accessToken);
    // Enregistre l'appareil auprès de FCM si demandé
    if (registerPush) {
      getIt<NotificationService>().suscribeCurrentUser();
    }
    // Démarre le suivi du temps d'utilisation dès l'authentification
    unawaited(AppUsageTrackerService.instance.onUserAuthenticated());
  }

  /// logout user clear session and navigate to login page
  Future<void> logout() async {
    if (_isLoggingOut) return;
    _isLoggingOut = true;
    try {
      getIt<AnalyticsService>().clearUserIdentity();
      // Terminer la session d'utilisation AVANT de vider le JWT
      try {
        await AppUsageTrackerService.instance.onUserLogout();
      } catch (e, stack) {
        talker.error('Error ending app usage session on logout: $e', e, stack);
      }
      try {
        await getIt<NotificationService>().unsubcribeCurrentUser();
      } catch (e) {
        print('Error unsubscribing push installation on logout: $e');
      }
      await clearSession();
      getIt<BookingModeCubit>().reset();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('recent_hotel_searches');
      } catch (e, stack) {
        talker.error('Error clearing hotel searches on logout: $e', e, stack);
      }
      AppRouter.router.go('/');
      // AppRouter.router.goNamed(SplashScreen.name);
    } finally {
      _isLoggingOut = false;
    }
  }

  Future<UserModelSchema?> getCurrentUser() async {
    talker.debug('Get User ${currentUser?.firstName}');
    if (currentUser == null) {
      final user =
          await isarConfig.instance.userModelSchemas.where().findFirst();
      if (user != null) {
        currentUser = user;
        // Session déjà ouverte au démarrage de l'app (cold start) : connecte
        // le socket réservations sans attendre une action de login explicite.
        ReservationSocketService.connect(user.accessToken);
        getIt<MessagingSocketService>().connect(user.accessToken);
        // Enregistre / actualise l'appareil auprès de FCM
        getIt<NotificationService>().suscribeCurrentUser();
        if (user.userId != null) {
          getIt<CrashlyticsService>().setUserId(user.userId!);
        }
      }
    }

    if (currentUser != null &&
        (currentUser!.accessToken == null ||
            currentUser!.accessToken!.isEmpty)) {
      getIt<AnalyticsService>().clearUserIdentity();
      try {
        await getIt<NotificationService>().unsubcribeCurrentUser();
      } catch (e) {
        print('Error unsubscribing push installation: $e');
      }
      await clearSession();
      return null;
    }

    return currentUser;
  }

  Future<void> clearSession() async {
    await isarConfig.instance.writeTxn(() async {
      await isarConfig.instance.userModelSchemas.clear();
    });
    currentUser = null;
    ReservationSocketService.disconnect();
    getIt<MessagingSocketService>().disconnect();
  }

  Future<UserModelSchema?> getUserInIsolate() async {
    final dir = await getApplicationDocumentsDirectory();
    final isar = await Isar.open(
      [UserModelSchemaSchema],
      directory: dir.path,
      name: 'second',
    );
    return await isar.userModelSchemas.get(1);
  }

  /// Marque l'onboarding comme lu/vu par l'utilisateur
  Future<void> markOnboardingAsRead() async {
    await isarConfig.instance.writeTxn(() async {
      // On vide l'ancienne collection pour éviter les doublons de version
      await isarConfig.instance.onboardingSchemas.clear();

      await isarConfig.instance.onboardingSchemas.put(
        OnboardingSchema()
          ..hasReadOnboarding = true
          ..readAt = DateTime.now()
          ..version = 2, // L'onboarding actuel est la version 2
      );
    });
  }

  /// Vérifie si l'utilisateur a déjà vu l'onboarding (version la plus récente)
  Future<bool> hasReadOnboarding() async {
    final onboardingData =
        await isarConfig.instance.onboardingSchemas.where().findFirst();

    // On s'assure que l'utilisateur a vu la V2 de l'onboarding
    if (onboardingData?.hasReadOnboarding == true) {
      if (onboardingData!.version >= 2) {
        return true;
      }
    }
    return false;
  }

  /// Réinitialise le statut de l'onboarding (utile pour les tests)
  Future<void> resetOnboarding() async {
    await isarConfig.instance.writeTxn(() async {
      await isarConfig.instance.onboardingSchemas.clear();
    });
  }

  /// Sauvegarder les préférences locales
  Future<void> saveLocalPreferences(UserPreferenceSchema prefs) async {
    await isarConfig.instance.writeTxn(() async {
      await isarConfig.instance.userPreferenceSchemas.clear();
      await isarConfig.instance.userPreferenceSchemas.put(prefs);
    });
  }

  /// Récupérer les préférences locales
  Future<UserPreferenceSchema?> getLocalPreferences() async {
    return await isarConfig.instance.userPreferenceSchemas.where().findFirst();
  }

  /// Supprimer les préférences locales
  Future<void> clearLocalPreferences() async {
    await isarConfig.instance.writeTxn(() async {
      await isarConfig.instance.userPreferenceSchemas.clear();
    });
  }
}
