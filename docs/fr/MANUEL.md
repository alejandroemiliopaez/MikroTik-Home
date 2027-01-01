# MikroTik Home — Manuel d'installation et d'exploitation

## 1. Présentation

Ce dépôt propose des scripts génériques pour RouterOS 6.x : répartition de connexions sur trois liens WAN, basculement automatique (failover), inventaire DHCP, suivi individuel du trafic et alertes. Il ne s'agit ni d'une configuration complète ni de l'export d'un réseau réel. Les scripts sont indépendants et communs à toutes les langues. RouterOS 7 nécessite une adaptation des tables et des marques de routage.

| Fichier | Fonction |
|---|---|
| [balanceo-tres-wan.rsc](../../balanceo-tres-wan.rsc) | Répartit les nouvelles connexions selon les paires d'adresses ; une route préférée et deux routes de secours par table marquée. |
| [monitoreo-failover.rsc](../../monitoreo-failover.rsc) | Surveille chaque WAN grâce à une sonde ICMP externe, Netwatch et des routes de sécurité. |
| [inventario-clientes.rsc](../../inventario-clientes.rsc) | Croise les baux DHCP actifs et la table des hôtes du bridge : IP, nom d'hôte, MAC et port. Lecture seule. |
| [historial-dhcp.rsc](../../historial-dhcp.rsc) | Journal DHCP circulaire de 1 500 événements en mémoire vive. |
| [monitoreo-consumo.rsc](../../monitoreo-consumo.rsc) | Crée des files d'attente par client et surveille le débit. Installation neuve LAB. |
| [actualizacion-clientes.rsc](../../actualizacion-clientes.rsc) | Migration d'un moniteur HOME déjà installé. |
| [actualizacion-clientes-lab.rsc](../../actualizacion-clientes-lab.rsc) | Migration d'un moniteur LAB déjà installé. |
| [TELEGRAM.md](../../TELEGRAM.md) | Guide Telegram en espagnol ; la section 7 ci-dessous en donne la version française. |

### Architecture et paramètres

Trois fournisseurs d'accès sont raccordés au routeur. Le LAN dessert les clients par des commutateurs et des points d'accès. La classification par connexion distribue les sessions ; elle n'additionne pas les débits des liens pour une seule connexion. Les points d'accès peuvent être des bridges ou des relais DHCP convenablement configurés, avec un serveur DHCP central.

| Paramètre | Valeur de référence |
|---|---|
| Répartition des connexions | Trois groupes égaux ; adapter aux capacités effectives |
| Sondes WAN | Toutes les 20 s, délai de réponse maximal de 3 s |
| Historique DHCP | 1 500 événements en RAM, non persistants après redémarrage |
| Mesure du trafic | Toutes les 60 s |
| Seuil d'alerte | Plus de 100 Mbit/s, émission + réception, pendant cinq intervalles consécutifs |
| Équivalent par intervalle de 60 s | 750 000 000 octets |
| Notification | Journal local ; Telegram facultatif |
| Plafond des nouvelles files | 1 Gbit/s par sens, à adapter à la capacité du matériel |

### Prérequis et précautions

- Prévoir un accès administratif local et une solution de récupération indépendante.
- Vérifier la version, les interfaces, les sous-réseaux, les passerelles, CPU et capacité du routeur.
- Le LAN, les WAN, le DHCP, le DNS, le NAT, le pare-feu et la table de routage principale doivent déjà fonctionner. Les scripts ne les créent pas.
- Sauvegarder et exporter la configuration de façon privée. Ne jamais publier de sauvegardes, d'adresses réelles, d'identifiants de clients ni de secrets.
- Utiliser le mode sécurisé (Safe Mode) de WinBox durant les changements réseau. Vérifier l'accès avant d'en sortir.
- FastTrack peut contourner les files simples et les règles de marquage. Vérifier ses interactions et les exceptions nécessaires. Ne pas désactiver arbitrairement des règles de production.
- Ne pas importer les exemples sans les adapter ; ne pas installer simultanément HOME et LAB sur les mêmes clients.

## 2. Équilibrage des trois WAN

1. Télécharger `balanceo-tres-wan.rsc`.
2. Remplacer localement l'interface LAN, le sous-réseau et les trois passerelles/interfaces fictives. Les adresses d'exemple sont réservées à la documentation.
3. Adapter les groupes de répartition aux capacités effectives. Vérifier l'absence de marques et de routes LAB en conflit.
4. Exclure les réseaux internes, l'administration et les services locaux de la classification, en ajoutant les exceptions mangle avant les règles d'équilibrage.
5. Mettre `configured` à `true` seulement après validation des paramètres.
6. Charger le fichier dans Files puis l'importer :

