# Paiement par carte (Paystack) : guide d'intégration mobile

> Destinataires : équipe mobile, **app Client uniquement** (Flutter)
> Moyen de paiement : `paystack_card`, carte Visa ou Mastercard, en **XOF**
> Source : code présent sur `dev` (`payment.controller.ts`, `create-payment-intent-command.handler.ts`, `paystack-payment.service.ts`)

> ℹ️ **L'app Pro n'est pas concernée.** Le pro reçoit l'argent des réservations, il ne les paie pas. Le backend refuse qu'un autre que le créateur de la réservation la paie (403). Les factures PMS des hôtels (`POST /pms/billing/invoices/:invoiceId/pay`) n'acceptent que le mobile money (`wave`, `orange_money`, `mtn`, `moov_money`). La carte du pro pour ses reversements (`visa_card_retrait`, Stripe) est un circuit séparé. Un pro qui réserve un séjour pour lui-même le fait depuis l'app Client.

---

## 1. En bref

- Le mobile **ne manipule jamais de données de carte**. Le paiement se fait sur la page de paiement hébergée par Paystack (3-D Secure compris).
- Le **backend est la seule source de vérité**. Un retour « succès » de Paystack côté app ne vaut rien tant que l'API ImmoPlus n'a pas renvoyé `paymentStatus = "successful"`.
- Le montant est **toujours recalculé côté serveur**. L'app n'envoie aucun montant.
- Le parcours tient en 3 appels :
  1. `POST /payments/action/create-payment-intent` avec `paymentMethod: "paystack_card"` pour obtenir l'URL de paiement.
  2. Ouverture de `paystackAuthorizationUrl` dans une WebView, où le client paie.
  3. `POST /payments/paystack/verify/{reference}` pour obtenir le statut final.

> ⚠️ `visa_card` désigne l'ancien flux **Stripe**. Pour la carte via Paystack, utilisez **uniquement** `paystack_card`.

---

## 2. Diagramme du flux

```
App mobile                       API ImmoPlus                         Paystack
    │                                  │                                  │
    │ 1. POST create-payment-intent    │                                  │
    │    (paystack_card)               │                                  │
    │ ───────────────────────────────► │  calcule le montant, crée le     │
    │                                  │  paiement (payment_required)     │
    │                                  │ ── POST /transaction/initialize ►│
    │                                  │ ◄──── authorization_url ──────── │
    │ ◄── reference + authorizationUrl │                                  │
    │                                  │                                  │
    │ 2. WebView(authorizationUrl) ──────────────────────────────────────►│
    │        le client saisit sa carte, passe le 3-D Secure               │
    │                                  │ ◄────── webhook charge.success ──│
    │                                  │  (vérifie et confirme en arrière-plan)
    │ ◄──── redirection vers callback_url ─────────────────────────────── │
    │   (l'app intercepte l'URL et ferme la WebView)                      │
    │                                  │                                  │
    │ 3. POST paystack/verify/{ref}    │                                  │
    │ ───────────────────────────────► │ ── GET /transaction/verify ─────►│
    │ ◄──── paymentStatus ──────────── │                                  │
    │                                  │                                  │
    │ 4. Écran succès/échec, rafraîchir la réservation                    │
```

Le webhook et la vérification appelée par l'app peuvent arriver dans n'importe quel ordre. Le backend est idempotent : un même paiement n'est confirmé qu'une fois.

---

## 3. Endpoints

Base : `{{API_URL}}`. Tous les endpoints ci-dessous (sauf le callback) exigent `Authorization: Bearer <JWT>`.
Rôles autorisés : `Customer`, `ProEntreprise`, `ProParticulier`, `Admin`.

### 3.1 Créer le paiement

`POST /payments/action/create-payment-intent`

**Body**

```json
{
  "collection": "reservations",
  "itemId": "7a3c1b3e-2f4d-4c1e-9b0a-1d2e3f4a5b6c",
  "paymentMethod": "paystack_card",
  "promoCode": "AMI2026"
}
```

