# Catalogue des tags Analytics de l'application ImmoPlus

_État du code vérifié le 19 novembre 2026._

Ce document recense les événements Firebase Analytics envoyés explicitement par l'application Flutter. Il décrit le code en place, pas les volumes réellement reçus dans GA4. Un nom d'événement correspond à un **tag** ; ses paramètres permettent de distinguer les actions ou les contenus. Les champs marqués « facultatif » ne sont envoyés que lorsque leur valeur est disponible.

## Accueil et navigation

| Événement GA4 | Déclenchement | Paramètres envoyés |
| --- | --- | --- |
| `home_tab_tapped` | Clic sur l'une des six cartes de l'accueil | `tab` |
| `transactions_fab_opened` | Ouverture du menu flottant « Mes réservations » | `pending_count`, `pending_owner_count`, `pending_payment_count`, `has_reverse_search` (0 ou 1), `has_pending` (0 ou 1) |
| `transaction_item_tapped` | Clic sur une carte de ce menu | `transaction_type` ; `item_id` facultatif |
| `banner_viewed` | Affichage d'une bannière ou changement de diapositive | `position` ; `banner_id`, `banner_type`, `banner_title` facultatifs |
| `banner_cta_tapped` | Clic sur un bouton de bannière | `cta_slot` ; `cta_url`, `banner_id`, `banner_type`, `banner_title` facultatifs |
| `banner_dismissed` | Fermeture d'une bannière | `banner_id`, `banner_type`, `banner_title` facultatifs |
| `search_bar_focused` | Premier appui sur la barre de recherche | Aucun |
| `tab_reels_tapped` | Appui sur Reels dans la navigation principale | Aucun |
| `tab_imatch_tapped` | Appui sur Imatch dans la navigation principale | Aucun |
| `map_view_opened` | Ouverture de la carte | Aucun |
| `near_residences_viewed` | Ouverture des résidences proches | Aucun |

### Les six valeurs de `home_tab_tapped`

Il ne s'agit pas de six noms d'événements distincts : les six cartes envoient **`home_tab_tapped`**, avec une valeur différente pour `tab`.

| Carte affichée | Valeur de `tab` |
| --- | --- |
| Trouver un Séjour | `sejour` |
| Trouver un Logement | `logement` |
| Trouver un Hôtel | `hotel` |
| Acheter un Bien | `bien` |
| Explorer la Carte | `carte` |
| Je veux Déménager | `demenager` |

Autres valeurs codées : `transaction_type` = `reservation_pending`, `reservation_to_pay`, `reverse_search` ; `cta_slot` = `primary`, `secondary`. `position` est l'index de la bannière dans le carrousel, à partir de 0.

## Parcours d'inscription et de connexion

| Événement GA4 | Déclenchement | Paramètres envoyés |
| --- | --- | --- |
| `onboarding_cta_signup_tapped` | Appui sur « S'inscrire / Se connecter » après l'onboarding | Aucun |
| `onboarding_guest_mode_tapped` | Appui sur « Continuer en mode invité » | Aucun |
| `onboarding_completed` | Première arrivée sur l'accueil après l'onboarding | Aucun |
| `sign_up` | Inscription réussie | `method` : méthode d'inscription transmise au SDK, notamment `otp` ou le fournisseur utilisé |
| `login` | Connexion réussie | `method` : méthode de connexion transmise au SDK, notamment `email`, `otp` ou le fournisseur utilisé |

`sign_up` et `login` sont des événements GA4 standards, émis par les méthodes dédiées du SDK Firebase.

## Recherche, consultation et favoris

| Événement GA4 | Déclenchement | Paramètres envoyés |
| --- | --- | --- |
| `search` | Soumission d'une recherche | `search_term` ; `search_location`, `search_type` facultatifs |
| `filter_applied` | Application des filtres | `filter_location`, `filter_date_start`, `filter_date_end`, `filter_type`, `filter_budget_min`, `filter_budget_max` facultatifs |
| `view_item` | Ouverture d'une fiche résidence ou bien | `currency` = `XOF`, `value`, `items` (`item_id`, `item_name`, `item_category`, `price` ; `item_variant` pour une résidence) ; `entry_point` facultatif pour une résidence |
| `add_to_wishlist` | Ajout aux favoris | `currency` = `XOF`, `items` (`item_id`, `item_name`, `item_category`) |
| `residence_video_played` | Lecture d'une vidéo de résidence | `residence_id`, `video_id` |
| `share` | Partage d'une résidence | `content_type` = `residence`, `item_id`, `method` = `share_sheet` |
| `visit_request_submitted` | Envoi d'une demande de visite | `estate_id`, `estate_name` |

`search`, `view_item`, `add_to_wishlist` et `share` sont des événements GA4 standards. Pour une fiche résidence, `entry_point` peut valoir `search`, `home_feed`, `near_me`, `map` ou `alert`. La fiche d'un bien utilise également `view_item`, sans `entry_point` dans le code actuel.

Le service accepte `filter_type`, mais l'écran de filtres ne lui transmet actuellement aucune valeur : ce paramètre ne devrait donc pas apparaître dans les événements issus de cet écran.