```routeros
/import file-name=balanceo-tres-wan.rsc
/ip route print detail where comment~"LAB-DEFAULT-"
/ip firewall mangle print detail where comment~"LAB-BALANCE-"
```

Les routes marquées et les règles sont créées désactivées. Activer d'abord les routes après vérification de leur accessibilité, puis les règles mangle. La table principale n'est pas créée par l'exemple : la contrôler séparément. Tester la navigation depuis le LAN et les compteurs de mangle avant de quitter Safe Mode.

## 3. Surveillance WAN et basculement automatique

1. Adapter `monitoreo-failover.rsc` aux mêmes passerelles que l'équilibrage.
2. Choisir trois destinations ICMP externes distinctes, joignables et stables. Les destinations du fichier sont fictives.
3. Mettre `configured` à `true` uniquement après adaptation et vérification ; importer en Safe Mode.

```routeros
/import file-name=monitoreo-failover.rsc
/ip route print detail where comment~"LAB-PROBE-"
/tool netwatch print
```

Les routes /32 lient chaque sonde à son WAN. Les routes blackhole empêchent une sonde de répondre par un autre fournisseur si sa route disparaît. Le suffixe des commentaires désigne le WAN physique ; pour surveiller également les routes principales, prévoir les commentaires LAB-DEFAULT-MAIN-A/B/C appropriés.

Après avoir vérifié les routes et les sondes, activer Netwatch :

```routeros
/tool netwatch enable [find where comment~"LAB-WATCH-"]
/tool netwatch print
```

En maintenance contrôlée, désactiver provisoirement uniquement la route fixe d'une sonde (pas la route blackhole). Attendre sa détection, contrôler la route de secours, rétablir immédiatement la route de sonde et vérifier le retour UP. Une panne de la destination ICMP peut provoquer un faux positif ; le basculement ne garantit pas la continuité des sessions NAT déjà ouvertes.

## 4. Inventaire et historique DHCP

Importer `inventario-clientes.rsc` ou exécuter son contenu dans le terminal. Le résultat rapproche les baux DHCP en état bound et les hôtes du bridge. Associer les ports aux points d'accès en fonction du câblage réel. Un client peut utiliser une MAC privée ou ne pas annoncer de nom d'hôte.

- **IP > DHCP Server > Leases** : IP, nom d'hôte, MAC et état du bail.
- **Bridge > Hosts** : MAC apprises et ports.
- **Log** : événements d'attribution et de libération.

Pour un historique circulaire en RAM, importer `historial-dhcp.rsc` puis consulter :

```routeros
/log print where topics~"dhcp"
```

Un bail bound ne prouve pas une présence actuelle. L'inventaire n'inspecte pas le contenu des communications. DHCP seul ne mesure pas le volume de trafic.

## 5. Installation neuve du suivi du trafic (LAB)

Vérifier qu'aucune autre file simple ne couvre les mêmes adresses et que le chemin du trafic n'est pas contourné par FastTrack. Importer en Safe Mode :

```routeros
/import file-name=monitoreo-consumo.rsc
/system script run LAB-TRAFFIC-SYNC
/queue simple print stats where comment~"^LAB-TRAFFIC-"
```

Le moniteur crée une file par bail IPv4 DHCP bound. Son nom est `nom-d-hôte - MAC`. Le nom d'hôte est limité à 48 caractères ASCII autorisés ; les autres deviennent des traits de soulignement. Si le nom est vide, la valeur DESCONOCIDO est utilisée. Le commentaire `LAB-TRAFFIC-<MAC>` (ou HOME pour l'installation correspondante) est la clé stable.

Les files existantes sont réutilisées, leur nom et leur cible actualisés si nécessaire, et leur limite conservée. Les nouvelles files ont un plafond de 1 Gbit/s par sens. Les files sans bail bound sont désactivées. Ce mécanisme n'authentifie pas les clients et ne détecte pas en temps réel la déconnexion Wi-Fi.

Générer du trafic normal, vérifier les compteurs, la navigation, les limites, la charge CPU et la latence. Initialiser une première mesure puis activer le planificateur, qui est désactivé à l'installation :

```routeros
/system script run LAB-TRAFFIC-ALERT
/system scheduler enable [find where name="LAB-TRAFFIC-MONITOR"]
```