| Champ | Type | Obligatoire | Description |
|---|---|---|---|
| `collection` | enum | oui | Ce qu'on paie, voir les valeurs ci-dessous |
| `itemId` | uuid | oui | Identifiant de l'élément payé (ex. id de la réservation) |
| `paymentMethod` | string | oui | **`"paystack_card"`** |
| `promoCode` | string | non | Code parrainage, uniquement pour `reservations` |
| `paymentCredentials` | string | non | **Ignoré** pour `paystack_card`, ne pas l'envoyer |
| `otp` | string | non | **Ignoré** pour `paystack_card` (le 3-D Secure est géré par Paystack) |

Valeurs de `collection` : `reservations`, `demandes_visites`, `hotel_reservations`, `reverse_searches`, `pms_billing_payments`.

**Réponse 201**

```json
{
  "data": {
    "id": "0b8f6c1a-5d3e-4a2b-9c8d-7e6f5a4b3c2d",
    "customer": "c1d2e3f4-...",
    "collection": "reservations",
    "itemId": "7a3c1b3e-2f4d-4c1e-9b0a-1d2e3f4a5b6c",
    "paymentMethod": "paystack_card",
    "paymentStatus": "payment_required",
    "amount": 45000,
    "amountNoFees": 42000,
    "currency": "XOF",
    "paymentProvider": "PAYSTACK",
    "paystackReference": "IMMO-7a3c1b3e-8F4K2PQ9XZ",
    "paystackAuthorizationUrl": "https://checkout.paystack.com/abc123xyz",
    "paystackAccessCode": "abc123xyz",
    "expiresAt": "2026-12-12T10:30:00.000Z",
    "hub2NextAction": "{\"type\":\"redirect\",\"message\":\"Redirigez l'utilisateur vers Paystack pour payer par carte\",\"data\":{\"url\":\"https://checkout.paystack.com/abc123xyz\"}}",
    "createdAt": "2026-12-12T10:00:00.000Z",

    "amountBeforeDiscount": 50000,
    "discountRate": 10,
    "discountAmount": 5000,
    "amountDue": 45000,
    "promoCode": "AMI2026"
  }
}
```

Champs à utiliser :

| Champ | Usage côté app |
|---|---|
| `paystackReference` | **À conserver** (state + stockage local) : il sert à la vérification |
| `paystackAuthorizationUrl` | URL à ouvrir dans la WebView |
| `paystackAccessCode` | Seulement si vous passez par un SDK Paystack natif (voir §4.3) |
| `amount` / `currency` | Montant à afficher (entier, XOF sans décimales) |
| `expiresAt` | Fin de validité du checkout (30 min par défaut) |
| `amountBeforeDiscount`, `discountAmount`, `amountDue`, `promoCode` | Présents **uniquement** si un `promoCode` valide a été envoyé |

> `hub2NextAction` est une chaîne JSON conservée pour compatibilité. Utilisez directement `paystackAuthorizationUrl`.

**Idempotence.** Si l'app rappelle cet endpoint pour le même client, le même élément et le même montant alors qu'un checkout est encore valide (non expiré, non payé), l'API **renvoie le même paiement** (même `paystackReference`, même URL). Elle n'en crée pas de nouveau. On peut donc relancer sans risque après un crash ou un retour arrière.

### 3.2 Vérifier le paiement

`POST /payments/paystack/verify/{reference}`

Aucun body. `reference` correspond au `paystackReference` reçu à l'étape 1.

L'API interroge Paystack côté serveur, applique le résultat et renvoie le paiement **tel qu'il est en base**. Si Paystack est momentanément injoignable, l'endpoint **ne renvoie pas d'erreur** : il renvoie l'état connu, et le webhook ou le job périodique prennent le relais.

**Réponse 200**

