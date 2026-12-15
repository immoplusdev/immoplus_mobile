# Suggest — indexation des nouveaux biens dans la recherche globale

## Contexte

Un bien créé aujourd'hui n'apparaît pas dans les suggestions de recherche alors que l'utilisateur effectue une recherche depuis l'onglet « Pour vous ».

La recherche Flutter utilise l'endpoint suivant :

```http
GET /suggest?q=<texte>&lat=<latitude?>&lng=<longitude?>&category=<categorie?>
```

Une requête n'est envoyée qu'à partir de 2 caractères, après un debounce de 300 ms. Le client affiche directement le tableau `suggestions` de la réponse.

## Constat côté mobile

Depuis l'onglet « Pour vous », `HomeTab.forYou.category` vaut `null`. Le mobile appelle donc `/suggest` **sans** paramètre `category` : la recherche doit être globale et ne doit pas être limitée aux résidences, biens, hôtels ou locations.

Les autres onglets ajoutent volontairement une catégorie :

| Onglet | Paramètre envoyé |
| --- | --- |
| Pour vous | aucun `category` |
| Résidences | `category=residence` |
| Biens | `category=bien` |
| Hôtels | `category=hotel` |
| Location | `category=location` |

Le client ne filtre pas localement les suggestions reçues. Il rend `response.suggestions` tel quel.

Les environnements dev et prod répondent actuellement `HTTP 200` à `GET /suggest` avec une requête de contrôle. Cela confirme la disponibilité de la route, mais pas la présence d'un bien précis dans son index.

## Problème à investiguer côté backend

Vérifier pourquoi un bien nouvellement créé, éligible à la publication et correspondant au texte recherché, n'est pas retourné par la recherche globale `/suggest` sans `category`.

Points de contrôle attendus :

- le bien est-il indexé dès sa création/publication, ou via un traitement asynchrone (queue, cron, worker) ?
- quel est le délai d'indexation attendu et est-il respecté ?
- le traitement d'indexation a-t-il échoué pour ce bien (job, logs, retry, mapping) ?
- quels statuts métier sont requis pour être suggéré (`published`, `active`, validation, visibilité, dates, stock, etc.) ?
- la requête sans `category` interroge-t-elle bien tous les types indexables, notamment `bien` ?
- un cache applicatif ou de moteur de recherche conserve-t-il une réponse/index obsolète ? Si oui, quel TTL et quelle invalidation lors de la création/publication ?
- les champs recherchés (titre, nom, ville, commune, mots-clés) du nouveau bien sont-ils bien alimentés dans l'index ?

## Résultat attendu

Après création et publication réussies, un bien doit apparaître dans `GET /suggest` sans `category` lorsqu'une requête d'au moins 2 caractères correspond à ses champs indexés, dans le délai d'indexation documenté.

## Informations à fournir par le backend

- le délai de disponibilité cible après création/publication ;
- la règle exacte d'éligibilité à l'index ;
- le mécanisme d'indexation et d'invalidation du cache ;
- un moyen de corréler un bien, son job d'indexation et une requête `/suggest` (identifiant de requête ou logs) ;
- si le comportement est volontaire, le contrat API/documentation précisant les types et statuts retournés sans `category`.

## Critères d'acceptation

- [ ] Un nouveau bien publié est indexé ou une erreur d'indexation est traçable et rejouable.
- [ ] Une recherche globale `GET /suggest?q=<préfixe-du-bien>` retourne ce bien sans paramètre `category`, une fois le délai documenté écoulé.
- [ ] Le délai d'indexation et les critères d'éligibilité sont documentés.
- [ ] Les caches concernés sont invalidés ou respectent un TTL documenté lors d'une création/publication.
- [ ] Le comportement est vérifié sur dev et prod avec un bien de test nouvellement créé.

## Hors périmètre mobile

- Ajouter un filtre local ou forcer `category=bien` : cela changerait le contrat de la recherche globale.
- Modifier l'affichage de la liste de suggestions : le mobile affiche déjà toutes les suggestions fournies par l'API.