Dans **Queues > Simple Queues**, consulter Target, Rate, Bytes et Packets. Le débit est mesuré en additionnant les octets émis et reçus entre deux échantillons. Plus de 750 000 000 octets en 60 secondes équivaut à plus de 100 Mbit/s. Cinq intervalles consécutifs au-dessus du seuil déclenchent une alerte dans Log ; la notification n'est envoyée qu'une fois par épisode. Cette valeur est un seuil d'alerte, pas une limitation à 100 Mbit/s ni un quota de données.

Si le débit redescend au seuil ou en dessous, si l'adresse cible change, si la file est désactivée, si la mesure devient invalide ou si le compteur recule, le comptage est réinitialisé. La première mesure établit uniquement la référence. Ne pas lancer le script ALERT manuellement pendant le fonctionnement du planificateur, car cela fausserait les intervalles.

## 6. Migration d'un moniteur existant (HOME ou LAB)

Ne pas réimporter l'installateur LAB sur un moniteur en service. La migration remplace les sources des deux scripts existants ; elle ne crée pas de planificateur et ne modifie ni routage, ni NAT, ni pare-feu. Choisir le fichier correspondant au préfixe existant.

Exemple HOME :

1. Se connecter localement à WinBox, confirmer RouterOS 6.x, sauvegarder les sources précédentes et la configuration en privé.
2. Identifier le planificateur réel. Vérifier qu'il exécute SYNC puis ALERT toutes les minutes.

```routeros
/system scheduler print detail where name="HOME-TRAFFIC-MONITOR"
/system script print detail where name~"^HOME-TRAFFIC-"
/queue simple print stats where comment~"^HOME-TRAFFIC-"
```

3. Suspendre le planificateur et attendre la fin des tâches.

```routeros
/system scheduler disable [find where name="HOME-TRAFFIC-MONITOR"]
/system script job print
```

4. Charger et importer le fichier de migration en Safe Mode :

```routeros
/import file-name=actualizacion-clientes.rsc
/system script run HOME-TRAFFIC-SYNC
/queue simple print stats where comment~"^HOME-TRAFFIC-"
```

5. Vérifier les noms, les MAC, les cibles, les limites, la navigation et l'évolution des compteurs. Initialiser la mesure puis reprendre l'exécution périodique :

```routeros
/system script run HOME-TRAFFIC-ALERT
/system scheduler enable [find where name="HOME-TRAFFIC-MONITOR"]
```

6. Contrôler Run Count, les erreurs de script et Log ; quitter Safe Mode seulement après validation.

Pour une installation LAB existante, remplacer HOME par LAB dans les commandes et utiliser `actualizacion-clientes-lab.rsc`. Si le planificateur réel porte un autre nom, l'arrêter explicitement avant la migration. En cas d'erreur, laisser ce planificateur arrêté, restaurer les sources précédentes, vérifier les files et réactiver uniquement le planificateur approprié. Les changements de cible ou la version du système peuvent réinitialiser les statistiques ; leur conservation n'est pas garantie.

## 7. Notifications Telegram (facultatif)

Les alertes locales fonctionnent sans Telegram. Créer un bot propre et un chat autorisé avec accès HTTPS.