```json
{
  "data": {
    "id": "0b8f6c1a-5d3e-4a2b-9c8d-7e6f5a4b3c2d",
    "collection": "reservations",
    "itemId": "7a3c1b3e-2f4d-4c1e-9b0a-1d2e3f4a5b6c",
    "paymentMethod": "paystack_card",
    "paymentStatus": "successful",
    "amount": 45000,
    "currency": "XOF",
    "paymentProvider": "PAYSTACK",
    "paystackReference": "IMMO-7a3c1b3e-8F4K2PQ9XZ",
    "paystackStatus": "success",
    "paidAt": "2026-12-12T10:04:12.000Z",
    "expiresAt": "2026-12-12T10:30:00.000Z"
  }
}
```

| Code | Cas |
|---|---|
| 200 | Paiement renvoyé (quel que soit son statut) |
| 401 | JWT absent ou invalide |
| 403 | Le paiement appartient à un autre client |
| 404 | Référence inconnue |

### 3.3 Relire un paiement (polling)

`GET /payments/{paymentId}` renvoie le même objet que ci-dessus, sans interroger Paystack.
On l'utilise pour le polling léger quand le statut est encore `processing` (voir §5).

### 3.4 Endpoints que l'app n'appelle jamais

| Endpoint | Rôle |
|---|---|
| `POST /payments/webhook/paystack` | Webhook signé (HMAC SHA-512) envoyé par Paystack au serveur |
| `GET /payments/paystack/callback` | `callback_url` vers laquelle Paystack redirige le navigateur. L'app **intercepte** cette URL dans la WebView (§4.2) mais ne l'appelle pas elle-même |

---

## 4. Intégration côté app

### 4.1 Séquence recommandée

```dart
// 1. Création
final res = await api.post('/payments/action/create-payment-intent', data: {
  'collection': 'reservations',
  'itemId': reservationId,
  'paymentMethod': 'paystack_card',
  if (promoCode != null) 'promoCode': promoCode,
});
final payment = res.data['data'];
final reference = payment['paystackReference'] as String;
final checkoutUrl = payment['paystackAuthorizationUrl'] as String;
await localStore.savePendingPaystackReference(reservationId, reference);

// 2. Checkout dans une WebView (voir 4.2)
await Navigator.push(context, MaterialPageRoute(
  builder: (_) => PaystackCheckoutPage(url: checkoutUrl),
));

// 3. Vérification : toujours, que la WebView se soit fermée sur un
//    succès, une annulation ou un retour arrière
final verified = await api.post('/payments/paystack/verify/$reference');
handleStatus(verified.data['data']['paymentStatus']);
```

### 4.2 WebView : URLs à intercepter

Ouvrez `paystackAuthorizationUrl` dans une WebView (`webview_flutter` ou `flutter_inappwebview`) avec JavaScript activé. Interceptez la navigation (`NavigationDelegate.onNavigationRequest`) et **fermez la WebView** dans les cas suivants :

| URL interceptée (préfixe) | Signification | Action |
|---|---|---|
| `{{API_URL}}/payments/paystack/callback` | Paystack a terminé le parcours (succès ou échec) | Fermer et vérifier (§3.2) |
| `{{PAYSTACK_RETURN_URL}}/payment/` | Redirection après le callback, si l'URL n'a pas été interceptée avant | Fermer et vérifier |
| `https://standard.paystack.co/close` | Le client a cliqué sur « Annuler » dans le checkout | Fermer et vérifier |

```dart
NavigationDecision onNavigationRequest(NavigationRequest req) {
  final url = req.url;
  if (url.startsWith('$apiUrl/payments/paystack/callback') ||
      url.startsWith('$paystackReturnUrl/payment/') ||
      url.startsWith('https://standard.paystack.co/close')) {
    Navigator.of(context).pop();
    return NavigationDecision.prevent;
  }
  return NavigationDecision.navigate;
}
```

Les URL exactes de callback et de retour par environnement (dev, staging, prod) sont à demander à l'équipe backend : elles viennent de `PAYSTACK_CALLBACK_URL` et `PAYSTACK_RETURN_URL`.