## Réservation et paiement

| Événement GA4 | Déclenchement | Paramètres envoyés |
| --- | --- | --- |
| `residence_booking_cta_tapped` | Appui sur le bouton de réservation d'une résidence | `residence_id`, `residence_name`, `price` ; `entry_point` facultatif |
| `begin_checkout` | Création d'une réservation et début du parcours de paiement | `currency` = `XOF` par défaut, `value`, `items` (`item_id`, `item_name`, `price`) ; `date_start`, `date_end`, `entry_point` facultatifs |
| `add_payment_info` | Choix d'un moyen de paiement | `currency` = `XOF` par défaut, `value`, `payment_type`, `items` (`item_id`) |
| `purchase` | Réservation passée à un statut validé, en cours ou terminé dans l'écran de suivi | `transaction_id`, `currency` = `XOF` par défaut, `value`, `items` (`item_id`, `item_name`), `payment_method` |

`begin_checkout`, `add_payment_info` et `purchase` sont des événements GA4 standards. Le paramètre `entry_point` utilise les mêmes valeurs que pour `view_item`.

Le service accepte `date_start` et `date_end` pour `begin_checkout`, mais l'appel actuel de création de réservation ne les renseigne pas.

## Alertes Imatch et messagerie

| Événement GA4 | Déclenchement | Paramètres envoyés |
| --- | --- | --- |
| `alert_submitted` | Création d'une alerte Imatch | `property_type`, `location`, `budget_min`, `budget_max` facultatifs |
| `alert_matches_viewed` | Consultation des propositions d'une alerte | `alert_id` |
| `chat_intent_suggested` | Affichage d'une suggestion d'action dans une conversation | `rule_id`, `intent`, `conversation_type` ; `reservation_status` facultatif |
| `chat_intent_dismissed` | Fermeture de cette suggestion | Mêmes paramètres |
| `chat_intent_accepted` | Acceptation de cette suggestion | Mêmes paramètres |
| `chat_intent_completed` | Fin de l'action suggérée | Mêmes paramètres |

`alert_submitted` est envoyé lors de la **création** d'une alerte, pas lors de sa modification.

## Notifications et liens

| Événement GA4 | Déclenchement | Paramètres envoyés |
| --- | --- | --- |
| `notification_received` | Réception d'une notification push pendant que l'application est ouverte | `notification_type` ; `notification_id` facultatif |
| `notification_tapped` | Ouverture d'une notification depuis l'arrière-plan ou au lancement | `notification_type` ; `notification_id` facultatif |
| `deep_link_opened` | Ouverture ou changement de route avec `utm_source` dans l'URL | `link_url`, `utm_source`, `utm_medium`, `utm_campaign` |

`notification_type` prend la valeur `unknown` si aucun type n'est fourni. Pour `deep_link_opened`, les valeurs par défaut sont `direct` pour `utm_source` et `none` pour `utm_medium` et `utm_campaign` ; le code ne déclenche toutefois l'événement que si l'URL contient `utm_source`.

## Propriétés utilisateur et suivi automatique

À la connexion, l'application renseigne l'identifiant utilisateur Firebase Analytics et les propriétés suivantes :

| Propriété | Valeur définie par le code |
| --- | --- |
| `user_role` | `customer` |
| `account_type` | Valeur fournie, sinon `particulier` |
| `city` | Ville fournie, éventuellement absente |
| `kyc_status` | Statut fourni, éventuellement absent ; peut être mis à jour ensuite |
| `intent_preference` | Préférence fournie, éventuellement absente |
| `device_platform` | `ios` ou `android` |
| `app_version` | Version de l'application |

L'application installe aussi `FirebaseAnalyticsObserver` sur le routeur pour le suivi des écrans (`screen_view` géré par le SDK). Les événements collectés automatiquement par Firebase, comme ceux liés à la première ouverture ou aux sessions, ne sont pas des tags définis explicitement dans ce projet et ne sont donc pas détaillés ici.

## Afficher les valeurs des paramètres dans GA4

La fiche d'un événement peut montrer son total sans afficher la répartition de ses paramètres. Pour comparer les six onglets, créer dans GA4 une **dimension personnalisée de portée Événement** dont le paramètre d'événement est exactement `tab`, puis utiliser une exploration avec `tab` en lignes, « Nombre d'événements » en valeur et un filtre `Nom de l'événement = home_tab_tapped`. Les autres paramètres personnalisés à comparer peuvent être déclarés selon le même principe. Les événements standard et leurs dimensions déjà prises en charge par GA4 n'ont pas nécessairement besoin d'une dimension supplémentaire.

## Sources dans le projet

- `lib/app/core/services/analytics_service.dart` : noms des événements et paramètres transmis.
- `lib/app/core/enums/analytics/` : valeurs contrôlées (`tab`, `entry_point`, `transaction_type`, `cta_slot`).
- `lib/app/features/home_page/components/home_tab_grid.dart` : libellés des six onglets et déclenchement des clics.
- `lib/app/features/messaging/pages/message_thread_page.dart` : quatre événements de suggestion dans la messagerie.
- `lib/app/routes/app_router.dart` : observateur Analytics des écrans.