1. Ouvrir [@BotFather](https://t.me/BotFather) et envoyer `/newbot`.
2. Choisir un nom et un nom d'utilisateur disponible se terminant par `bot`.
3. Conserver le jeton dans un gestionnaire de mots de passe, sans le publier.
4. Dans le chat destinataire autorisé, ouvrir ce bot et envoyer `/start`.

### Obtenir l'identifiant du chat

Exécuter localement dans un terminal PowerShell de confiance. Le jeton est demandé en saisie sécurisée et n'est pas inscrit littéralement dans la commande.

```powershell
$secure = Read-Host "Jeton du bot" -AsSecureString
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
    $token = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
    $updates = Invoke-RestMethod -Uri ("https://api.telegram.org/bot{0}/getUpdates" -f $token)
    $updates.result | ForEach-Object { $_.message.chat.id } | Where-Object { $_ } | Select-Object -Unique
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
    Remove-Variable token,secure,updates -ErrorAction SilentlyContinue
}
```

Si aucun identifiant n'apparaît, envoyer un nouveau message au bot et recommencer. Si un webhook est actif, getUpdates ne fonctionne pas.

### Préparer l'envoi sur RouterOS

Vérifier la date, l'heure, DNS, HTTPS et les certificats de confiance. Créer localement un script `LAB-TELEGRAM` utilisant `LABAlertText` (pour HOME, `HOME-TELEGRAM` et `HOMEAlertText`). L'exemple suivant doit être adapté exclusivement sur le routeur. Ne pas le publier avec des valeurs réelles. Le jeton peut être visible par les administrateurs ou dans un export.

```routeros
:global LABAlertText
:local token "TOKEN_LOCAL_NO_PUBLICAR"
:local chatId "CHAT_ID_LOCAL"
:if ($token="TOKEN_LOCAL_NO_PUBLICAR") do={:error "Configurar token local"}
:if ($chatId="CHAT_ID_LOCAL") do={:error "Configurar chat local"}
# Le nom d'hôte est normalisé en ASCII sûr par le moniteur actualisé.
# Ne pas employer ce JSON simple avec des noms modifiés manuellement ou du texte arbitraire.
:local payload ("{\"chat_id\":\"".$chatId."\",\"text\":\"".$LABAlertText."\"}")
/tool fetch url=("https://api.telegram.org/bot".$token."/sendMessage") http-method=post http-header-field="Content-Type: application/json" http-data=$payload check-certificate=yes keep-result=no
```

Conserver `check-certificate=yes` ; corriger les certificats de confiance et l'horloge si la vérification TLS échoue. Adapter les politiques du script et du planificateur aux droits strictement nécessaires pour fetch. Vérifier la syntaxe et TLS sur la version cible.

Arrêter temporairement le moniteur, initialiser le texte d'alerte avec un message de test non sensible et exécuter le script Telegram. Confirmer la réception dans le seul chat autorisé. Réactiver le moniteur et vérifier les mesures. En cas d'échec, une alerte locale est journalisée ; aucune garantie de livraison hors ligne ni de nouvelle tentative automatique.

## 8. Exploitation et diagnostic

| Symptôme | Points à vérifier |
|---|---|
| Pas d'Internet | Table principale, passerelles, NAT et mangle |
| Basculement incorrect | Sondes, routes /32, blackhole, commentaires, Netwatch |
| Client sans nom | Nom d'hôte DHCP et correspondance MAC |
| Compteurs nuls | FastTrack, chevauchement de files, chemin du trafic |
| Alertes absentes | Intervalle d'une minute, Run Count, droits, logs et seuil |
| Telegram absent | DNS, horloge, TLS, jeton local et chat autorisé |

WinBox : **Queues > Simple Queues** (débit, octets et paquets), **IP > DHCP Server > Leases**, **Bridge > Hosts**, **Tools > Netwatch**, **System > Scripts**, **System > Scheduler** et **Log**.

Valider la navigation et l'administration locale, la récupération des WAN en maintenance contrôlée, les noms et compteurs cohérents, l'alerte sur cinq intervalles, ainsi que la charge CPU et la latence. Les tests de la nouvelle version sont statiques ; une validation réelle sur RouterOS reste nécessaire avant production.

## 9. Retour arrière et limites

- Pour arrêter le moniteur, désactiver le planificateur correspondant puis, si nécessaire, les seules files gérées par son préfixe.
- Pour désactiver l'exemple de surveillance WAN, utiliser `/tool netwatch disable [find where comment~"LAB-WATCH-"]`.
- Pour désactiver l'exemple d'équilibrage, utiliser `/ip firewall mangle disable [find where comment~"LAB-BALANCE-"]`. Vérifier ensuite le fonctionnement de la table principale avant de désactiver les routes marquées.
- Retirer uniquement les composants identifiés par les commentaires de l'exemple, et la règle de journalisation pointant vers CLIENTEVENTS avant son action, si nécessaire. Ne pas supprimer des règles existantes d'un autre service.
- En cas de doute, restaurer une sauvegarde valide depuis une session locale.

Les MAC privées peuvent changer et produire une nouvelle identité. Le moniteur suppose un bail IPv4 DHCP bound par MAC. Les IP statiques, IPv6, le trafic local commuté ou certains chemins FastTrack peuvent ne pas être mesurés. Les compteurs ne constituent pas un historique quotidien ou mensuel persistant ; prévoir un collecteur externe protégé si nécessaire. Respecter la confidentialité et ne pas publier les identifiants réels, les exports, les jetons ou les données de tiers.

## Références

- [Documentation RouterOS](https://manual.mikrotik.com/)
- [Présentation des bots Telegram](https://core.telegram.org/bots/features)
- [Telegram Bot API](https://core.telegram.org/bots/api)
- [Documentation espagnole](../es/GUIA-TECNICA.md)
- [Historique des modifications](../../CHANGELOG-clientes.md)