Points d'attention :
- **Bouton retour / fermeture manuelle** : traitez-les comme une fin de parcours et appelez quand même `verify`, car le client a pu payer juste avant de fermer.
- **Ne déduisez jamais le statut des query params** du callback (`?reference=…&trxref=…`) ni de `?status=` dans l'URL de retour. Seule la réponse de `verify` fait foi.
- Les pages du 3-D Secure de la banque s'ouvrent dans la même WebView. N'interceptez que les URL listées ci-dessus.

### 4.3 Variante SDK natif (optionnelle)

Pour utiliser un SDK Paystack natif à la place de la WebView, passez-lui le **`paystackAccessCode`** renvoyé à l'étape 1. **N'initialisez jamais** de transaction côté app avec une clé publique, car la référence et le montant doivent venir du backend. La suite ne change pas : en fin de parcours, appel à `POST /payments/paystack/verify/{reference}`.

### 4.4 Reprise après crash ou kill de l'app

Au redémarrage, ou au retour sur l'écran de la réservation, s'il existe une `paystackReference` en attente dans le stockage local :
1. appelez `POST /payments/paystack/verify/{reference}` ;
2. si le statut est `successful`, affichez le succès et supprimez la référence locale ;
3. si le statut est `failed`, supprimez la référence locale et proposez de relancer le paiement ;
4. si le statut est `payment_required` et que `expiresAt` n'est pas dépassé, proposez « Reprendre le paiement ». Un nouvel appel à `create-payment-intent` renvoie le même checkout.

---

## 5. Statuts et comportement attendu

`paymentStatus` (statut ImmoPlus, **le seul à utiliser pour l'UI**) :

| `paymentStatus` | Signification | UI recommandée |
|---|---|---|
| `payment_required` | Checkout créé, pas encore payé (ou abandonné en cours de route) | « Paiement non finalisé ». Proposer « Reprendre le paiement » tant que `expiresAt` n'est pas dépassé |
| `processing` | Paystack traite la transaction | Loader « Paiement en cours de confirmation ». Polling (voir ci-dessous) |
| `successful` | Paiement confirmé par le serveur | Écran de succès, rafraîchir la réservation ou l'élément payé |
| `failed` | Refusé, annulé côté Paystack, contrôle serveur KO ou checkout expiré | « Le paiement a échoué ». Proposer de réessayer (un nouvel appel crée un nouveau checkout) |

`paystackStatus` est le statut brut de Paystack (`success`, `abandoned`, `failed`, `ongoing`…). Il est informatif seulement (logs, support) et ne doit pas piloter l'UI.

**Polling si `processing` ou `payment_required` juste après le checkout :** rappeler `verify` (ou `GET /payments/{id}`) toutes les **3 s**, au maximum **10 fois**. Ensuite, afficher « Votre paiement est en cours de vérification, vous serez notifié » et laisser le backend finir. Le webhook et le job qui tourne chaque minute confirment ou expirent le paiement.

**Expiration :** un paiement non finalisé est expiré environ **30 min** après sa création (`expiresAt`, avec un délai de grâce supplémentaire si Paystack le traite encore). Il passe alors en `failed`. Pour une réservation, la disponibilité bloquée est libérée et le client reçoit **une notification push** de type `reservation` (`data.id` = id de la réservation) : « Paiement par carte non finalisé ».

**Après un succès :** le backend règle l'élément payé (facture de la réservation `payée`, statut de réservation mis à jour, wallet du pro, notifications habituelles). Rechargez la réservation (`GET /reservations/{id}`) plutôt que de modifier son état localement.

---

## 6. Erreurs à la création

Format d'erreur standard :

```json
{
  "statusCode": 409,
  "message": "Cette réservation a déjà été payée",
  "error": "Conflict",
  "code": "PAYMENT_HOLD_NOT_ACTIVE",
  "timestamp": "2026-12-12T10:00:00.000Z",
  "path": "/payments/action/create-payment-intent"
}
```

| HTTP | `code` / message | Cause | Action app |
|---|---|---|---|
| 400 | « Montant à payer invalide » | Montant calculé ≤ 0 | Afficher une erreur générique et remonter le cas au support |
| 403 | `FORBIDDEN` | La réservation n'appartient pas au client connecté | Erreur bloquante |
| 404 | « item not found » | `itemId` ou `collection` invalide | Erreur bloquante |
| 409 | « Cet élément a déjà été payé » / « Cette réservation a déjà été payée » | Paiement déjà confirmé (tout moyen confondu) | Rafraîchir la réservation et afficher l'état payé |
| 409 | « Cette réservation n'est pas en attente de paiement » | Réservation annulée, rejetée, expirée… | Rafraîchir la réservation |
| 409 | `PAYMENT_HOLD_NOT_ACTIVE` | Le blocage temporaire de la résidence a expiré (flux Recherche Inverse V2 / disponibilités) | Ramener le client à l'étape de sélection |
| 409 | « Le paiement par carte n'a pas pu être initialisé » | Paystack a refusé l'initialisation | « Paiement par carte indisponible, réessayez ou choisissez un autre moyen » |
| 500 | — | Paystack injoignable ou config serveur manquante | Même message, avec possibilité de réessayer |

Les erreurs liées au `promoCode` (code invalide, déjà utilisé…) suivent le format de la fonctionnalité parrainage.

---

## 7. Règles à respecter

1. N'envoyez **jamais de montant** et ne le recalculez pas : affichez `amount` renvoyé par l'API.
2. Ne marquez **jamais** un paiement comme réussi sans `paymentStatus === "successful"` renvoyé par l'API.
3. Appelez **toujours** `verify` en fin de WebView, quelle que soit la manière dont elle s'est fermée.
4. Conservez la `paystackReference` localement jusqu'à un statut terminal (`successful` ou `failed`).
5. Pas de double clic : désactivez le bouton « Payer » pendant l'appel de création. L'API est idempotente, mais cela évite des écrans empilés.
6. Aucune clé Paystack (secrète ni publique) n'est nécessaire dans l'app.
7. `GET /payments/data/providers` renvoie actuellement une liste vide. Le choix « Carte bancaire » est donc **affiché en dur** dans l'app et mappé sur `paystack_card`.

---

## 8. Tests (environnement de test Paystack)

En dev et staging, le backend utilise une clé `sk_test_…`. Paystack fournit des cartes de test, dont la plus courante :

| Champ | Valeur |
|---|---|
| Numéro | `4084 0840 8408 4081` |
| Expiration | n'importe quelle date future |
| CVV | `408` |
| PIN / OTP (si demandés) | `0000` / `123456` |

D'autres cartes (refus, 3-D Secure, fonds insuffisants) sont listées dans la documentation Paystack : *Payments → Test Payments*.

Scénarios à valider :

| # | Scénario | Attendu |
|---|---|---|
| 1 | Paiement nominal | `verify` renvoie `successful`, la réservation passe en payée |
| 2 | Le client annule dans le checkout | WebView fermée, `verify` renvoie `payment_required`, bouton « Reprendre » |
| 3 | Retour arrière Android pendant le checkout | Idem scénario 2 |
| 4 | Carte refusée | `failed`, bouton « Réessayer » qui crée un nouveau checkout |
| 5 | Double appel à `create-payment-intent` | Même `paystackReference` renvoyée |
| 6 | App tuée après paiement, puis relancée | La reprise (§4.4) affiche le succès |
| 7 | Checkout abandonné plus de 30 min | Passage en `failed` et push « Paiement par carte non finalisé » |
| 8 | Paiement d'une réservation déjà payée | 409 « déjà payée » |
| 9 | Paiement avec `promoCode` | Les champs de remise sont présents et `amount` = `amountDue` |

---

## 9. Contacts et configuration par environnement

À récupérer auprès de l'équipe backend pour chaque environnement :
- `API_URL`
- l'URL de callback (`PAYSTACK_CALLBACK_URL`, en général `{{API_URL}}/payments/paystack/callback`)
- l'URL de retour (`PAYSTACK_RETURN_URL`)
- le mode Paystack (test ou live)
